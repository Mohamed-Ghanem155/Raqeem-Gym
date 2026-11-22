Set-Location -Path $PSScriptRoot

if (-not (Test-Path "dist\MG-Raqeem-Gym-v1.0")) {
    New-Item -ItemType Directory -Path "dist\MG-Raqeem-Gym-v1.0" -Force | Out-Null
}

Copy-Item -Path "build\windows\x64\runner\Release\*" -Destination "dist\MG-Raqeem-Gym-v1.0" -Recurse -Force

if (-not (Test-Path "dist\MG-Raqeem-Gym-v1.0\flutter_windows.dll")) {
    if (Test-Path "C:\flutter\bin\cache\artifacts\engine\windows-x64-release\flutter_windows.dll") {
        Copy-Item -Path "C:\flutter\bin\cache\artifacts\engine\windows-x64-release\flutter_windows.dll" -Destination "dist\MG-Raqeem-Gym-v1.0\flutter_windows.dll" -Force
    }
}

$batContent = "@echo off`r`ncd /d `"%~dp0`"`r`nstart `"`" `"%~dp0gym.exe`""
Set-Content -Path "dist\MG-Raqeem-Gym-v1.0\run_app.bat" -Value $batContent

if (Test-Path "dist\MG-Raqeem-Gym-v1.0.zip") {
    Remove-Item -Path "dist\MG-Raqeem-Gym-v1.0.zip" -Force
}

Compress-Archive -Path "dist\MG-Raqeem-Gym-v1.0\*" -DestinationPath "dist\MG-Raqeem-Gym-v1.0.zip" -Force
Write-Host "MG-Raqeem Gym packaged successfully in dist!"
