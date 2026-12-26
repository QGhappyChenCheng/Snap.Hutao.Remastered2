# Exercise the real Windows batch/PowerShell entry point in a disposable directory.
# Replace only the two network functions with a local release fixture.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$testRoot = Join-Path $env:RUNNER_TEMP 'Portable Update Test'
$env:TEST_FEED = Join-Path $testRoot 'feed'
$work = Join-Path $testRoot 'installation'
$tag = '0.2.5.261226'
$old = '0.2.4.261226'
$asset = "Snap.Hutao.Remastered-$tag-Portable-Update-win-x64.zip"
$zip = Join-Path $env:TEST_FEED $asset
$sums = Join-Path $env:TEST_FEED 'SHA256SUMS.txt'
$source = [IO.File]::ReadAllText((Resolve-Path 'Update-Portable.cmd').Path)
$fixture = @'
function Get-LatestReleaseInfo {
    $version = '0.2.5.261226'
    $assets = @{}
    foreach ($item in [IO.Directory]::GetFiles($env:TEST_FEED)) {
        $name = [IO.Path]::GetFileName($item)
        $assets[$name] = [pscustomobject]@{ Name = $name; Url = $item; Size = 0 }
    }
    return [pscustomobject]@{ Tag = "v$version"; Version = $version; Source = 'fixture'; Assets = $assets }
}
function Invoke-FileDownload {
    param([string]$Url, [string]$Destination, [bool]$AllowResume)
    [IO.File]::Copy($Url, $Destination, $true)
}
'@
$start = $source.IndexOf("try {"+[Environment]::NewLine+'    $rawDir = ')
if ($start -lt 0) { throw 'Updater entry point missing' }
$fixtureScript = $source.Insert($start, $fixture + [Environment]::NewLine)
New-Item -ItemType Directory -Force -Path $env:TEST_FEED, $work | Out-Null
Push-Location $work
try {
    [IO.File]::WriteAllText("$work\Update-Portable.cmd", $fixtureScript, [Text.UTF8Encoding]::new($false))
    New-Item -ItemType Directory -Force -Path 'App/BundledImages', 'App/BundledMetadata/CHS', 'Snap.Hutao.Data', 'stage/App' | Out-Null
    $markers = @('App/BundledImages/manifest.json','App/BundledMetadata/CHS/GenshinMetadata.hutaobin','Snap.Hutao.Data/marker')
    foreach ($marker in $markers) { Set-Content $marker 'untouched' }
    Set-Content portable-version.txt $old
    Set-Content App/Snap.Hutao.Remastered.exe 'old app'
    foreach ($part in @('App/Snap.Hutao.Remastered.exe','App/resources.pri','Snap.Hutao.Portable.exe')) {
        Set-Content "stage/$part" 'updated'
    }
    [IO.Compression.ZipFile]::CreateFromDirectory("$work\stage", $zip)
    foreach ($mode in 'absent','missing','mismatch','valid') {
        if ($mode -eq 'missing') { Set-Content $sums (('0' * 64) + '  another.zip') -Encoding ascii }
        if ($mode -eq 'mismatch') { Set-Content $sums (('0' * 64) + '  ' + $asset) -Encoding ascii }
        if ($mode -eq 'valid') { Set-Content $sums ((Get-FileHash $zip).Hash + '  ' + $asset) -Encoding ascii }
        $result = cmd.exe /d /c "Update-Portable.cmd -NonInteractive -NoLaunch" | Out-String
        $code = $LASTEXITCODE
        if ($mode -eq 'valid') {
            if ($code -or (Get-Content portable-version.txt) -ne $tag -or (Get-Content App/Snap.Hutao.Remastered.exe) -ne 'updated') {
                throw "Valid upgrade failed. $result"
            }
        } elseif (!$code -or !$result.Contains('SHA') -or (Get-Content portable-version.txt) -ne $old -or (Get-Content App/Snap.Hutao.Remastered.exe) -ne 'old app') {
            throw "Wrong failure handling for $mode. $result"
        }
        foreach ($marker in $markers) {
            if ((Get-Content $marker) -ne 'untouched') { throw "Modified $marker" }
        }
        Write-Output "::notice::Offline updater test $mode passed (status $code)"
    }
} catch {
    Write-Output "::error::$($_.Exception.Message -replace '[\r\n]+', ' ')"
    throw
} finally {
    Pop-Location
}
