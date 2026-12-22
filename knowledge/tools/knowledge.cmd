@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0knowledge.ps1" %*
exit /b %ERRORLEVEL%
