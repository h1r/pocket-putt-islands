@echo off
cd /d "%~dp0"
set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe"
if exist "%GODOT%" (
    start "" "%GODOT%" --editor --path .
) else (
    echo Could not find Godot at "%GODOT%".
    pause
)
