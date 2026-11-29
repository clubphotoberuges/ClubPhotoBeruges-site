$ErrorActionPreference = 'Stop'
$siteRoot = $PSScriptRoot
$indexPath = Join-Path $siteRoot 'index.html'
$tempIndex = Join-Path $siteRoot 'index.html.tmp'
$currentThemes = Join-Path $siteRoot 'themes'
$oldIndexBackup = Join-Path $siteRoot 'indexold.html'

if (-not (Test-Path -LiteralPath $indexPath)) {
    throw 'index.html est introuvable. Lancez ce script depuis le dépôt local du site.'
}

Write-Host ''
Write-Host 'ATTENTION : cette opération supprime définitivement les thèmes et toutes leurs photos, sans sauvegarde.' -ForegroundColor Red
Write-Host 'Elle vide leur galerie dans index.html et supprime aussi un éventuel indexold.html.' -ForegroundColor Yellow
Write-Host 'Vérifiez que vos photos originales sont conservées ailleurs.'
$answer = Read-Host 'Pour confirmer, tapez O puis Entrée. Toute autre réponse annule (O/N)'
if ($answer.Trim().ToUpperInvariant() -notin @('O', 'OUI')) {
    Write-Host 'Changement de saison annulé.'
    exit 0
}

$index = [System.IO.File]::ReadAllText($indexPath, [System.Text.Encoding]::UTF8)
$startMarker = '<!-- THEMES:START -->'
$endMarker = '<!-- THEMES:END -->'
$startIndex = $index.IndexOf($startMarker, [System.StringComparison]::Ordinal)
$endIndex = $index.IndexOf($endMarker, [System.StringComparison]::Ordinal)
if ($startIndex -lt 0 -or $endIndex -lt $startIndex) {
    throw 'Les marqueurs THEMES:START / THEMES:END sont absents de index.html.'
}

$emptyGallery = '<p class="themes-empty">Les thèmes et les photos de la nouvelle saison seront ajoutés ici.</p>'
$innerStart = $startIndex + $startMarker.Length
$newIndex = $index.Substring(0, $innerStart) + [Environment]::NewLine + $emptyGallery + [Environment]::NewLine + $index.Substring($endIndex)

try {
    [System.IO.File]::WriteAllText($tempIndex, $newIndex, ([System.Text.UTF8Encoding]::new($false)))
    if (Test-Path -LiteralPath $currentThemes) { Remove-Item -LiteralPath $currentThemes -Recurse -Force }
    if (Test-Path -LiteralPath $oldIndexBackup) { Remove-Item -LiteralPath $oldIndexBackup -Force }
    Move-Item -LiteralPath $tempIndex -Destination $indexPath -Force
}
catch {
    if (Test-Path -LiteralPath $tempIndex) { Remove-Item -LiteralPath $tempIndex -Force }
    throw
}

Write-Host 'La nouvelle saison est prête : les anciens thèmes et photos ont été supprimés sans sauvegarde.' -ForegroundColor Green
Write-Host 'Relancez ajouter-theme.bat pour importer le premier thème.'
