@echo off
setlocal
cd /d "%~dp0"
echo Lancement de l'apercu local avec PowerShell...
powershell.exe -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0serveur-local.ps1" -Port 8000
pause
