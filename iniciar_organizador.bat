@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion
title M.E.S.A. - Organizador de Arquivos
color 0A

cd /d %~dp0

:menu
cls
echo =====================================================
echo              M.E.S.A. - Organizador de Arquivos
echo =====================================================
echo.
echo Escolha uma opcao digitando o numero e pressionando Enter:
echo.
echo  1) Criar toda estrutura de pastas automaticamente
echo  2) Verificacao rapida (Preflight) - Nao mexe em nada
echo  3) Preview da organizacao (Dry Run) - Mostra o que sera feito
echo  4) Aplicar organizacao - Move e renomeia arquivos
echo  5) Desfazer ultima organizacao (Preview)
echo  6) Desfazer ultima organizacao (Aplicar)
echo  7) Abrir pasta INBOX
echo  8) Abrir pasta de LOGS
echo  9) Abrir VS Code nesta pasta
echo  0) Sair
echo.
set /p OP=Digite sua escolha: 

if "%OP%"=="1" goto criar_estrutura
if "%OP%"=="2" goto preflight
if "%OP%"=="3" goto preview
if "%OP%"=="4" goto aplicar
if "%OP%"=="5" goto desfazer_preview
if "%OP%"=="6" goto desfazer_apply
if "%OP%"=="7" goto abrir_inbox
if "%OP%"=="8" goto abrir_logs
if "%OP%"=="9" goto abrir_vscode
if "%OP%"=="0" goto sair

echo Opcao invalida. Tente novamente.
pause>nul
goto menu



:criar_estrutura
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0assets\organizar_mesa_deep.ps1" -Preflight
echo Estrutura de pastas criada automaticamente!
pause
goto menu

:preflight
call "%~dp0assets\preflight_organizacao.bat"
goto menu

:preview
call "%~dp0assets\preview_organizacao.bat"
goto menu

:aplicar
call "%~dp0assets\aplicar_organizacao.bat"
goto menu

:desfazer_preview
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0assets\desfazer_ultima_execucao.ps1"
echo.
pause
goto menu

:desfazer_apply
echo ATENCAO: Esta acao tentara desfazer a ultima organizacao aplicada.
echo Verifique antes no Preview (opcao 4).
echo.
set /p CONF=Digite SIM para confirmar: 
if /I not "%CONF%"=="SIM" goto menu
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0assets\desfazer_ultima_execucao.ps1" -Apply
echo.
pause
goto menu

:abrir_inbox
start "" ".\00_Inbox"
goto menu

:abrir_logs
start "" ".\80_Compartilhado\logs"
goto menu

:abrir_vscode
if exist "%~dp0assets\abrir_vscode.bat" (
  call "%~dp0assets\abrir_vscode.bat"
) else (
  where code >nul 2>&1 && ( code . ) || ( echo VS Code nao encontrado. )
  pause
)
goto menu

:sair
endlocal
exit /b 0
