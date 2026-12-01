<#
.SYNOPSIS
Stops and removes the FileBrowserQuantum and Cloudflared Windows services.

.DESCRIPTION
Run this in an elevated Windows PowerShell. It only removes the two service registrations.
Programs, configs, data, logs and the WinSW copy under C:\_Utility stay where they are, and the
"Log on as a service" right granted by install-services.ps1 is left on the account.
After this, nothing serves files.spiaminto.com until the services are installed again or the
programs are started by hand (see docs\works\26-11-27-file-manager\implementation.md).

This file is kept ASCII-only: Windows PowerShell 5.1 reads BOM-less scripts in the ANSI code page.

.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File deploy\services\uninstall-services.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$WrapperXmlSource = Join-Path $PSScriptRoot 'filebrowser-service.xml'
$CfServiceName    = 'Cloudflared'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this script in an elevated PowerShell (Run as administrator).'
}

$FbqServiceName = ([xml](Get-Content -Path $WrapperXmlSource -Raw -Encoding UTF8)).service.id
if (-not $FbqServiceName) { throw "No <id> in $WrapperXmlSource." }

# Executables the two services must run; a same-named service running anything else is left alone.
$expectedExe = @{
    $CfServiceName  = 'C:\_Utility\cloudflared\cloudflared.exe'
    $FbqServiceName = 'C:\_Utility\filebrowser-quantum\service\filebrowser-service.exe'
}

# Stop the tunnel first so that no request reaches a stopping FileBrowser.
foreach ($name in @($CfServiceName, $FbqServiceName)) {
    $svc = Get-Service -Name $name -ErrorAction SilentlyContinue
    if (-not $svc) {
        Write-Host "Service $name is not installed."
        continue
    }
    $pathName = (Get-CimInstance -ClassName Win32_Service -Filter "Name='$name'").PathName
    if (-not $pathName -or $pathName.IndexOf($expectedExe[$name], [StringComparison]::OrdinalIgnoreCase) -lt 0) {
        throw "A service named $name exists but does not run $($expectedExe[$name]) (its command line: $pathName). Not touching it."
    }
    if ($svc.Status -ne 'Stopped') {
        Write-Host "Stopping service $name"
        Stop-Service -Name $name -Force
    }
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & sc.exe delete $name | Out-Null } finally { $ErrorActionPreference = $previous }
    if ($LASTEXITCODE -ne 0) { throw "sc.exe delete $name failed (exit code $LASTEXITCODE)." }
    Write-Host "Removed service $name"
}

Write-Host 'Done. Binaries, configs, data and logs were left in place.'
