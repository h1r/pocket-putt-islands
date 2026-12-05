@echo off
cd /d "%~dp0"
set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GODOT%" (
    echo Could not find Godot at "%GODOT%".
    pause
    exit /b 1
)
echo Exporting WebGL2 build to docs\index.html ...
"%GODOT%" --headless --path . --export-release "Web" "docs\index.html"
echo.
echo Done! Push the updated docs\ folder to GitHub to update your live link.
pause
