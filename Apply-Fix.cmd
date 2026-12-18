@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Reanimation-BleedButtonFix.ps1" -Action Apply
set "EXIT_CODE=%ERRORLEVEL%"
echo.
if not "%EXIT_CODE%"=="0" echo The fix did not complete. Read the message above.
if "%EXIT_CODE%"=="0" echo Finished successfully.
pause
exit /b %EXIT_CODE%
