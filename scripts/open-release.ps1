$ErrorActionPreference = "Stop"
$releaseUrl = "https://github.com/DimasikBog/AMID-Offgrid/releases/latest"
Start-Process $releaseUrl
Write-Host "Release page opened. Download the Windows ZIP, extract the full folder, and launch amid_offgrid.exe."
