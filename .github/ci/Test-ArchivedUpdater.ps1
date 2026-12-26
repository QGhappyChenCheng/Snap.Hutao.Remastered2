# Run the original, pinned updater against today's public feed in a disposable installation.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^0\.[12]\.[0-9]+\.[0-9]{6}$')][string]$Version,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{64}$')][string]$ManifestHash
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
trap { Write-Output "::error::$Version line $($_.InvocationInfo.ScriptLineNumber) $($_.Exception.Message -replace '[\r\n]+',' ')"; exit 1 }
if ($env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or !$env:RUNNER_TEMP -or
    $env:GITHUB_REPOSITORY_ID -ne '1508607949' -or $env:GITHUB_SERVER_URL -ne 'https://github.com') {
    throw 'Expected the hosted GPTRefrash workflow'
}
$base = "$env:GITHUB_SERVER_URL/$env:GITHUB_REPOSITORY/releases"
function Read-Release([string]$Path) {
    $data = gh api "repositories/$env:GITHUB_REPOSITORY_ID/releases/$Path" --jq '{tag_name,html_url,draft,prerelease,assets:[.assets[] | {name,size,state,digest}]}'
    if ($LASTEXITCODE) { throw "Cannot read release $Path" }
    $release = $data | ConvertFrom-Json
    if ($release.draft -or $release.prerelease -or $release.html_url -cne "$base/tag/$($release.tag_name)") {
        throw "Unexpected release $Path"
    }
    return $release
}
function Get-Digest($Release, [string]$Name) {
    $asset = @($Release.assets | Where-Object { $_.name -ceq $Name -and $_.state -eq 'uploaded' -and $_.size -gt 0 })
    if ($asset.Count -ne 1 -or $asset[0].digest -cnotmatch '^sha256:[0-9a-f]{64}$') { throw "Invalid asset $Name" }
    return $asset[0].digest.Substring(7)
}
function Confirm-File([string]$Path, [string]$Hash) {
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Hash) { throw "Digest mismatch for $Path" }
}
function Get-ArchivedFile([string]$Name, [string]$Hash) {
    curl.exe --fail --silent --show-error --location --retry 3 --output $Name "$base/download/v$Version/$Name"
    if ($LASTEXITCODE) { throw "Download failed for $Name" }
    Confirm-File $Name $Hash
}

try {
    $archive = Read-Release "tags/v$Version"
    $live = Read-Release 'latest'
} finally {
    # Never pass the API token to a downloaded executable or script.
    Remove-Item Env:GH_TOKEN -ErrorAction SilentlyContinue
}
if ($archive.tag_name -cne "v$Version" -or (Get-Digest $archive 'SHA256SUMS.txt') -cne $ManifestHash) {
    throw 'The archived tag or pinned manifest has changed'
}
if ($live.tag_name -cnotmatch '^v0\.2\.[0-9]+\.[0-9]{6}$') { throw 'Unexpected stable version format' }
$latest = $live.tag_name.Substring(1)
if ([version]$latest -le [version]$Version) { throw "Expected a newer stable release than $Version" }

$work = Join-Path $env:RUNNER_TEMP 'Archived updater'
New-Item -ItemType Directory -Path $work | Out-Null
Push-Location $work
try {
    Get-ArchivedFile 'SHA256SUMS.txt' $ManifestHash
    $lines = Get-Content -LiteralPath SHA256SUMS.txt -Encoding UTF8
    $stem = "Snap.Hutao.Remastered-$Version-Portable"
    foreach ($file in 'Update-Portable.cmd',"$stem-Update-win-x64.zip","$stem-Full-win-x64.zip") {
        $hash = Get-Digest $archive $file
        if ($lines -cnotcontains "$hash  $file") { throw "Release differs from the pinned manifest for $file" }
    }
    # Later UI checks use this exact tag snapshot, even when Latest changes.
    $archive | ConvertTo-Json -Depth 5 | Set-Content "$env:RUNNER_TEMP/archived-release.json" -Encoding UTF8
    $updaterHash = Get-Digest $archive 'Update-Portable.cmd'
    Get-ArchivedFile 'Update-Portable.cmd' $updaterHash
    Copy-Item Update-Portable.cmd Check-Source.cmd
    $zip = "$stem-Update-win-x64.zip"
    Get-ArchivedFile $zip (Get-Digest $archive $zip)
    7z.exe x -y $zip | Out-Null
    if ($LASTEXITCODE -or (Get-Content portable-version.txt -Raw).Trim() -ne $Version) { throw 'Wrong archived installation' }
    Confirm-File 'Update-Portable.cmd' $updaterHash
    Confirm-File 'Check-Source.cmd' $updaterHash

    foreach ($mode in 'Full','Update') {
        if ($mode -eq 'Update') {
            New-Item -ItemType Directory -Force -Path 'App/BundledImages','App/BundledMetadata/CHS','App/OfflineContentDelivery','Snap.Hutao.Data' | Out-Null
            $markers = 'App/BundledImages/manifest.json','App/BundledMetadata/CHS/GenshinMetadata.hutaobin','App/OfflineContentDelivery/marker.txt','Snap.Hutao.Data/marker.txt'
            $nonce = [guid]::NewGuid().ToString()
            foreach ($marker in $markers) { Set-Content -LiteralPath $marker -Value $nonce -Encoding ascii }
        }
        $name = "Snap.Hutao.Remastered-$latest-Portable-$mode-win-x64.zip"
        $null = Get-Digest $live $name
        $expected = "$base/download/v$latest/$name"
        $result = cmd.exe /d /c 'Update-Portable.cmd -CheckOnly -NonInteractive' | Out-String
        if ($LASTEXITCODE -or !$result.Contains($expected) -or (Test-Path 'App/.local-components-checked')) {
            throw "Expected a read-only selection of $expected"
        }
    }
    $install = cmd.exe /d /c 'Update-Portable.cmd -NonInteractive -NoLaunch' | Out-String
    if ($LASTEXITCODE -or (Get-Content portable-version.txt -Raw).Trim() -ne $latest) {
        throw "Live upgrade failed. $(($install -split '[\r\n]+' | Select-Object -Last 5) -join ' ')"
    }
    foreach ($binary in 'App/Snap.Hutao.Remastered.exe','Snap.Hutao.Portable.exe') {
        if ((Get-Item $binary).VersionInfo.ProductVersion -ne $latest) { throw "Wrong $binary version" }
    }
    Confirm-File 'Update-Portable.cmd' (Get-Digest $live 'Update-Portable.cmd')
    foreach ($marker in $markers) {
        if ((Get-Content -LiteralPath $marker -Raw).Trim() -ne $nonce) { throw "Lost $marker" }
    }
    # Check the no-update result using the known historical script, without launching the new package.
    Confirm-File 'Check-Source.cmd' $updaterHash
    $result = cmd.exe /d /c 'Check-Source.cmd -CheckOnly -NonInteractive' | Out-String
    if ($LASTEXITCODE -or $result.Contains('.zip') -or !$result.Contains("v$latest")) { throw 'Already current check failed' }
    Write-Output "::notice::$Version to $latest verified the archived hashes, both live URLs, upgrade, four retained markers and current version"
} finally {
    Pop-Location
}
