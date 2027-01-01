# Windows DPAPI ties each backup to the current user profile.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security
$dev = Join-Path $PSScriptRoot '..\dev'
$files = Get-ChildItem -Path $dev -Filter 'terraform.tfstate*' -File
if (!$files) { throw 'No default workspace state files found.' }
$folder = Join-Path $env:LOCALAPPDATA ('platform-governance-lab\state\' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $folder -Force | Out-Null
foreach ($file in $files) {
    $bytes = [IO.File]::ReadAllBytes($file.FullName)
    $path = Join-Path $folder ($file.Name + '.dpapi')
    $encrypted = [Security.Cryptography.ProtectedData]::Protect($bytes, $null, 'CurrentUser')
    [IO.File]::WriteAllBytes($path, $encrypted)
    $check = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($path), $null, 'CurrentUser')
    if (![Linq.Enumerable]::SequenceEqual($bytes, $check)) { throw 'State backup verification failed.' }
}
Write-Output "Verified encrypted backups in $folder"
