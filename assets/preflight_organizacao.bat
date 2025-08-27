@echo off
chcp 65001 >nul
title M.E.S.A. - Verificacao rapida (Preflight)
color 0E
cd /d %~dp0
echo ===============================================
echo  PRE-FLIGHT: Verificando sua pasta de entrada
echo  Nao serao feitas mudancas.
echo ===============================================
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0organizar_mesa_deep.ps1" -Preflight
echo.
echo Pronto! Um relatorio foi salvo em 80_Compartilhado\\logs.
echo.
pause
