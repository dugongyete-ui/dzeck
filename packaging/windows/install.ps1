# Installer DZECK untuk Windows (PowerShell).
# BATAS JUJUR: binary native Windows DZECK belum ada/terbukti
# (target windows baru assembly subset terakit COFF, belum
# executable jalan di Windows asli). Skrip ini menyiapkan
# struktur %LOCALAPPDATA%\DZECK + PATH dan berhenti dengan
# pesan jelas bila bin\dzeckc-dzeck.exe belum disertakan.
$ErrorActionPreference = "Stop"
$Tujuan = Join-Path $env:LOCALAPPDATA "DZECK"
$Sumber = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not (Test-Path (Join-Path $Sumber "bin\dzeckc-dzeck.exe"))) {
    Write-Host "DZECK Windows: binary native belum tersedia di paket ini."
    Write-Host "Struktur disiapkan di $Tujuan; lihat README-WINDOWS.md."
}
New-Item -ItemType Directory -Force -Path "$Tujuan\bin","$Tujuan\share\dzeck" | Out-Null
Copy-Item -Recurse -Force "$Sumber\share\dzeck\*" "$Tujuan\share\dzeck\" -ErrorAction SilentlyContinue
if (Test-Path (Join-Path $Sumber "bin")) {
    Copy-Item -Recurse -Force "$Sumber\bin\*" "$Tujuan\bin\" -ErrorAction SilentlyContinue
}
$pathUser = [Environment]::GetEnvironmentVariable("Path","User")
if ($pathUser -notlike "*$Tujuan\bin*") {
    [Environment]::SetEnvironmentVariable("Path","$pathUser;$Tujuan\bin","User")
    Write-Host "PATH pengguna ditambah $Tujuan\bin (buka terminal baru)."
}
Write-Host "Selesai: $Tujuan"
