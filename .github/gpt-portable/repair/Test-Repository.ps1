param([Parameter(Mandatory)][string]$Path, [switch]$Live, [switch]$PreviousName)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$raw = [IO.File]::ReadAllText((Resolve-Path $Path).Path).Replace("`r`n", "`n")
$start = $raw.IndexOf('#__HUTAO_PS_PAYLOAD__')
$end = $raw.IndexOf("try {`n" + '    $rawDir = ')
if ($start -lt 0 -or $end -le $start) { throw 'Unexpected command wrapper' }
# Compile the complete payload before loading only the function definitions.
$null = [ScriptBlock]::Create($raw.Substring($start))
. ([ScriptBlock]::Create($raw.Substring($start, $end - $start)))
if ($ApiLatestUrl -cne 'https://api.github.com/repositories/1508607949/releases/latest') { throw 'Wrong API endpoint' }
if ($WebLatestUrl -cne 'https://github.com/QGhappycc/Snap.Hutao.Remastered-GPTRefrash/releases/latest') { throw 'Wrong fallback endpoint' }

function Assert-Release($Info, $Method, $Name, $Tag) {
    if ($Info.Source -ne $Method -or $Info.Tag -cne $Tag -or $Info.Assets.Count -ne 3 -or
        $Info.HtmlUrl -cne "https://github.com/$Name/releases/tag/$Tag") { throw "Bad $Method response $($Info.HtmlUrl)" }
    foreach ($file in $Info.Assets.Keys) {
        if ($Info.Assets[$file].Url -cne "https://github.com/$Name/releases/download/$Tag/$file") { throw "Wrong URL for $file" }
    }
}
function Assert-Stops([scriptblock]$Operation) {
    try { $null = & $Operation } catch { return }
    throw 'Invalid feed accepted'
}
function Test-Api {
    $suffix = 'v0.2.9.261227'
    $newName = 'Moved-Owner/Renamed.Repo'
    $answer = @{
        tag_name = $suffix; html_url = "https://github.com/$newName/releases/tag/$suffix"
        assets = @(
            foreach ($item in 'Full','Update') {
                @{name="Snap.Hutao.Remastered-0.2.9.261227-Portable-$item-win-x64.zip";size=7;state='uploaded';browser_download_url='https://invalid.example/package'}
            }
            @{name='SHA256SUMS.txt';size=3;state='uploaded'}
            @{name='untrusted-Portable-Full-win-x64.zip';size=9;state='uploaded'}
        )
    }
    function Invoke-RestMethod { return $answer }
    Assert-Release (Get-LatestReleaseInfo) 'api' $newName $suffix
    $answer.draft = $true
    Assert-Stops { Get-LatestReleaseInfo }
    $answer.draft = $false
    $answer.prerelease = $true
    Assert-Stops { Get-LatestReleaseInfo }
    $answer.prerelease = $false
    $answer.tag_name = 'v0.2.8.261226'
    Assert-Stops { Get-LatestReleaseInfo }
    $answer.tag_name = $suffix
    $answer.html_url = "https://invalid.example/$newName/releases/tag/$suffix"
    Assert-Stops { Get-LatestReleaseInfo }
}
function Test-Redirect {
    function Invoke-RestMethod { throw 'Simulated API throttling' }
    function Test-RemoteAssetUrl { return @{Exists=$true; Size=10} }
    $first = 'https://github.com/Moved/Renamed/releases/latest'
    $locations = @{ $WebLatestUrl = $first; $first = 'tag/v0.2.9.261227' }
    function Get-ReleaseLocation([Uri]$Uri) {
        if (!$locations.ContainsKey($Uri.AbsoluteUri)) { throw "Unexpected request $Uri" }
        return [Uri]::new($Uri, $locations[$Uri.AbsoluteUri])
    }
    $identity = '1508607949'
    function Invoke-WebRequest {
        return @{Content='<html><head><meta name="octolytics-dimension-repository_id" content="' + $identity + '" /></head></html>'}
    }
    Assert-Release (Get-LatestReleaseInfo) 'redirect' 'Moved/Renamed' 'v0.2.9.261227'
    $identity = '12345'
    Assert-Stops { Resolve-ReleaseRedirect }
    $identity = '1508607949'
    foreach ($bad in $WebLatestUrl, $first, 'tag/latest', 'tag/v1.2', 'tag/v0.2.9.261227-rc',
             'http://github.com/Moved/Renamed/releases/tag/v0.2.9.261227', 'https://github.com.example/Moved/Renamed/releases/tag/v0.2.9.261227',
             'https://other@github.com/Moved/Renamed/releases/tag/v0.2.9.261227', 'https://github.com:9443/Moved/Renamed/releases/tag/v0.2.9.261227') {
        $locations[$first] = $bad
        Assert-Stops { Resolve-ReleaseRedirect }
    }
    $key = $first
    foreach ($i in 1..5) {
        $locations[$key] = "https://github.com/Moved/New$i/releases/latest"
        $key = $locations[$key]
    }
    $locations[$key] = 'tag/v1.2.3.4'
    Assert-Stops { Resolve-ReleaseRedirect }
}
Test-Api
Test-Redirect
Write-Output '::notice::Verified repository ID, renamed paths, relative redirects, loop limits, bad hosts and malformed releases'
if ($Live) {
    $latest = Get-LatestReleaseInfo
    Assert-Release $latest $latest.Source $RepoFull 'v0.2.8.261226'
    Write-Output "Live release check via $($latest.Source)"
    function Test-RealFallback {
        function Invoke-RestMethod { throw 'Simulated rate limit' }
        if ($PreviousName) { $WebLatestUrl = $WebLatestUrl.Replace('QGhappycc/', 'QGhappyChenCheng/') }
        Assert-Release (Get-LatestReleaseInfo) 'redirect' $RepoFull 'v0.2.8.261226'
    }
    Test-RealFallback
    Write-Output '::notice::Live fallback resolved all three assets in the current repository'
}
