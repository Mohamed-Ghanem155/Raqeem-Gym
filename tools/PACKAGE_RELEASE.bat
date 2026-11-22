@echo off
setlocal EnableDelayedExpansion
title MG-Raqeem Gym - Production Release Packaging
echo ==============================================================
echo       MG-Raqeem Gym - Production Release Packaging Tool
echo ==============================================================
echo.

if exist "C:\flutter\bin\cache\lockfile" (
    del /f /q "C:\flutter\bin\cache\lockfile" >nul 2>&1
)

cd /d "%~dp0.."
echo Working directory: %CD%
echo.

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
echo [2/3] Preparing Distribution Directory...
if not exist "dist" mkdir "dist"
if not exist "dist\MG-Raqeem-Gym-v1.0" mkdir "dist\MG-Raqeem-Gym-v1.0"

powershell -NoProfile -Command "Copy-Item -Path 'build\windows\x64\runner\Release\*' -Destination 'dist\MG-Raqeem-Gym-v1.0' -Recurse -Force"
if not exist "dist\MG-Raqeem-Gym-v1.0\flutter_windows.dll" (
    if exist "C:\flutter\bin\cache\artifacts\engine\windows-x64-release\flutter_windows.dll" (
        copy /y "C:\flutter\bin\cache\artifacts\engine\windows-x64-release\flutter_windows.dll" "dist\MG-Raqeem-Gym-v1.0\flutter_windows.dll" >nul
    )
)

:: Create run_app.bat inside dist
(
echo @echo off
echo cd /d "%%~dp0"
echo start "" "%%~dp0gym.exe"
) > "dist\MG-Raqeem-Gym-v1.0\run_app.bat"

echo.
echo [3/3] Creating Portable ZIP Archive...
powershell -NoProfile -Command "python -c \"import shutil, os; p = r'dist\MG-Raqeem-Gym-v1.0'; z = r'dist\MG-Raqeem-Gym-v1.0.zip'; os.remove(z) if os.path.exists(z) else None; shutil.make_archive(r'dist\MG-Raqeem-Gym-v1.0', 'zip', p)\""

echo.
echo Checking for Inno Setup compiler...
set "INNO_EXE="
if exist "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" set "INNO_EXE=C:\Program Files (x86)\Inno Setup 6\ISCC.exe"
if exist "C:\Program Files\Inno Setup 6\ISCC.exe" set "INNO_EXE=C:\Program Files\Inno Setup 6\ISCC.exe"

if defined INNO_EXE (
    echo Compiling Setup.exe installer with Inno Setup...
    "%INNO_EXE%" "tools\gym_installer.iss"
    if !ERRORLEVEL! EQU 0 (
        echo [SUCCESS] Setup Installer created: dist\MG-Raqeem-Gym-Setup-v1.0.exe
    )
) else (
    echo [INFO] Inno Setup compiler not found in Program Files.
    echo Portable release ready in: dist\MG-Raqeem-Gym-v1.0.zip
)

echo.
echo ==============================================================
echo   BUILD COMPLETED SUCCESSFULLY!
echo   Output folder: %CD%\dist\
echo ==============================================================
echo.
pause
