<#
.SYNOPSIS
Installs the pinned cloudflared release into the install directory.

.DESCRIPTION
Downloads cloudflared-windows-amd64.exe for the pinned release into a new empty temporary directory,
checks its SHA-256 against the digest GitHub publishes for the release asset and its Authenticode
signature (valid, signed by Cloudflare, Inc.), and only then copies it into the install directory
as cloudflared.exe. Creates the logs directory.
It never creates or overwrites config.yml: that file holds the tunnel ID and the path to the tunnel
credentials, so it is made by hand from config.yml in this folder
(see docs\works\26-11-27-file-manager\implementation.md).
It does not log in, create a tunnel, register a service or start cloudflared.

This file is kept ASCII-only: Windows PowerShell 5.1 reads BOM-less scripts in the ANSI code page.

.PARAMETER InstallDir
Install directory. Defaults to C:\_Utility\cloudflared.

.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File deploy\cloudflared\install.ps1
#>
[CmdletBinding()]
param(
    [string]$InstallDir = 'C:\_Utility\cloudflared'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Pinned release. To upgrade, change the version and digest together and take the digest from
# `gh api repos/cloudflare/cloudflared/releases/tags/<tag> --jq '.assets[] | select(.name=="cloudflared-windows-amd64.exe") | .digest'`.
$Version        = '2026.11.2'
$AssetName      = 'cloudflared-windows-amd64.exe'
$ExpectedSha256 = '555B46C85582461D189CAC30D14AD05480D612613801BE9F110B8CE08C5B2113'
$SignerPrefix   = 'CN="Cloudflare, Inc."'
$DownloadUrl    = "https://github.com/cloudflare/cloudflared/releases/download/$Version/$AssetName"

$ExePath    = Join-Path $InstallDir 'cloudflared.exe'
$ConfigPath = Join-Path $InstallDir 'config.yml'

function Get-Sha256 {
    param([string]$Path)
    (Get-FileHash -Path $Path -Algorithm SHA256).Hash.ToUpperInvariant()
}

# A running instance (the Cloudflared service or a manual run) locks the exe.
$running = Get-Process -Name 'cloudflared' -ErrorAction SilentlyContinue |
    Where-Object { $_.Path -and ($_.Path -ieq $ExePath) }
if ($running) {
    throw "cloudflared is running from $ExePath (PID $($running.Id -join ', ')). Stop it first (Stop-Service Cloudflared)."
}

foreach ($dir in @($InstallDir, (Join-Path $InstallDir 'logs'))) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
}

if ((Test-Path $ExePath) -and ((Get-Sha256 $ExePath) -eq $ExpectedSha256)) {
    Write-Host "cloudflared $Version already installed and verified: $ExePath"
} else {
    # Download into a fresh empty directory and treat the file as untrusted until both checks pass.
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("cloudflared-download-" + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $tmpExe = Join-Path $tmp $AssetName
        Write-Host "Downloading $DownloadUrl"
        Invoke-WebRequest -Uri $DownloadUrl -OutFile $tmpExe -UseBasicParsing
        $actual = Get-Sha256 $tmpExe
        if ($actual -ne $ExpectedSha256) {
            throw "SHA-256 mismatch for $AssetName. expected $ExpectedSha256, got $actual. Nothing was installed."
        }
        Write-Host "SHA-256 verified: $actual"
        $sig = Get-AuthenticodeSignature -FilePath $tmpExe
        if ($sig.Status -ne 'Valid' -or -not $sig.SignerCertificate.Subject.StartsWith($SignerPrefix)) {
            throw "Authenticode check failed for $AssetName (status $($sig.Status)). Nothing was installed."
        }
        Write-Host "Authenticode signature valid, signer $SignerPrefix"
        Copy-Item -Path $tmpExe -Destination $ExePath -Force
    } finally {
        Remove-Item -Recurse -Force -Path $tmp -ErrorAction SilentlyContinue
    }
}

if (Test-Path $ConfigPath) {
    Write-Host "Existing config left as is: $ConfigPath"
} else {
    Write-Host "No $ConfigPath yet. Create the tunnel and the config as described in docs\works\26-11-27-file-manager\implementation.md."
}
Write-Host 'Done.'
