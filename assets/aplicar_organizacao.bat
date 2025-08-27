@echo off
chcp 65001 >nul
title M.E.S.A. - Aplicar organizacao
color 0C
cd /d %~dp0
echo ===============================================
echo  APLICAR: Os arquivos do INBOX serao organizados.
echo  Eles serao movidos e renomeados.
echo ===============================================
echo.
set /p CONF=Digite SIM para confirmar: 
if /I not "%CONF%"=="SIM" (
	echo Operacao cancelada.
	pause
	exit /b 0
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0organizar_mesa_deep.ps1" -DateMode Earliest -PhotoSmart
echo.
echo Pronto! Um log CSV foi salvo em 80_Compartilhado\\logs.
echo.
pause
