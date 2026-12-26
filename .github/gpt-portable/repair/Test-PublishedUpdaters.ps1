# Run historical downloads in temporary installations, never in a real profile.
param([Parameter(Mandatory)][string]$ArchiveHash, [Parameter(Mandatory)][string]$AppHash,
      [Parameter(Mandatory)][string]$LauncherHash, [Parameter(Mandatory)][string]$ScriptHash)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
trap { Write-Output "::error::$version line $($_.InvocationInfo.ScriptLineNumber) $($_.Exception.Message -replace '[\r\n]+',' ')"; exit 1 }
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or !$env:RUNNER_TEMP) { throw 'Hosted runner required' }
$catalog = Get-Content -LiteralPath "$PSScriptRoot/published.json" -Raw -Encoding UTF8 | ConvertFrom-Json
$root = Join-Path $env:RUNNER_TEMP 'Update from earlier releases'
$base = 'https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/download'
$latest = '0.2.9.261226'
$output = "Snap.Hutao.Remastered-$latest-Portable-Update-win-x64.zip"
New-Item -ItemType Directory -Path $root | Out-Null
function Confirm-Hash([string]$File, [string]$Hash) {
    if ((Get-FileHash $File -Algorithm SHA256).Hash -ne $Hash) { throw "Wrong checksum $File" }
}
function Fetch([string]$Address, [string]$File, [string]$Hash) {
    curl.exe -fsSL --retry 3 -o $File $Address
    if ($LASTEXITCODE) { throw "Cannot download $File" }
    Confirm-Hash $File $Hash
}
# Use one download for all six cases. Each unmodified script must obtain the
# current checksums from GitHub itself before it accepts a cached update.
Fetch "$base/v$latest/$output" "$root/$output" $ArchiveHash
foreach ($entry in $catalog.PSObject.Properties) {
    $version = $entry.Name
    $work = Join-Path $root $version
    New-Item -ItemType Directory -Path $work | Out-Null
    Push-Location $work
    try {
        Fetch "$base/v$version/Update-Portable.cmd" 'Update-Portable.cmd' $entry.Value.assets.'Update-Portable.cmd'
        Set-Content -LiteralPath portable-version.txt -Encoding ascii -Value $version
        $full = cmd.exe /d /c 'Update-Portable.cmd -CheckOnly -NonInteractive' | Out-String
        if ($LASTEXITCODE -or !$full.Contains("$base/v$latest/Snap.Hutao.Remastered-$latest-Portable-Full-win-x64.zip")) { throw 'Full selection failed' }
        New-Item -ItemType Directory -Force -Path 'App/BundledImages','App/BundledMetadata/CHS','App/OfflineContentDelivery','Snap.Hutao.Data','_update_tmp' | Out-Null
        $markers = @('App/BundledImages/manifest.json','App/BundledMetadata/CHS/GenshinMetadata.hutaobin','App/OfflineContentDelivery/marker.txt','Snap.Hutao.Data/marker.txt')
        $nonce = [guid]::NewGuid().ToString()
        foreach ($marker in $markers) { Set-Content -LiteralPath $marker -Value $nonce -Encoding ascii }
        Set-Content -LiteralPath 'App/Snap.Hutao.Remastered.exe' -Encoding ascii -Value 'previous fixture'
        $check = cmd.exe /d /c 'Update-Portable.cmd -CheckOnly -NonInteractive' | Out-String
        if ($LASTEXITCODE -or !$check.Contains("$base/v$latest/$output") -or (Test-Path 'App/.local-components-checked')) { throw 'Update selection failed' }
        Copy-Item "$root/$output" "_update_tmp/$output"
        $install = cmd.exe /d /c 'Update-Portable.cmd -NonInteractive -NoLaunch' | Out-String
        if ($LASTEXITCODE -or (Get-Content portable-version.txt -Raw).Trim() -ne $latest) { throw "Upgrade failed. $(($install -split '[\r\n]+' | Select-Object -Last 5) -join ' ')" }
        Confirm-Hash 'App/Snap.Hutao.Remastered.exe' $AppHash
        Confirm-Hash 'Snap.Hutao.Portable.exe' $LauncherHash
        Confirm-Hash 'Update-Portable.cmd' $ScriptHash
        foreach ($marker in $markers) {
            if ((Get-Content $marker -Raw).Trim() -ne $nonce) { throw "Lost $marker" }
        }
        Write-Output "::notice::$version verified both package URLs and updated to $latest with intact profile and resource markers"
    } finally {
        Pop-Location
    }
}
