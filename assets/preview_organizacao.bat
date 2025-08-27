@echo off
chcp 65001 >nul
title M.E.S.A. - Preview da organizacao (Dry Run)
color 0E
cd /d %~dp0
echo ===============================================
echo  PREVIEW: Nenhum arquivo sera movido.
echo  Mostrando como ficaria a organizacao.
echo ===============================================
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0organizar_mesa_deep.ps1" -DryRun -DateMode Earliest -PhotoSmart
echo.
echo Relatorio salvo em 80_Compartilhado\\logs.
echo Revise o CSV antes de aplicar.
echo.
pause
