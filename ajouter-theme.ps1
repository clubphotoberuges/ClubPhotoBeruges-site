$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$siteRoot = $PSScriptRoot
$indexPath = Join-Path $siteRoot 'index.html'
$tempIndex = Join-Path $siteRoot 'index.html.tmp'

if (-not (Test-Path -LiteralPath $indexPath)) {
    throw 'index.html est introuvable. Lancez cet importateur depuis le dépôt local du site.'
}

$picker = New-Object System.Windows.Forms.FolderBrowserDialog
$picker.Description = 'Sélectionnez le dossier contenant les photos du thème.'
$picker.ShowNewFolderButton = $false
if ($picker.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {
    Write-Host 'Importation annulée.'
    exit 0
}

$sourcePath = $picker.SelectedPath
$themeName = (Get-Item -LiteralPath $sourcePath).Name.Trim()
if ([string]::IsNullOrWhiteSpace($themeName)) { throw 'Le nom du dossier ne peut pas être vide.' }

$supportedExtensions = @('.jpg', '.jpeg', '.png', '.bmp', '.tif', '.tiff', '.gif')
$sourceFiles = @(Get-ChildItem -LiteralPath $sourcePath -File | Where-Object { $supportedExtensions -contains $_.Extension.ToLowerInvariant() } | Sort-Object Name)
if ($sourceFiles.Count -eq 0) {
    throw "Aucune photo JPEG, PNG, BMP, TIFF ou GIF n'a été trouvée directement dans ce dossier. Les fichiers HEIC ne sont pas pris en charge par cet importateur."
}

$themeRoot = Join-Path $siteRoot 'themes'
if (-not (Test-Path -LiteralPath $themeRoot)) { New-Item -ItemType Directory -Path $themeRoot | Out-Null }
$themePath = Join-Path $themeRoot $themeName
if (Test-Path -LiteralPath $themePath) {
    throw "Le thème '$themeName' existe déjà dans le dépôt. Renommez le dossier source ou retirez d'abord le thème existant."
}

$index = [System.IO.File]::ReadAllText($indexPath, [System.Text.Encoding]::UTF8)
$startMarker = '<!-- THEMES:START -->'
$endMarker = '<!-- THEMES:END -->'
$startIndex = $index.IndexOf($startMarker, [System.StringComparison]::Ordinal)
$endIndex = $index.IndexOf($endMarker, [System.StringComparison]::Ordinal)
if ($startIndex -lt 0 -or $endIndex -lt $startIndex) {
    throw 'Les marqueurs THEMES:START / THEMES:END sont absents de index.html. Utilisez la dernière archive du site.'
}
$existingThemes = ([regex]::Matches($index, 'class="theme-card"')).Count
$themeNumber = $existingThemes + 1

$jpegCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' } | Select-Object -First 1
$maxBytes = 2MB
$qualities = @(88, 84, 80, 76, 72, 68, 64, 60, 56, 52, 48)
$createdFiles = New-Object System.Collections.Generic.List[string]
$errors = New-Object System.Collections.Generic.List[string]
New-Item -ItemType Directory -Path $themePath | Out-Null

function Get-CompressedJpegBytes {
    param([System.Drawing.Image]$SourceImage, [int]$LimitBytes, $Codec, [int[]]$QualityLevels)

    $maxDimension = 3200
    $scale = [Math]::Min(1.0, $maxDimension / [double][Math]::Max($SourceImage.Width, $SourceImage.Height))
    while ($true) {
        $width = [Math]::Max(1, [int][Math]::Round($SourceImage.Width * $scale))
        $height = [Math]::Max(1, [int][Math]::Round($SourceImage.Height * $scale))
        foreach ($quality in $QualityLevels) {
            $bitmap = [System.Drawing.Bitmap]::new($width, $height, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
            $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
            $stream = [System.IO.MemoryStream]::new()
            $parameters = [System.Drawing.Imaging.EncoderParameters]::new(1)
            $parameter = [System.Drawing.Imaging.EncoderParameter]::new([System.Drawing.Imaging.Encoder]::Quality, [long]$quality)
            try {
                $graphics.Clear([System.Drawing.Color]::White)
                $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
                $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $graphics.DrawImage($SourceImage, 0, 0, $width, $height)
                $parameters.Param[0] = $parameter
                $bitmap.Save($stream, $Codec, $parameters)
                if ($stream.Length -le $LimitBytes) {
                    return ,$stream.ToArray()
                }
            }
            finally {
                $parameter.Dispose()
                $parameters.Dispose()
                $stream.Dispose()
                $graphics.Dispose()
                $bitmap.Dispose()
            }
        }
        if ([Math]::Max($width, $height) -le 900) { break }
        $scale *= 0.82
    }
    throw 'Impossible de produire un JPEG inférieur ou égal à 2 Mo.'
}

try {
    for ($i = 0; $i -lt $sourceFiles.Count; $i++) {
        $source = $sourceFiles[$i]
        $outputName = 'photo-{0:D3}.jpg' -f ($i + 1)
        $outputPath = Join-Path $themePath $outputName
        Write-Progress -Activity "Compression du thème $themeName" -Status ("Photo {0}/{1} : {2}" -f ($i + 1), $sourceFiles.Count, $source.Name) -PercentComplete ((($i + 1) / $sourceFiles.Count) * 100)
        $image = $null
        try {
            $image = [System.Drawing.Image]::FromFile($source.FullName)
            try {
                $orientation = $image.GetPropertyItem(0x0112)
                $orientationValue = [BitConverter]::ToUInt16($orientation.Value, 0)
                $rotate = switch ($orientationValue) {
                    2 { [System.Drawing.RotateFlipType]::RotateNoneFlipX }
                    3 { [System.Drawing.RotateFlipType]::Rotate180FlipNone }
                    4 { [System.Drawing.RotateFlipType]::Rotate180FlipX }
                    5 { [System.Drawing.RotateFlipType]::Rotate90FlipX }
                    6 { [System.Drawing.RotateFlipType]::Rotate90FlipNone }
                    7 { [System.Drawing.RotateFlipType]::Rotate270FlipX }
                    8 { [System.Drawing.RotateFlipType]::Rotate270FlipNone }
                    default { [System.Drawing.RotateFlipType]::RotateNoneFlipNone }
                }
                $image.RotateFlip($rotate)
            } catch { }
            $bytes = Get-CompressedJpegBytes -SourceImage $image -LimitBytes $maxBytes -Codec $jpegCodec -QualityLevels $qualities
            [System.IO.File]::WriteAllBytes($outputPath, $bytes)
            $createdFiles.Add($outputPath)
            Write-Host ("  {0} -> {1:N0} Ko" -f $source.Name, ($bytes.Length / 1KB))
        }
        catch {
            if (Test-Path -LiteralPath $outputPath) { Remove-Item -LiteralPath $outputPath -Force }
            $errors.Add(("{0} : {1}" -f $source.Name, $_.Exception.Message))
        }
        finally {
            if ($image) { $image.Dispose() }
        }
    }
    Write-Progress -Activity 'Compression terminée' -Completed

    if ($createdFiles.Count -eq 0) { throw "Aucune photo n'a pu être compressée." }

    $themeHtml = [System.Net.WebUtility]::HtmlEncode($themeName)
    $folderUrl = [Uri]::EscapeDataString($themeName)
    $firstUrl = 'themes/{0}/{1}' -f $folderUrl, [System.IO.Path]::GetFileName($createdFiles[0])
    $card = New-Object System.Text.StringBuilder
    [void]$card.AppendLine('<article class="theme-card">')
    [void]$card.AppendLine(('  <button type="button" class="theme-card-trigger" data-theme-name="{0}" aria-label="Voir le thème {0} et ses {1} photos">' -f $themeHtml, $createdFiles.Count))
    [void]$card.AppendLine(('    <img src="{0}" alt="Aperçu du thème {1}" loading="lazy">' -f $firstUrl, $themeHtml))
    [void]$card.AppendLine(('    <span class="theme-card-copy"><small>THÈME {0:D2} · {1} PHOTO{2}</small><strong>{3}</strong><span>Ouvrir la galerie ></span></span>' -f $themeNumber, $createdFiles.Count, $(if ($createdFiles.Count -gt 1) { 'S' } else { '' }), $themeHtml))
    [void]$card.AppendLine('  </button>')
    [void]$card.AppendLine('  <div class="theme-photo-source" hidden>')
    for ($i = 0; $i -lt $createdFiles.Count; $i++) {
        $fileName = [System.IO.Path]::GetFileName($createdFiles[$i])
        $url = 'themes/{0}/{1}' -f $folderUrl, $fileName
        [void]$card.AppendLine(('    <img data-theme-photo data-theme-name="{0}" src="{1}" alt="Photo {2} du thème {0}" loading="lazy">' -f $themeHtml, $url, ($i + 1)))
    }
    [void]$card.AppendLine('  </div>')
    [void]$card.AppendLine('</article>')

    $innerStart = $startIndex + $startMarker.Length
    $innerLength = $endIndex - $innerStart
    $before = $index.Substring(0, $innerStart)
    $inside = $index.Substring($innerStart, $innerLength)
    $after = $index.Substring($endIndex)
    $inside = [regex]::Replace($inside, '<p class="themes-empty">.*?</p>', '', [System.Text.RegularExpressions.RegexOptions]::Singleline)
    $newIndex = $before + $inside + [Environment]::NewLine + $card.ToString() + $after

    [System.IO.File]::WriteAllText($tempIndex, $newIndex, ([System.Text.UTF8Encoding]::new($false)))
    Move-Item -LiteralPath $tempIndex -Destination $indexPath -Force
}
catch {
    if (Test-Path -LiteralPath $themePath) { Remove-Item -LiteralPath $themePath -Recurse -Force }
    if (Test-Path -LiteralPath $tempIndex) { Remove-Item -LiteralPath $tempIndex -Force }
    throw
}

Write-Host "`nThème $themeName ajouté à la galerie avec $($createdFiles.Count) photo(s)." -ForegroundColor Green
Write-Host "Dossier créé : themes\$themeName"
if ($errors.Count -gt 0) {
    Write-Host "`nPhotos ignorées :" -ForegroundColor Yellow
    $errors | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
}
