@echo off
setlocal
set "GODOT_EXE="

for /f "delims=" %%I in ('where godot 2^>nul') do (
    set "GODOT_EXE=%%I"
    goto :launch
)

if exist "%LOCALAPPDATA%\Microsoft\WinGet\Links\godot.exe" (
    set "GODOT_EXE=%LOCALAPPDATA%\Microsoft\WinGet\Links\godot.exe"
    goto :launch
)

echo Godot 4 executable not found in PATH or WinGet Links.
pause
exit /b 1

:launch
"%GODOT_EXE%" --headless --import --path "%~dp0." >nul 2>&1
start "" "%GODOT_EXE%" --path "%~dp0."
