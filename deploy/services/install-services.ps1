<#
.SYNOPSIS
Registers FileBrowser Quantum and cloudflared as Windows services that run under your own Windows account.

.DESCRIPTION
Run this in an elevated Windows PowerShell, after deploy\fbq\install.ps1 and deploy\cloudflared\install.ps1,
and after C:\_Utility\cloudflared\config.yml exists (see deploy\cloudflared\config.yml).

What it does, in order:
 1. Checks elevation and that both programs and their configs are in place.
 2. Asks for your Windows account password with Get-Credential and checks it before changing anything.
    The password is only handed to the Service Control Manager; it is never printed or written to a file.
 3. Downloads WinSW (pinned release) into a new empty temporary directory, checks its SHA-256 and places it
    with filebrowser-service.xml in C:\_Utility\filebrowser-quantum\service.
 4. Grants the account the "Log on as a service" right (SeServiceLogonRight).
 5. Stops and deletes the two services if they already exist (only if they run the expected executables;
    a same-named service running anything else stops the script), then registers them again as Manual:
    FileBrowserQuantum through WinSW (FileBrowser Quantum has no service mode of its own) and
    Cloudflared directly (cloudflared implements the Windows service protocol itself).
    It switches both to your account and only then sets them to Automatic. If any of this fails,
    both services are removed again, so no LocalSystem service is left to start at boot.
 6. Stops temporary FileBrowser/cloudflared processes started by hand from the same executables,
    starts the services and checks that 127.0.0.1:8090 is listening and that the cloudflared log shows
    "Registered tunnel connection". A service that fails to start is reported, the status table is still
    printed, and the script exits with code 1.
Running it again re-registers both services from the repository files.

Services run as your account so that uploaded files are owned by you, not by SYSTEM.
If you change your Windows password, run this script again; otherwise the services fail to start.

This file is kept ASCII-only: Windows PowerShell 5.1 reads BOM-less scripts in the ANSI code page.

.PARAMETER SkipCredentialCheck
Skips checking the password against the local account database before registering.
Use only if the check rejects a password you know is right.

.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File deploy\services\install-services.ps1
#>
[CmdletBinding()]
param(
    [switch]$SkipCredentialCheck
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Pinned WinSW release. v2.12.0 is the last 2.x release that was stable for years before the 2.13/2.14 series
# of late 2026. GitHub publishes no digest for its assets; the value below is the one Scoop's main bucket
# recorded for this asset on 2023-01-28 (commit 5ea81de909) and matches the file downloaded on 2026-12-02.
$WinswVersion = 'v2.12.0'
$WinswAsset   = 'WinSW-x64.exe'
$WinswSha256  = '05B82D46AD331CC16BDC00DE5C6332C1EF818DF8CEEFCD49C726553209B3A0DA'
$WinswUrl     = "https://github.com/winsw/winsw/releases/download/$WinswVersion/$WinswAsset"

$FbqDir           = 'C:\_Utility\filebrowser-quantum'
$FbqExe           = Join-Path $FbqDir 'filebrowser.exe'
$FbqConfig        = Join-Path $FbqDir 'config.yaml'
$FbqServiceDir    = Join-Path $FbqDir 'service'
$FbqLogDir        = Join-Path $FbqDir 'logs'
$FbqPort          = 8090
$WrapperExe       = Join-Path $FbqServiceDir 'filebrowser-service.exe'
$WrapperXml       = Join-Path $FbqServiceDir 'filebrowser-service.xml'
$WrapperXmlSource = Join-Path $PSScriptRoot 'filebrowser-service.xml'

$CfDir         = 'C:\_Utility\cloudflared'
$CfExe         = Join-Path $CfDir 'cloudflared.exe'
$CfConfig      = Join-Path $CfDir 'config.yml'
$CfLogDir      = Join-Path $CfDir 'logs'
$CfLog         = Join-Path $CfLogDir 'cloudflared.log'
# Same name as `cloudflared service install` uses, so that command reports "already exists"
# instead of adding a second connector running as LocalSystem.
$CfServiceName = 'Cloudflared'
# --no-autoupdate: the binary is pinned; a service must not replace itself.
# --log-directory: rotating log (1 MB x 5 files, cloudflared logger defaults). --logfile would never rotate.
$CfBinPath     = '"{0}" tunnel --config "{1}" --no-autoupdate --log-directory "{2}" run' -f $CfExe, $CfConfig, $CfLogDir

function Get-Sha256 {
    param([string]$Path)
    (Get-FileHash -Path $Path -Algorithm SHA256).Hash.ToUpperInvariant()
}

function Wait-Condition {
    param([scriptblock]$Test, [int]$TimeoutSec)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        if (& $Test) { return $true }
        Start-Sleep -Seconds 1
    }
    return [bool](& $Test)
}

function Invoke-Native {
    # Windows PowerShell 5.1 can turn a native program's stderr into a terminating error under
    # $ErrorActionPreference = 'Stop', so native calls run with 'Continue' and are judged by exit code.
    param([string]$FilePath, [string[]]$Arguments, [switch]$Quiet)
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        if ($Quiet) { & $FilePath @Arguments | Out-Null } else { & $FilePath @Arguments | Out-Host }
    } finally {
        $ErrorActionPreference = $previous
    }
    return $LASTEXITCODE
}

function Remove-ServiceIfPresent {
    # Deletes the service only if it runs the expected executable, so a same-named service
    # that belongs to something else is never removed.
    param([string]$Name, [string]$ExpectedExe)
    $svc = Get-Service -Name $Name -ErrorAction SilentlyContinue
    if (-not $svc) { return }
    $pathName = (Get-CimInstance -ClassName Win32_Service -Filter "Name='$Name'").PathName
    if (-not $pathName -or $pathName.IndexOf($ExpectedExe, [StringComparison]::OrdinalIgnoreCase) -lt 0) {
        throw "A service named $Name exists but does not run $ExpectedExe (its command line: $pathName). Remove or rename it yourself; this script will not touch it."
    }
    if ($svc.Status -ne 'Stopped') {
        Write-Host "Stopping service $Name"
        Stop-Service -Name $Name -Force
    }
    $code = Invoke-Native -FilePath 'sc.exe' -Arguments @('delete', $Name) -Quiet
    if ($code -ne 0) {
        throw "sc.exe delete $Name failed (exit code $code)."
    }
    # An open Services console keeps a handle and leaves the service "marked for deletion".
    $gone = Wait-Condition -TimeoutSec 30 -Test { -not (Get-Service -Name $Name -ErrorAction SilentlyContinue) }
    if (-not $gone) {
        throw "Service $Name is marked for deletion but still exists. Close the Services console and Event Viewer, then run this script again."
    }
    Write-Host "Removed existing service $Name"
}

function Set-ServiceLogon {
    param([string]$Name, [string]$StartName, [System.Management.Automation.PSCredential]$Credential)
    $svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='$Name'"
    $result = Invoke-CimMethod -InputObject $svc -MethodName Change -Arguments @{ StartName = $StartName; StartPassword = $Credential.GetNetworkCredential().Password }
    if ($result.ReturnValue -ne 0) {
        throw "Setting the logon account of $Name failed (Win32_Service.Change returned $($result.ReturnValue))."
    }
}

function Stop-TemporaryProcess {
    param([string]$ExePath)
    $name = [IO.Path]::GetFileNameWithoutExtension($ExePath)
    $procs = Get-Process -Name $name -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and ($_.Path -ieq $ExePath) }
    foreach ($p in $procs) {
        Write-Host "Stopping temporary process $name (PID $($p.Id))"
        Stop-Process -Id $p.Id -Force
        $p.WaitForExit(15000) | Out-Null
    }
}

function Get-TextAfterOffset {
    param([string]$Path, [long]$Offset)
    if (-not (Test-Path $Path)) { return '' }
    # cloudflared keeps the file open for writing.
    $fs = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
    try {
        if ($fs.Length -lt $Offset) { $Offset = 0 }  # rotated since the offset was taken
        $fs.Seek($Offset, [IO.SeekOrigin]::Begin) | Out-Null
        $reader = New-Object IO.StreamReader($fs)
        return $reader.ReadToEnd()
    } finally {
        $fs.Dispose()
    }
}

# --- 1. Preconditions -------------------------------------------------------------------------

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this script in an elevated PowerShell (Run as administrator).'
}

foreach ($path in @($FbqExe, $FbqConfig, $CfExe, $WrapperXmlSource)) {
    if (-not (Test-Path $path)) { throw "Not found: $path. Run deploy\fbq\install.ps1 and deploy\cloudflared\install.ps1 first." }
}
if (-not (Test-Path $CfConfig)) {
    throw "Not found: $CfConfig. Create it from deploy\cloudflared\config.yml (see docs\works\26-11-27-file-manager\implementation.md)."
}

# The service account reads the credentials file through the absolute path in config.yml.
# Only the path is read here; the file itself is a secret and is not opened.
$credLine = Select-String -Path $CfConfig -Pattern '^\s*credentials-file:\s*(.+?)\s*$' | Select-Object -First 1
if (-not $credLine) { throw "No credentials-file line in $CfConfig." }
$credPath = $credLine.Matches[0].Groups[1].Value.Trim('"', "'")
if ($credPath -match '<[A-Z_]+>') { throw "$CfConfig still contains a placeholder." }
if (-not [IO.Path]::IsPathRooted($credPath)) { throw "credentials-file in $CfConfig must be an absolute path." }
if (-not (Test-Path -LiteralPath $credPath)) { throw "The credentials file named in $CfConfig does not exist." }

$code = Invoke-Native -FilePath $CfExe -Arguments @('tunnel', '--config', $CfConfig, 'ingress', 'validate') -Quiet
if ($code -ne 0) { throw "cloudflared rejected the ingress rules in $CfConfig." }

$FbqServiceName = ([xml](Get-Content -Path $WrapperXmlSource -Raw -Encoding UTF8)).service.id
if (-not $FbqServiceName) { throw "No <id> in $WrapperXmlSource." }

# --- 2. Credentials ---------------------------------------------------------------------------

# Prefill the bare user name: on 26-12-02 the credential dialog would not accept ".\user". The script adds ".\" itself.
$cred = Get-Credential -UserName $env:USERNAME -Message 'Windows account the services run as. Use your account password, not the Windows Hello PIN.'
if (-not $cred) { throw 'No credentials were entered.' }
# A leading backslash ("\user") is a common typo for ".\user".
$userName = $cred.UserName.TrimStart('\')
if ($userName -match '^(?<domain>[^\\]+)\\(?<user>.+)$') {
    $accountDomain = $Matches['domain']
    $accountUser = $Matches['user']
} else {
    $accountDomain = '.'
    $accountUser = $userName
}
$isLocalAccount = ($accountDomain -eq '.') -or ($accountDomain -ieq $env:COMPUTERNAME)
if ($isLocalAccount) {
    $startName = ".\$accountUser"
    $ntAccount = "$env:COMPUTERNAME\$accountUser"
} else {
    $startName = "$accountDomain\$accountUser"
    $ntAccount = $startName
}

try {
    if ([string]::IsNullOrEmpty($cred.GetNetworkCredential().Password)) {
        throw 'The password is empty. Windows does not let an account without a password run a service.'
    }
    if ($isLocalAccount -and -not $SkipCredentialCheck) {
        Add-Type -AssemblyName System.DirectoryServices.AccountManagement
        $ctx = New-Object System.DirectoryServices.AccountManagement.PrincipalContext([System.DirectoryServices.AccountManagement.ContextType]::Machine)
        try {
            $valid = $ctx.ValidateCredentials($accountUser, $cred.GetNetworkCredential().Password)
        } finally {
            $ctx.Dispose()
        }
        if (-not $valid) {
            throw "The password for $startName was rejected. Nothing was changed."
        }
        Write-Host "Credentials checked for $startName"
    }

    # --- 3. WinSW ---------------------------------------------------------------------------------

    foreach ($dir in @($FbqServiceDir, $FbqLogDir, $CfLogDir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
    }

    if ((Test-Path $WrapperExe) -and ((Get-Sha256 $WrapperExe) -eq $WinswSha256)) {
        Write-Host "WinSW $WinswVersion already in place and verified: $WrapperExe"
    } else {
        # Download into a fresh empty directory and treat the file as untrusted until the hash matches.
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ("winsw-download-" + [Guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmp | Out-Null
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            $tmpExe = Join-Path $tmp $WinswAsset
            Write-Host "Downloading $WinswUrl"
            Invoke-WebRequest -Uri $WinswUrl -OutFile $tmpExe -UseBasicParsing
            $actual = Get-Sha256 $tmpExe
            if ($actual -ne $WinswSha256) {
                throw "SHA-256 mismatch for $WinswAsset. expected $WinswSha256, got $actual. Nothing was installed."
            }
            Write-Host "SHA-256 verified: $actual"
            # The wrapper is locked while its service runs; stop it before replacing the file.
            Remove-ServiceIfPresent -Name $FbqServiceName -ExpectedExe $WrapperExe
            Copy-Item -Path $tmpExe -Destination $WrapperExe -Force
        } finally {
            Remove-Item -Recurse -Force -Path $tmp -ErrorAction SilentlyContinue
        }
    }
    Copy-Item -Path $WrapperXmlSource -Destination $WrapperXml -Force

    # --- 4. Log on as a service -------------------------------------------------------------------

    if (-not ('RfmLsa' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security.Principal;

public static class RfmLsa
{
    [StructLayout(LayoutKind.Sequential)]
    private struct LSA_UNICODE_STRING { public ushort Length; public ushort MaximumLength; public IntPtr Buffer; }

    [StructLayout(LayoutKind.Sequential)]
    private struct LSA_OBJECT_ATTRIBUTES
    {
        public int Length; public IntPtr RootDirectory; public IntPtr ObjectName;
        public uint Attributes; public IntPtr SecurityDescriptor; public IntPtr SecurityQualityOfService;
    }

    [DllImport("advapi32.dll")]
    private static extern uint LsaOpenPolicy(IntPtr systemName, ref LSA_OBJECT_ATTRIBUTES attributes, uint access, out IntPtr policy);

    [DllImport("advapi32.dll")]
    private static extern uint LsaAddAccountRights(IntPtr policy, byte[] accountSid, LSA_UNICODE_STRING[] rights, uint count);

    [DllImport("advapi32.dll")]
    private static extern uint LsaClose(IntPtr policy);

    [DllImport("advapi32.dll")]
    private static extern int LsaNtStatusToWinError(uint status);

    private const uint POLICY_CREATE_ACCOUNT = 0x00000010;
    private const uint POLICY_LOOKUP_NAMES = 0x00000800;

    // Adds a user right such as SeServiceLogonRight to an account. Adding a right the account already has is a no-op.
    public static void AddRight(string account, string right)
    {
        var sid = (SecurityIdentifier)new NTAccount(account).Translate(typeof(SecurityIdentifier));
        var sidBytes = new byte[sid.BinaryLength];
        sid.GetBinaryForm(sidBytes, 0);

        var attributes = new LSA_OBJECT_ATTRIBUTES();
        attributes.Length = Marshal.SizeOf(typeof(LSA_OBJECT_ATTRIBUTES));
        IntPtr policy;
        uint status = LsaOpenPolicy(IntPtr.Zero, ref attributes, POLICY_CREATE_ACCOUNT | POLICY_LOOKUP_NAMES, out policy);
        if (status != 0) throw new Win32Exception(LsaNtStatusToWinError(status));
        try
        {
            var name = new LSA_UNICODE_STRING();
            name.Buffer = Marshal.StringToHGlobalUni(right);
            name.Length = (ushort)(right.Length * 2);
            name.MaximumLength = (ushort)((right.Length + 1) * 2);
            try { status = LsaAddAccountRights(policy, sidBytes, new[] { name }, 1); }
            finally { Marshal.FreeHGlobal(name.Buffer); }
            if (status != 0) throw new Win32Exception(LsaNtStatusToWinError(status));
        }
        finally { LsaClose(policy); }
    }
}
'@
    }
    [RfmLsa]::AddRight($ntAccount, 'SeServiceLogonRight')
    Write-Host "Granted 'Log on as a service' to $startName"

    # --- 5. Register ------------------------------------------------------------------------------

    Remove-ServiceIfPresent -Name $FbqServiceName -ExpectedExe $WrapperExe
    Remove-ServiceIfPresent -Name $CfServiceName -ExpectedExe $CfExe

    # Both services are created as Manual and LocalSystem, and become Automatic only after the account
    # switch succeeded for both, so a failure never leaves a LocalSystem service that starts at boot.
    # On any failure the half-registered services are removed again.
    try {
        # WinSW registers the service with the failure actions from the XML (startmode Manual);
        # the account is set below so that the password never has to be written into the XML.
        $code = Invoke-Native -FilePath $WrapperExe -Arguments @('install')
        if ($code -ne 0) { throw "WinSW install failed (exit code $code)." }

        New-Service -Name $CfServiceName -BinaryPathName $CfBinPath -StartupType Manual `
            -DisplayName 'Cloudflare Tunnel (remote-file-manager)' `
            -Description 'Connects files.spiaminto.com to FileBrowser Quantum on 127.0.0.1:8090.' | Out-Null
        # Restart on failure: 10 s, 10 s, then every 60 s; reset the count after a day without failures.
        # failureflag 1 also applies the actions when cloudflared stops itself with an error.
        $code = Invoke-Native -FilePath 'sc.exe' -Arguments @('failure', $CfServiceName, 'reset=', '86400', 'actions=', 'restart/10000/restart/10000/restart/60000') -Quiet
        if ($code -ne 0) { throw "sc.exe failure $CfServiceName failed (exit code $code)." }
        $code = Invoke-Native -FilePath 'sc.exe' -Arguments @('failureflag', $CfServiceName, '1') -Quiet
        if ($code -ne 0) { throw "sc.exe failureflag $CfServiceName failed (exit code $code)." }
        Write-Host "Registered service $CfServiceName"

        Set-ServiceLogon -Name $FbqServiceName -StartName $startName -Credential $cred
        Set-ServiceLogon -Name $CfServiceName -StartName $startName -Credential $cred
        Write-Host "Both services set to run as $startName"

        Set-Service -Name $FbqServiceName -StartupType Automatic
        Set-Service -Name $CfServiceName -StartupType Automatic
        Write-Host 'Both services set to start automatically at boot'
    } catch {
        # Keep the original error; the nested catch below would otherwise replace $_.
        $registrationError = $_
        Write-Warning "Registration failed: $($registrationError.Exception.Message) Removing the partly registered services."
        foreach ($pair in @(@($FbqServiceName, $WrapperExe), @($CfServiceName, $CfExe))) {
            try {
                Remove-ServiceIfPresent -Name $pair[0] -ExpectedExe $pair[1]
            } catch {
                Write-Warning "Could not remove $($pair[0]): $($_.Exception.Message)"
            }
        }
        throw $registrationError
    }
} finally {
    $cred = $null
}

# --- 6. Switch over and check -----------------------------------------------------------------

Stop-TemporaryProcess -ExePath $FbqExe
Stop-TemporaryProcess -ExePath $CfExe

$failed = $false
$logonHint = 'Error 1069 means the logon failed: wrong or changed password. Run this script again with the right password.'

Write-Host "Starting $FbqServiceName"
$listening = $false
try {
    Start-Service -Name $FbqServiceName
    $listening = Wait-Condition -TimeoutSec 90 -Test {
        [bool](Get-NetTCPConnection -LocalAddress 127.0.0.1 -LocalPort $FbqPort -State Listen -ErrorAction SilentlyContinue)
    }
} catch {
    $failed = $true
    Write-Warning "Could not start ${FbqServiceName}: $($_.Exception.Message) $($_.Exception.InnerException.Message) $logonHint"
}

$logOffset = 0
if (Test-Path $CfLog) { $logOffset = (Get-Item $CfLog).Length }
Write-Host "Starting $CfServiceName"
$registered = $false
try {
    Start-Service -Name $CfServiceName
    $registered = Wait-Condition -TimeoutSec 60 -Test {
        (Get-TextAfterOffset -Path $CfLog -Offset $logOffset) -match 'Registered tunnel connection'
    }
} catch {
    $failed = $true
    Write-Warning "Could not start ${CfServiceName}: $($_.Exception.Message) $($_.Exception.InnerException.Message) $logonHint"
}

Get-CimInstance -ClassName Win32_Service -Filter "Name='$FbqServiceName' OR Name='$CfServiceName'" |
    Select-Object Name, State, StartMode, StartName |
    Format-Table -AutoSize | Out-String | Write-Host

if ($listening) {
    Write-Host "OK: 127.0.0.1:$FbqPort is listening."
} else {
    $failed = $true
    Write-Warning "127.0.0.1:$FbqPort is not listening after 90 s. See $FbqLogDir."
}
if ($registered) {
    Write-Host "OK: cloudflared registered a tunnel connection."
} else {
    $failed = $true
    Write-Warning "No 'Registered tunnel connection' in $CfLog after 60 s. See that log."
}
if ($failed) { exit 1 }
Write-Host 'Done.'
