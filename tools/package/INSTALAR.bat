@echo off
setlocal EnableExtensions DisableDelayedExpansion
"%SystemRoot%\System32\chcp.com" 65001 >nul
title Atalaya - Defilade en español
echo.
echo   ATALAYA - DEFILADE EN ESPAÑOL
echo   Desarrollado por EL LOBO SOFTWARE
echo.
if not exist "%~dp0defilade_zh\bootstrap.gd" goto sin_extraer
if not exist "%~dp0hid.dll" goto sin_extraer
"%SystemRoot%\System32\tasklist.exe" /FI "IMAGENAME eq Defilade.exe" /NH 2>nul | "%SystemRoot%\System32\find.exe" /I "Defilade.exe" >nul && goto abierto
call :buscar_juego
if not defined JUEGO goto sin_juego
echo   Juego encontrado en:
echo   "%JUEGO%"
echo.
if exist "%JUEGO%\hid.dll" if not exist "%JUEGO%\defilade_zh\" goto otro_mod
if exist "%JUEGO%\defilade_zh\" rd /s /q "%JUEGO%\defilade_zh"
if exist "%JUEGO%\defilade_zh\" goto sin_permiso
"%SystemRoot%\System32\xcopy.exe" "%~dp0defilade_zh" "%JUEGO%\defilade_zh\" /E /I /Q /Y >nul || goto sin_permiso
copy /Y "%~dp0hid.dll" "%JUEGO%\hid.dll" >nul || goto sin_permiso
echo   LISTO. Abre Defilade desde Steam.
echo   Deja el idioma del juego en English: el español lo pone el mod.
echo   En la partida, pulsa F2 y pon el ratón sobre una unidad para ver su información.
goto fin

:sin_extraer
echo   Primero extrae el ZIP: clic derecho en el archivo, "Extraer todo".
echo   Después abre INSTALAR.bat desde la carpeta extraída.
goto error
:abierto
echo   Defilade está abierto. Ciérralo y vuelve a abrir INSTALAR.bat.
goto error
:sin_juego
echo   No encuentro Defilade en tus bibliotecas de Steam.
echo   Instálalo a mano: los pasos están en LEEME.txt.
goto error
:otro_mod
echo   Ya hay un hid.dll de otro mod en la carpeta del juego.
echo   No he cambiado nada, porque los dos no pueden funcionar a la vez.
goto error
:sin_permiso
echo   Windows no me deja escribir en la carpeta del juego.
echo   Haz clic derecho en INSTALAR.bat y elige "Ejecutar como administrador".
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
