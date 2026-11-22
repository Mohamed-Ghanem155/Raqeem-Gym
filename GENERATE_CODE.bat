@echo off
setlocal
title Raqeem Gym - Run Build Runner (Code Generator)
echo ==============================================================
echo       Raqeem Gym - Code Generator (build_runner)
echo ==============================================================
echo.

if exist "C:\flutter\bin\cache\lockfile" (
    del /f /q "C:\flutter\bin\cache\lockfile" >nul 2>&1
)
if exist "C:\flutter\bin\cache\flutter.bat.lock" (
    del /f /q "C:\flutter\bin\cache\flutter.bat.lock" >nul 2>&1
)

cd /d "%~dp0"
echo Working directory: %CD%
echo.

echo Running build_runner to regenerate models...
call dart run build_runner build --delete-conflicting-outputs

echo.
echo ==============================================================
echo  Code generation finished!
echo ==============================================================
pause
