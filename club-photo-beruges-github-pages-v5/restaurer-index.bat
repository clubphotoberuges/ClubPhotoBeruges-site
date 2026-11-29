@echo off
title Restaurer la page precedente - Club Photo de Beruges
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0ajouter-theme.ps1" -Rollback
echo.
pause
