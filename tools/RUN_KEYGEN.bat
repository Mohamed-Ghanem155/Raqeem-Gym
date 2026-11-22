@echo off
title MG-Raqeem Gym License Keygen
cd /d "%~dp0"
python keygen_gui.py
if errorlevel 1 (
    echo.
    echo Running CLI Keygen fallback...
    python keygen_cli.py
    pause
)
