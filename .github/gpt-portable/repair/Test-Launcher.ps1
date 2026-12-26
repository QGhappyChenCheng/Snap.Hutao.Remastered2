# Windows PowerShell 5.1, in a disposable directory on a fresh runner.
param([Parameter(Mandatory)][string]$Version, [Parameter(Mandatory)][string]$Path)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
trap { Write-Output "::error::Line $($_.InvocationInfo.ScriptLineNumber) $($_.Exception.Message -replace '[\r\n]+',' ')"; exit 1 }
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or !$env:RUNNER_TEMP) { throw 'Hosted runner required' }
$root = Join-Path $env:RUNNER_TEMP "Hutao Launcher Test $Version"
if (Test-Path $root) { throw 'Launcher test folder already exists' }
$launcher = "$root\Snap.Hutao.Portable.exe"
$scriptPath = "$root\Update-Portable.cmd"
$marker = "$root\App\.local-components-checked"
$signal = "$root\App\started.txt"
$hasSync = [Version]$Version -ge [Version]'0.2.6.261226'
New-Item -ItemType Directory -Path "$root\App" -Force | Out-Null
foreach ($file in 'Snap.Hutao.Portable.exe','portable-version.txt','Update-Portable.cmd') {
    Copy-Item -LiteralPath (Join-Path $Path $file) -Destination $root
}
Set-Location $root
$info = (Get-Item $launcher).VersionInfo
if ($info.ProductVersion.Split('+')[0] -ne $Version -or $info.FileVersion -ne ($Version.Substring(0,5) + '.0')) {
    throw "Unexpected launcher version $($info.ProductVersion) / $($info.FileVersion)"
}
$before = (Get-FileHash $scriptPath).Hash
$output = cmd.exe /d /c 'Update-Portable.cmd -CheckOnly -NonInteractive -Force' | Out-String
$url = 'https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/download/v0.2.9.261226/Snap.Hutao.Remastered-0.2.9.261226-Portable-Full-win-x64.zip'
if ($LASTEXITCODE -or !$output.Contains($url) -or !$output.Contains($Version) -or (Test-Path $marker)) {
    throw "Wrong update choice for $Version. $output"
}
New-Item -ItemType File -Path 'App/resources.pri' | Out-Null
Add-Type -OutputAssembly "$root\App\Snap.Hutao.Remastered.exe" -OutputType WindowsApplication -TypeDefinition @'
using System;
using System.IO;
internal static class Probe {
    static void Main(string[] args) {
        File.WriteAllLines("started.txt", new [] { Environment.GetEnvironmentVariable("SNAP_HUTAO_PROFILE_ROOT"), string.Join("|",args) });
    }
}
'@
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class TestDialog {
    [DllImport("user32.dll")]
    private static extern IntPtr GetDlgItem(IntPtr window, int id);
    [DllImport("user32.dll")]
    private static extern IntPtr SendMessage(IntPtr window, int message, IntPtr w, IntPtr l);
    public static bool Decline(System.Diagnostics.Process process, bool allowed) {
        if (process.HasExited) return false;
        IntPtr window;
        try { window = process.MainWindowHandle; }
        catch (InvalidOperationException) { return false; }
        if (window == IntPtr.Zero) return false;
        IntPtr button = GetDlgItem(window, 7);
        if (button == IntPtr.Zero) return false;
        if (!allowed) throw new Exception("Unexpected update question");
        SendMessage(button, 0xf5, IntPtr.Zero, IntPtr.Zero);
        return true;
    }
}
'@
function Invoke-Probe([bool]$CheckNetwork) {
    if (Test-Path $signal) { Remove-Item $signal }
    $arguments = 'first "two words"'
    if (!$CheckNetwork) { $arguments += ' --skip-update-check' }
    $p = Start-Process -FilePath $launcher -WorkingDirectory $root -ArgumentList $arguments -PassThru
    $null = $p.Handle
    $offered = $false
    try {
        for ($i = 0; $i -lt 250 -and !$p.HasExited; $i++) {
            Start-Sleep -Milliseconds 100
            $p.Refresh()
            if ([TestDialog]::Decline($p, ($CheckNetwork -and $Version -ne '0.2.9.261226'))) {
                $offered = $true
                break
            }
        }
        if (!$p.WaitForExit(10000) -or $p.ExitCode -ne 0) { throw "Launcher error $($p.ExitCode) $($p.MainWindowTitle)" }
    } finally {
        if (!$p.HasExited) { $p.Kill() }
    }
    for ($i=0; $i -lt 50 -and !(Test-Path $signal); $i++) { Start-Sleep -Milliseconds 100 }
    $lines = [IO.File]::ReadAllLines($signal)
    if ($lines[0] -ne "$root\Snap.Hutao.Data" -or $lines[1] -ne 'first|two words' -or !(Test-Path $lines[0])) {
        throw 'Argument forwarding or profile isolation failed'
    }
    return $offered
}
# A changed .cmd must never be invoked for unattended local sync.
Add-Content -Path $scriptPath -Value ' ' -Encoding ASCII
$null = Invoke-Probe $false
if (Test-Path $marker) { throw 'Modified updater executed' }
Copy-Item "$Path\Update-Portable.cmd" $scriptPath -Force
if ((Get-FileHash $scriptPath).Hash -ne $before) { throw 'Did not restore the exact release script' }
$null = Invoke-Probe $false
if ((Test-Path $marker) -ne $hasSync) { throw 'Incorrect first-run sync behavior' }
$offered = Invoke-Probe $true
if (!$offered -and $Version -ne '0.2.9.261226') { $offered = Invoke-Probe $true }
if (!$offered -and $Version -ne '0.2.9.261226') { throw 'No update offered for a previous version' }
Write-Output "::notice::$Version checked the live Full URL, script pin, profile, launch arguments and update prompt (shown=$offered)"
