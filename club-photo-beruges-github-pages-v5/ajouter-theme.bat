@echo off
title Importer un theme - Club Photo de Beruges
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0ajouter-theme.ps1"
echo.
pause
