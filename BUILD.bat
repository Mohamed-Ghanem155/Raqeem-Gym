@echo off
setlocal EnableDelayedExpansion
title MG-Raqeem Gym - Build Release
echo ==============================================================
echo       MG-Raqeem Gym - Build Release
echo ==============================================================
echo.

cd /d "%~dp0"
echo Working directory: %CD%
echo.

:: Clean Flutter Lockfile
if exist "C:\flutter\bin\cache\lockfile" (
    del /f /q "C:\flutter\bin\cache\lockfile" >nul 2>&1
)

:: Clean Stale CMake Cache if needed
if exist "build\windows\x64\CMakeCache.txt" (
    del /f /q "build\windows\x64\CMakeCache.txt" >nul 2>&1
)

echo [1/3] Building Flutter Windows Release...
call flutter build windows --release
if %ERRORLEVEL% NEQ 0 (
    echo.
    echo ==============================================================
    echo [BUILD FAILED] Flutter build exited with error code %ERRORLEVEL%
    echo ==============================================================
    echo.
    pause
    exit /b %ERRORLEVEL%
)

echo.
echo [2/3] Updating dist folder and packaging...
powershell -ExecutionPolicy Bypass -File "%~dp0package_dist.ps1"

echo.
echo ==============================================================
echo [SUCCESS] MG-Raqeem Gym built and packaged successfully!
echo Location: dist\MG-Raqeem-Gym-v1.0
echo Portable ZIP: dist\MG-Raqeem-Gym-v1.0.zip
echo ==============================================================
echo.
pause
