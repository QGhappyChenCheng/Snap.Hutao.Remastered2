param([ValidateSet('Full','Update')][string]$Mode)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
trap { Write-Output "::error::$($_.Exception.Message -replace '[\r\n]+', ' ')"; exit 1 }
$repo = 'QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash'
$tag = 'v0.2.5.261226'
$previous = '0.2.4.261226'
$prefix = "https://github.com/$repo/releases/download/$tag"
$previousPrefix = "https://github.com/$repo/releases/download/v$previous"
$work = Join-Path $env:RUNNER_TEMP "Hutao $Mode"
$full = Join-Path $env:RUNNER_TEMP 'Hutao Full'
$scriptHash = '30ca0dbf6ecbdf24aa2d7b247a1a47ebe4484b2ccbb5c97cbb7a50f847abe619'
$offlineImages = 'App/BundledImages/manifest.json'
$offlineMetadata = 'App/BundledMetadata/CHS/GenshinMetadata.hutaobin'

function Assert-FileHash([string]$Path, [string]$Digest) {
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Digest) {
        throw "File mismatch for $Path"
    }
}
function Get-ReleaseFile([string]$Url, [string]$Path, [string]$Digest) {
    curl.exe --fail --silent --show-error --location --retry 3 -o $Path $Url
    if ($LASTEXITCODE) { throw "Could not download $Path" }
    Assert-FileHash $Path $Digest
}
function Confirm-Assets {
    Assert-FileHash $offlineImages '8d3c341f3914839777e235fdb447304e460d9f9f485dda1cf84ad1a6c09580e2'
    Assert-FileHash $offlineMetadata 'f331c69b2b6bf7c7a9b8915a57efaa46ab6f58b512c559dbca679ecddc495fb4'
    if (@(Get-ChildItem App/BundledMetadata -File -Recurse -Filter '*.hutaobin').Count -ne 15) { throw 'Missing offline metadata' }
    if (@(Get-ChildItem App/BundledImages -File -Recurse).Count -lt 13265) { throw 'Missing offline images' }
}

New-Item -ItemType Directory -Path $work | Out-Null
Set-Location $work
if ($Mode -eq 'Full') {
    Get-ReleaseFile "$prefix/Update-Portable.cmd" 'Update-Portable.cmd' $scriptHash
} else {
    # Use actual 0.2.4 binaries with the same offline resources, verified above.
    Get-ReleaseFile "$previousPrefix/Snap.Hutao.Remastered-$previous-Portable-Update-win-x64.zip" 'previous.zip' '6d8d99d17293446efec3029c18c90b84e7152656d29b82f0c85081c103a78a6c'
    7z.exe x -y previous.zip | Out-Null
    if ($LASTEXITCODE) { throw 'Cannot extract previous version' }
    Assert-FileHash 'Update-Portable.cmd' '14e9ae36bd5c6b2071b6f0ed90e19d452451fbddf6971f5e438b9e4d6936180c'
    Assert-FileHash 'App/Snap.Hutao.Remastered.exe' 'c9d9f366d07375cd71974158b47578e7c0b89cd77fda3bb82637782ead051789'
    if ((Get-Content portable-version.txt -Raw).Trim() -ne $previous) { throw 'Wrong initial version' }
    foreach ($dir in 'BundledImages','BundledMetadata') {
        Move-Item -LiteralPath "$full\App\$dir" -Destination "App\$dir"
    }
    Confirm-Assets
    New-Item -ItemType Directory Snap.Hutao.Data,App/OfflineContentDelivery | Out-Null
    $markers = @('Snap.Hutao.Data/marker.txt','App/OfflineContentDelivery/marker.txt','App/BundledImages/marker.txt','App/BundledMetadata/marker.txt')
    $token = [guid]::NewGuid().ToString()
    foreach ($path in $markers) { Set-Content -Encoding ascii -LiteralPath $path -Value $token }
}
$selection = cmd.exe /d /c 'Update-Portable.cmd -CheckOnly -NonInteractive' | Out-String
$expected = "$prefix/Snap.Hutao.Remastered-0.2.5.261226-Portable-$Mode-win-x64.zip"
if ($LASTEXITCODE -or !$selection.Contains($expected)) { throw "Expected $Mode from $tag. $selection" }
Write-Output "::notice::Selected $expected"
$install = cmd.exe /d /c 'Update-Portable.cmd -NonInteractive -NoLaunch' | Out-String
if ($LASTEXITCODE -or !(Test-Path 'App/Snap.Hutao.Remastered.exe')) {
    throw "Installation failed. $(($install -split '[\r\n]+' | Select-Object -Last 10) -join ' ')"
}
if ((Get-Content portable-version.txt -Raw).Trim() -ne '0.2.5.261226') { throw 'Installed version mismatch' }
Assert-FileHash 'App/Snap.Hutao.Remastered.exe' 'bf9923f667412c77b251b1d9c4af1e0459bbd367795e15acd800081dd1d73cfd'
Assert-FileHash 'Snap.Hutao.Portable.exe' '1769ad83ad6503e2ed01f28406b6aff630e147e9b6c574c65277d006d632bc0b'
Assert-FileHash 'Update-Portable.cmd' $scriptHash
foreach ($binary in 'App/Snap.Hutao.Remastered.exe','Snap.Hutao.Portable.exe') {
    if ((Get-Item -LiteralPath $binary).VersionInfo.ProductVersion -ne '0.2.5.261226') { throw "Wrong product version for $binary" }
}
Confirm-Assets
Assert-FileHash 'App/FpsUnlocker/Snap.Hutao.FpsUnlocker.exe' 'c868299dce4989d453ff574cd45863b2f47eff335c22c7a9a5c607abaefd7e4b'
Assert-FileHash 'App/FpsUnlocker/UnlockerStub.dll' 'cc0f0dd8c9c6e331af69c8bfe59f7d060dc11d8aa75eb77974a6e408a180b17e'
Assert-FileHash 'App/FpsUnlocker/LICENSE-genshin-fps-unlock.txt' '73c11c87979300e8d4197e2604b090f97d2eaa55a1030d2b825b80101fc94dca'
if ($Mode -eq 'Update') {
    foreach ($path in $markers) {
        if ((Get-Content -LiteralPath $path -Raw).Trim() -ne $token) { throw "Lost data in $path" }
    }
    Write-Output '::notice::Confirmed user data, local directory, image and metadata markers after 0.2.4 upgrade'
}
$result = cmd.exe /d /c 'Update-Portable.cmd -CheckOnly -NonInteractive' | Out-String
if ($LASTEXITCODE -or $result.Contains('.zip') -or !$result.Contains($tag)) { throw 'Current version check failed' }
Write-Output "::notice::$Mode verified the application, launcher, script, standalone component, offline resources and current version"
