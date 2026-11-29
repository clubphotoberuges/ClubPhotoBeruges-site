param([int]$Port = 8000)
$ErrorActionPreference = 'Stop'
$root = [System.IO.Path]::GetFullPath($PSScriptRoot).TrimEnd([char[]]@('\','/'))
$rootPrefix = $root + [System.IO.Path]::DirectorySeparatorChar
$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $Port)

function Send-Response {
    param(
        [System.IO.Stream]$Stream,
        [int]$StatusCode,
        [string]$Reason,
        [string]$ContentType,
        [byte[]]$Body,
        [bool]$Head = $false
    )
    $crlf = [string]([char]13) + [string]([char]10)
    $header = 'HTTP/1.1 ' + $StatusCode + ' ' + $Reason + $crlf +
        'Content-Type: ' + $ContentType + $crlf +
        'Content-Length: ' + $Body.Length + $crlf +
        'Cache-Control: no-store' + $crlf +
        'X-Content-Type-Options: nosniff' + $crlf +
        'Connection: close' + $crlf + $crlf
    $headerBytes = [System.Text.Encoding]::ASCII.GetBytes($header)
    $Stream.Write($headerBytes, 0, $headerBytes.Length)
    if (-not $Head -and $Body.Length -gt 0) {
        $Stream.Write($Body, 0, $Body.Length)
    }
    $Stream.Flush()
}

$mimeTypes = @{
    '.html'='text/html; charset=utf-8'; '.htm'='text/html; charset=utf-8'
    '.css'='text/css; charset=utf-8'; '.js'='application/javascript; charset=utf-8'
    '.json'='application/json; charset=utf-8'; '.webmanifest'='application/manifest+json; charset=utf-8'
    '.txt'='text/plain; charset=utf-8'; '.xml'='application/xml; charset=utf-8'
    '.svg'='image/svg+xml'; '.png'='image/png'; '.jpg'='image/jpeg'; '.jpeg'='image/jpeg'
    '.gif'='image/gif'; '.webp'='image/webp'; '.ico'='image/x-icon'
    '.zip'='application/zip'; '.deflate'='application/octet-stream'
    '.woff'='font/woff'; '.woff2'='font/woff2'; '.ttf'='font/ttf'; '.otf'='font/otf'
    '.mp4'='video/mp4'; '.webm'='video/webm'; '.pdf'='application/pdf'
}

try {
    $listener.Start()
    Write-Host ('Site servi depuis : ' + $root)
    Write-Host ('Apercu sur ce PC : http://127.0.0.1:' + $Port + '/')
    $lanAddresses = @(Get-NetIPAddress -AddressFamily IPv4 -AddressState Preferred -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -ne '127.0.0.1' -and $_.IPAddress -notlike '169.254.*' } | Sort-Object InterfaceIndex, IPAddress -Unique)
    if ($lanAddresses.Count -gt 0) {
        Write-Host 'Depuis un téléphone connecté au même Wi-Fi, essayez :' -ForegroundColor Cyan
        foreach ($address in $lanAddresses) {
            Write-Host ('  ' + $address.InterfaceAlias + ' : http://' + $address.IPAddress + ':' + $Port + '/')
        }
    } else {
        Write-Host ('Depuis le téléphone, utilisez http://ADRESSE-IPv4-DU-PC:' + $Port + '/') -ForegroundColor Yellow
    }
    Write-Host 'Gardez cette fenetre ouverte. Pour arreter : Ctrl+C.'
    while ($true) {
        $client = $listener.AcceptTcpClient()
        $stream = $null
        $reader = $null
        try {
            $client.ReceiveTimeout = 5000
            $stream = $client.GetStream()
            $reader = [System.IO.StreamReader]::new($stream, [System.Text.Encoding]::ASCII, $false, 1024, $true)
            $requestLine = $reader.ReadLine()
            if ([string]::IsNullOrWhiteSpace($requestLine)) { continue }
            $parts = $requestLine.Split(' ')
            if ($parts.Length -lt 2) {
                $body = [System.Text.Encoding]::UTF8.GetBytes('Bad Request')
                Send-Response $stream 400 'Bad Request' 'text/plain; charset=utf-8' $body $false
                continue
            }
            $method = $parts[0].ToUpperInvariant()
            $target = $parts[1]
            while ($true) {
                $line = $reader.ReadLine()
                if ($null -eq $line -or $line.Length -eq 0) { break }
            }
            if ($method -ne 'GET' -and $method -ne 'HEAD') {
                $body = [System.Text.Encoding]::UTF8.GetBytes('Method Not Allowed')
                Send-Response $stream 405 'Method Not Allowed' 'text/plain; charset=utf-8' $body ($method -eq 'HEAD')
                continue
            }
            try {
                $uri = [System.Uri]::new('http://127.0.0.1' + $target)
                $relative = [System.Uri]::UnescapeDataString($uri.AbsolutePath).TrimStart('/')
            } catch {
                $body = [System.Text.Encoding]::UTF8.GetBytes('Bad Request')
                Send-Response $stream 400 'Bad Request' 'text/plain; charset=utf-8' $body ($method -eq 'HEAD')
                continue
            }
            if ([string]::IsNullOrWhiteSpace($relative)) { $relative = 'index.html' }
            $relative = $relative.Replace('/', [System.IO.Path]::DirectorySeparatorChar)
            $filePath = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($root, $relative))
            if ($filePath -ne $root -and -not $filePath.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
                $body = [System.Text.Encoding]::UTF8.GetBytes('Forbidden')
                Send-Response $stream 403 'Forbidden' 'text/plain; charset=utf-8' $body ($method -eq 'HEAD')
                continue
            }
            if (Test-Path -LiteralPath $filePath -PathType Container) { $filePath = Join-Path $filePath 'index.html' }
            if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) {
                $body = [System.Text.Encoding]::UTF8.GetBytes('Not Found')
                Send-Response $stream 404 'Not Found' 'text/plain; charset=utf-8' $body ($method -eq 'HEAD')
                continue
            }
            $extension = [System.IO.Path]::GetExtension($filePath).ToLowerInvariant()
            $contentType = $mimeTypes[$extension]
            if ([string]::IsNullOrWhiteSpace($contentType)) { $contentType = 'application/octet-stream' }
            $body = [System.IO.File]::ReadAllBytes($filePath)
            Send-Response $stream 200 'OK' $contentType $body ($method -eq 'HEAD')
            Write-Host ($method + ' ' + $uri.AbsolutePath + ' 200')
        } catch {
            if ($stream -and $stream.CanWrite) {
                try {
                    $body = [System.Text.Encoding]::UTF8.GetBytes('Internal Server Error')
                    Send-Response $stream 500 'Internal Server Error' 'text/plain; charset=utf-8' $body $false
                } catch {}
            }
            Write-Host ('Requete locale en echec : ' + $_.Exception.Message)
        } finally {
            if ($reader) { $reader.Dispose() }
            $client.Dispose()
        }
    }
} finally {
    $listener.Stop()
}
