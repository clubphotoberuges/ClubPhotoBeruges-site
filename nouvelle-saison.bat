@echo off
title Nouvelle saison - Club Photo de Beruges
echo ATTENTION : ce script supprime les themes et les photos sans sauvegarde.
echo Vous devrez confirmer dans PowerShell avant la suppression.
echo.
powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0nouvelle-saison.ps1"
echo.
pause
