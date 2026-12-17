@echo off
setlocal EnableExtensions DisableDelayedExpansion
"%SystemRoot%\System32\chcp.com" 65001 >nul
title Quitar Defilade Español + Info
echo.
echo   QUITAR DEFILADE ESPAÑOL + INFO
echo.
"%SystemRoot%\System32\tasklist.exe" /FI "IMAGENAME eq Defilade.exe" /NH 2>nul | "%SystemRoot%\System32\find.exe" /I "Defilade.exe" >nul && goto abierto
call :buscar_juego
if not defined JUEGO goto sin_juego
if not exist "%JUEGO%\defilade_zh\" goto no_instalado
rd /s /q "%JUEGO%\defilade_zh"
del /q "%JUEGO%\hid.dll" 2>nul
if exist "%JUEGO%\defilade_zh\" goto sin_permiso
if exist "%JUEGO%\hid.dll" goto sin_permiso
echo   LISTO. El juego vuelve a estar como al principio, en inglés.
goto fin

:abierto
echo   Defilade está abierto. Ciérralo y vuelve a intentarlo.
goto error
:sin_juego
echo   No encuentro Defilade en tus bibliotecas de Steam.
goto error
:no_instalado
echo   El mod no está instalado. No hay nada que quitar.
goto error
:sin_permiso
echo   Windows no me deja borrar los archivos.
echo   Haz clic derecho en DESINSTALAR.bat y elige "Ejecutar como administrador".
goto error

:buscar_juego
set "JUEGO="
if defined DEFILADE_DIR if exist "%DEFILADE_DIR%\Defilade.exe" set "JUEGO=%DEFILADE_DIR%"
if defined JUEGO exit /b
set "STEAM="
for /f "tokens=2,*" %%A in ('%SystemRoot%\System32\reg.exe query "HKCU\Software\Valve\Steam" /v SteamPath 2^>nul ^| %SystemRoot%\System32\find.exe "SteamPath"') do set "STEAM=%%B"
if not defined STEAM exit /b
set "STEAM=%STEAM:/=\%"
call :probar "%STEAM%"
if not exist "%STEAM%\steamapps\libraryfolders.vdf" exit /b
for /f "usebackq tokens=1,*" %%A in ("%STEAM%\steamapps\libraryfolders.vdf") do if %%A=="path" call :probar %%B
exit /b
:probar
if defined JUEGO exit /b
set "RUTA=%~1"
set "RUTA=%RUTA:\\=\%"
if exist "%RUTA%\steamapps\common\Defilade\Defilade.exe" set "JUEGO=%RUTA%\steamapps\common\Defilade"
exit /b

:error
echo.
pause
exit /b 1
:fin
echo.
pause
exit /b 0
