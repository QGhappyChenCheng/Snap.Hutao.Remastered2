# A same-version repair must refresh both bootstrapper files and leave the installed profile alone.
[CmdletBinding()]
param(
    [Parameter(Mandatory, ParameterSetName='Original')][string]$Original,
    [Parameter(Mandatory, ParameterSetName='Interrupted')][string]$PreviousLauncher
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
trap { Write-Output "::error::Line $($_.InvocationInfo.ScriptLineNumber) $($_.Exception.Message -replace '[\r\n]+', ' ')"; exit 1 }
$interrupted = $PSCmdlet.ParameterSetName -eq 'Interrupted'
$folder = if ($interrupted) { Join-Path $env:RUNNER_TEMP 'Hutao Update' } else { Join-Path $env:RUNNER_TEMP 'Hutao Full' }
if ($env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or $env:GITHUB_REPOSITORY_ID -ne '1508607949') {
    throw 'Expected the hosted GPTRefrash workflow'
}
$exe = 'Snap.Hutao.Portable.exe'
$cmd = 'Update-Portable.cmd'
$version = '0.2.8.261226'
$published = "https://github.com/$env:GITHUB_REPOSITORY/releases/download/v$version"
$oldExe = 'afd34994ed126b3f8f9eafee21b266c0a51be6a1811c54b11ab1bcbfe60bc125'
$oldCmd = '28525eecc08f4f84353daaaf470323fc23a811b88685ff1550c91177a2b51c0f'
$newExe = '283a8171212468f8026dd15cfef4b9693089a70063c61bf41a99e49f64a25c89'
$newCmd = 'f5c9b9946b8852872ecab0a3707410326e4f51bc59a16e0590bdad51d4f8568a'
Set-Location $folder
function Assert-Hash([string]$Path, [string]$Expected) {
    if ((Get-FileHash $Path -Algorithm SHA256).Hash -ne $Expected) { throw "Unexpected contents of $Path" }
}
if ((Get-Content portable-version.txt -Raw).Trim() -ne $version) { throw 'Wrong baseline version' }
Assert-Hash $exe $newExe
Assert-Hash $cmd $newCmd
if ($interrupted) {
    # A stale 0.2.7 launcher and missing script reproduce an interrupted update.
    # No temporary artifact from an earlier Actions run is required.
    $oldExe = '35886838fd32c29d0ea4cdc8a56e76c5089c558cd34e438989511e9807b18bd1'
    Assert-Hash $PreviousLauncher $oldExe
    Copy-Item -LiteralPath $PreviousLauncher -Destination $exe -Force
    Remove-Item -LiteralPath $cmd
} else {
    # Keep support for a supplied, exact copy of the pre-repair 0.2.8 files.
    $old = @(Get-ChildItem $Original -File -Recurse -Filter $exe)
    if ($old.Count -ne 1) { throw 'Missing original launcher' }
    Assert-Hash $old[0].FullName $oldExe
    $originalCmd = Join-Path $old[0].DirectoryName $cmd
    Assert-Hash $originalCmd $oldCmd
    Copy-Item $old[0].FullName $exe -Force
    Copy-Item $originalCmd $cmd -Force
    Assert-Hash $cmd $oldCmd
}
Assert-Hash $exe $oldExe
$protected = @{}
foreach ($item in 'App/Snap.Hutao.Remastered.exe', 'App/resources.pri', 'App/BundledImages/manifest.json',
                  'App/BundledMetadata/CHS/GenshinMetadata.hutaobin', 'Snap.Hutao.Data/marker.txt',
                  'portable-version.txt') {
    $protected[$item] = (Get-FileHash $item).Hash
}
if ($interrupted) {
    foreach ($item in 'Snap.Hutao.Data/settings.json', 'Snap.Hutao.Data/Userdata.db', 'App/OfflineContentDelivery/marker.txt') {
        $protected[$item] = (Get-FileHash $item).Hash
    }
}
# Reacquire the script, then replay the archived tag without changing the live feed.
curl.exe -fsSL --retry 3 -o $cmd "$published/$cmd"
if ($LASTEXITCODE) { throw 'Cannot download current standalone script' }
Assert-Hash $cmd $newCmd
if (!(Test-Path -LiteralPath 'Replay-Tag.cmd')) { throw 'Run during the archived installation replay' }
$check = cmd.exe /d /c 'Replay-Tag.cmd -CheckOnly -NonInteractive' | Out-String
if ($LASTEXITCODE -or $check.Contains('.zip') -or !$check.Contains($version)) { throw 'Incorrect normal same-version behavior' }
Assert-Hash $exe $oldExe
$check = cmd.exe /d /c 'Replay-Tag.cmd -Force -CheckOnly -NonInteractive' | Out-String
if ($LASTEXITCODE -or !$check.Contains("$published/Snap.Hutao.Remastered-$version-Portable-Update-win-x64.zip")) {
    throw "Unexpected forced package selection $check"
}
Assert-Hash $exe $oldExe
$install = cmd.exe /d /c 'Replay-Tag.cmd -Force -NoLaunch -NonInteractive' | Out-String
if ($LASTEXITCODE) { throw "Same-version installation failed. $(($install -split '[\r\n]+' | Select-Object -Last 10) -join ' ')" }
Assert-Hash $exe $newExe
Assert-Hash $cmd $newCmd
foreach ($item in $protected.Keys) { Assert-Hash $item $protected[$item] }
if (!(Test-Path 'App/.local-components-checked')) { throw 'First-run sync marker missing' }
Write-Output '::notice::0.2.8 same-version repair restored the matching launcher and script, preserving the application, resources, version and profile'
