@echo off
rem Valida las rutas de lore, genera el Lua del addon, pasa las pruebas y dice que ha cambiado.
cd /d "%~dp0"
.venv\Scripts\python herramientas\rutas.py %*
echo.
pause
