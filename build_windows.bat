@echo off
setlocal

pushd "%~dp0"
if errorlevel 1 goto root_error

if not exist ".vscode\supabase.env.json" goto missing_config

echo Building SuelosAR for Windows...
echo.
for /f %%i in ('powershell -NoProfile -Command "(Get-Date).ToUniversalTime().Ticks"') do set "BUILD_START=%%i"
call flutter build windows --release --dart-define=SUelosAR_MAPLIBRE_NATIVE=true --dart-define-from-file=.vscode/supabase.env.json
set "BUILD_EXIT_CODE=%ERRORLEVEL%"

if not "%BUILD_EXIT_CODE%"=="0" goto build_failed

echo.
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\verify_build_artifact.ps1 -Path "build\windows\x64\runner\Release\data\app.so" -SinceTicks %BUILD_START% -WarnOnly
set "BUILD_EXIT_CODE=%ERRORLEVEL%"
if not "%BUILD_EXIT_CODE%"=="0" goto build_failed

echo.
echo SUCCESS: Windows build completed.
goto finish

:missing_config
set "BUILD_EXIT_CODE=1"
echo ERROR: .vscode\supabase.env.json was not found.
goto finish

:build_failed
echo.
echo FAILURE: Windows build failed with exit code %BUILD_EXIT_CODE%.

:finish
echo.
pause
popd
endlocal & exit /b %BUILD_EXIT_CODE%

:root_error
echo ERROR: Could not switch to the project root.
echo.
pause
endlocal & exit /b 1
