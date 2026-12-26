# A same-version repair must refresh both bootstrapper files and leave the installed profile alone.
param([Parameter(Mandatory)][string]$Original)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
trap { Write-Output "::error::Line $($_.InvocationInfo.ScriptLineNumber) $($_.Exception.Message -replace '[\r\n]+', ' ')"; exit 1 }
$folder = Join-Path $env:RUNNER_TEMP 'Hutao Full'
$old = @(Get-ChildItem $Original -File -Recurse -Filter 'Snap.Hutao.Portable.exe')
if ($old.Count -ne 1) { throw 'Missing original launcher' }
$exe = 'Snap.Hutao.Portable.exe'
$cmd = 'Update-Portable.cmd'
$version = '0.2.8.261226'
$published = 'https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/download/v' + $version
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
Assert-Hash $old[0].FullName $oldExe
$originalCmd = Join-Path $old[0].DirectoryName $cmd
Assert-Hash $originalCmd $oldCmd
Copy-Item $old[0].FullName $exe -Force
Copy-Item $originalCmd $cmd -Force
Assert-Hash $exe $oldExe
Assert-Hash $cmd $oldCmd
$protected = @{}
foreach ($item in 'App/Snap.Hutao.Remastered.exe', 'App/resources.pri', 'App/BundledImages/manifest.json',
                  'App/BundledMetadata/CHS/GenshinMetadata.hutaobin', 'Snap.Hutao.Data/marker.txt',
                  'portable-version.txt') {
    $protected[$item] = (Get-FileHash $item).Hash
}
# Start with the original pair, then perform exactly the one-time script replacement.
curl.exe -fsSL --retry 3 -o $cmd "$published/$cmd"
if ($LASTEXITCODE) { throw 'Cannot download current standalone script' }
Assert-Hash $cmd $newCmd
$check = cmd.exe /d /c 'Update-Portable.cmd -CheckOnly -NonInteractive' | Out-String
if ($LASTEXITCODE -or $check.Contains('.zip') -or !$check.Contains($version)) { throw 'Incorrect normal same-version behavior' }
Assert-Hash $exe $oldExe
$check = cmd.exe /d /c 'Update-Portable.cmd -Force -CheckOnly -NonInteractive' | Out-String
if ($LASTEXITCODE -or !$check.Contains("$published/Snap.Hutao.Remastered-$version-Portable-Update-win-x64.zip")) {
    throw "Unexpected forced package selection $check"
}
Assert-Hash $exe $oldExe
$install = cmd.exe /d /c 'Update-Portable.cmd -Force -NoLaunch -NonInteractive' | Out-String
if ($LASTEXITCODE) { throw "Same-version installation failed. $(($install -split '[\r\n]+' | Select-Object -Last 10) -join ' ')" }
Assert-Hash $exe $newExe
Assert-Hash $cmd $newCmd
foreach ($item in $protected.Keys) { Assert-Hash $item $protected[$item] }
if (!(Test-Path 'App/.local-components-checked')) { throw 'First-run sync marker missing' }
Write-Output '::notice::0.2.8 same-version repair replaced the original launcher and script, preserving the app, resources, version and profile marker'
