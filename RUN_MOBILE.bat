@echo off
cd /d "%~dp0"
echo RunningRa qeem Gym on mobile with the mobile theme...
call flutter run --dart-define=MOBILE_THEME=true %*
