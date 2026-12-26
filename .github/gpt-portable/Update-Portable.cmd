@echo off
setlocal
chcp 65001 >nul
set "HUTAO_UPDATER_SCRIPT=%~f0"
set "HUTAO_UPDATER_DIR=%~dp0"
set "HUTAO_UPDATER_ARGS=%*"
("%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -Command "[Console]::InputEncoding=[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false); $raw=[IO.File]::ReadAllText($env:HUTAO_UPDATER_SCRIPT,(New-Object System.Text.UTF8Encoding($false))); $m='#__HUTAO_'+'PS_PAYLOAD__'; $i=$raw.IndexOf($m); if($i -lt 0){throw 'Updater payload missing'}; & ([scriptblock]::Create($raw.Substring($i+$m.Length)))" & if errorlevel 1 (exit /b 1) else (exit /b 0))
#__HUTAO_PS_PAYLOAD__
$ErrorActionPreference = 'Stop'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {
}

$RepositoryId = '1508607949'
$RepoOwner = 'QGhappycc'
$RepoName = 'Snap.Hutao.Remastered-GPTRefrash'
$RepoFull = "$RepoOwner/$RepoName"
$ApiLatestUrl = "https://api.github.com/repositories/$RepositoryId/releases/latest"
$WebLatestUrl = "https://github.com/$RepoFull/releases/latest"
$UserAgent = 'Snap-Hutao-Portable-Updater/1.0'

# Parse arguments passed through the batch wrapper
$checkOnly = $false
$syncLocalOnly = $false
$force = $false
$forceFull = $false
$noLaunch = $false
$nonInteractive = $false

$rawArgs = ''
if ($null -ne $env:HUTAO_UPDATER_ARGS) {
    $rawArgs = $env:HUTAO_UPDATER_ARGS.Trim()
}
if ($rawArgs.Length -gt 0) {
    $tokens = @($rawArgs -split '\s+')
    foreach ($tok in $tokens) {
        $t = $tok.Trim('"').Trim("'").ToLowerInvariant()
        switch ($t) {
            '-synclocalonly'  { $syncLocalOnly = $true }
            '--sync-local-only' { $syncLocalOnly = $true }
            '-checkonly'      { $checkOnly = $true }
            '--check-only'    { $checkOnly = $true }
            '/checkonly'      { $checkOnly = $true }
            '-force'          { $force = $true }
            '--force'         { $force = $true }
            '/force'          { $force = $true }
            '-full'           { $forceFull = $true }
            '--full'          { $forceFull = $true }
            '/full'           { $forceFull = $true }
            '-nolaunch'       { $noLaunch = $true }
            '--no-launch'     { $noLaunch = $true }
            '/nolaunch'       { $noLaunch = $true }
            '-noninteractive' { $nonInteractive = $true }
            '--non-interactive' { $nonInteractive = $true }
            '-y'              { $nonInteractive = $true }
            '/y'              { $nonInteractive = $true }
        }
    }
}

function Pause-IfInteractive {
    param([string]$Message = '按回车键退出...')
    if (-not $nonInteractive -and -not $checkOnly) {
        try {
            Write-Host ''
            $null = Read-Host $Message
        } catch {
        }
    }
}

function Extract-VersionString {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) {
        return $null
    }
    $m = [regex]::Match($Text, '(\d+\.\d+\.\d+\.\d+)')
    if ($m.Success) {
        return $m.Groups[1].Value
    }
    return $null
}

function Get-LocalVersionString {
    param([string]$Dir)

    $verFile = Join-Path $Dir 'portable-version.txt'
    if (Test-Path -LiteralPath $verFile) {
        try {
            $v = Extract-VersionString ([IO.File]::ReadAllText($verFile, $utf8NoBom))
            if ($v) { return $v }
        } catch {
        }
    }

    $launcherExe = Join-Path $Dir 'Snap.Hutao.Portable.exe'
    if (Test-Path -LiteralPath $launcherExe) {
        try {
            $vi = (Get-Item -LiteralPath $launcherExe).VersionInfo
            $v = Extract-VersionString $vi.ProductVersion
            if ($v) { return $v }
            $v = Extract-VersionString $vi.FileVersion
            if ($v) { return $v }
        } catch {
        }
    }

    $readmeFile = Join-Path $Dir 'README-PORTABLE.txt'
    if (Test-Path -LiteralPath $readmeFile) {
        try {
            $headLines = @(Get-Content -LiteralPath $readmeFile -TotalCount 5 -Encoding UTF8 -ErrorAction Stop)
            $v = Extract-VersionString ($headLines -join "`n")
            if ($v) { return $v }
        } catch {
        }
    }

    $leaf = Split-Path -Leaf $Dir
    $v = Extract-VersionString $leaf
    if ($v) { return $v }

    return '0.0.0.0'
}

function Test-RemoteAssetUrl {
    param([string]$Url)
    try {
        $req = [Net.HttpWebRequest]::Create($Url)
        $req.Method = 'HEAD'
        $req.AllowAutoRedirect = $true
        $req.Timeout = 15000
        $req.UserAgent = $UserAgent
        $resp = $req.GetResponse()
        try {
            $code = [int]$resp.StatusCode
            $len = [long]$resp.ContentLength
            if ($code -ge 200 -and $code -lt 300) {
                return [pscustomobject]@{ Exists = $true; Size = $len }
            }
        } finally {
            $resp.Close()
        }
    } catch {
        $errResp = $_.Exception.Response
        if ($null -ne $errResp) {
            try { $errResp.Close() } catch {}
        }
    }
    return [pscustomobject]@{ Exists = $false; Size = [long]0 }
}

function Get-ReleaseTarget {
    param([Uri]$Uri)

    # Never use a package URL supplied in release text or a redirect to another host.
    if (!$Uri -or !$Uri.IsAbsoluteUri -or $Uri.Scheme -ne 'https' -or
        $Uri.Host -ne 'github.com' -or !$Uri.IsDefaultPort -or $Uri.UserInfo -or
        $Uri.Query -or $Uri.Fragment) {
        throw '更新地址不是有效的 GitHub HTTPS 地址。'
    }
    $path = [regex]::Match($Uri.AbsolutePath, '^/([a-zA-Z0-9-]+/[a-zA-Z0-9_.-]+)/releases/(?:latest|tag/([vV]?([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)))/?$')
    if (!$path.Success) { throw 'GitHub 未返回有效的发布页或四段版本号。' }
    $version = $path.Groups[3].Value
    if ($version) { $null = [Version]$version }
    return [pscustomobject]@{
        Repo = $path.Groups[1].Value
        Tag = $path.Groups[2].Value
        Version = $version
    }
}

function Get-ReleaseLocation {
    param([Uri]$Uri)
    $request = [Net.HttpWebRequest]::Create($Uri)
    $request.Method = 'HEAD'
    $request.AllowAutoRedirect = $false
    $request.UserAgent = $UserAgent
    $request.Timeout = 10000
    $response = $request.GetResponse()
    try {
        $location = $response.Headers['Location']
        if ([int]$response.StatusCode -notin 301,302,303,307,308 -or [string]::IsNullOrWhiteSpace($location)) {
            throw 'GitHub Releases 未返回最新版本跳转地址。'
        }
        return [Uri]::new($Uri, $location)
    } finally {
        $response.Close()
    }
}

function Resolve-ReleaseRedirect {
    # A rename can redirect /releases/latest to another /releases/latest first.
    $next = [Uri]$WebLatestUrl
    $visited = @{}
    for ($hop = 0; $hop -lt 5; $hop++) {
        $null = Get-ReleaseTarget $next
        if ($visited.ContainsKey($next.AbsoluteUri)) { throw 'GitHub 发布页循环跳转。' }
        $visited[$next.AbsoluteUri] = $true
        $next = Get-ReleaseLocation $next
        $target = Get-ReleaseTarget $next
        if ($target.Tag) {
            # An old account name can be reused. Verify the repository ID from the
            # GitHub-generated head before trusting a name-based fallback.
            $page = Invoke-WebRequest -UseBasicParsing -Uri $next -MaximumRedirection 0 -TimeoutSec 15 -Headers @{ 'User-Agent' = $UserAgent }
            $head = ($page.Content -split '</head>', 2)[0]
            $id = [regex]::Match($head, '<meta\s+name="octolytics-dimension-repository_id"\s+content="([0-9]+)"')
            if ($id.Groups[1].Value -cne $RepositoryId) { throw '无法确认 GitHub 仓库编号，已停止更新。' }
            return $target
        }
    }
    throw 'GitHub 发布页跳转次数过多。'
}

function Get-LatestReleaseInfo {
    # The numeric endpoint survives both owner and repository renames.
    $headers = @{ 'User-Agent' = $UserAgent; 'Accept' = 'application/vnd.github+json' }
    $rel = $null
    try {
        $rel = Invoke-RestMethod -Uri $ApiLatestUrl -Headers $headers -TimeoutSec 20 -MaximumRedirection 0
    } catch {
        Write-Host '[提示] GitHub API 暂不可用，尝试从发布页检查更新。' -ForegroundColor Yellow
    }
    if ($null -ne $rel) {
        $target = Get-ReleaseTarget $rel.html_url
        if (!$target.Tag -or $target.Tag -cne $rel.tag_name -or $rel.draft -or $rel.prerelease) {
            throw 'GitHub 返回的正式版信息不一致。'
        }
        $source = 'api'
    } else {
        $target = Resolve-ReleaseRedirect
        $source = 'redirect'
    }

    $verStr = $target.Version
    $baseUrl = "https://github.com/$($target.Repo)/releases"
    $candidates = @(
        "Snap.Hutao.Remastered-$verStr-Portable-Update-win-x64.zip",
        "Snap.Hutao.Remastered-$verStr-Portable-Full-win-x64.zip",
        'SHA256SUMS.txt'
    )
    $assetMap = @{}
    foreach ($name in $candidates) {
        $url = "$baseUrl/download/$($target.Tag)/$name"
        if ($source -eq 'api') {
            $asset = @($rel.assets | Where-Object { $_.name -ceq $name -and $_.state -eq 'uploaded' })
            if ($asset.Count -ne 1) { continue }
            $size = [long]$asset[0].size
        } else {
            $probe = Test-RemoteAssetUrl $url
            if (!$probe.Exists) { continue }
            $size = $probe.Size
        }
        $assetMap[$name] = [pscustomobject]@{ Name = $name; Url = $url; Size = $size }
    }
    return [pscustomobject]@{
        Source  = $source
        Tag     = $target.Tag
        Version = $verStr
        Assets  = $assetMap
        HtmlUrl = "$baseUrl/tag/$($target.Tag)"
    }
}

function Get-AssetByPattern {
    param(
        [hashtable]$Assets,
        [string]$Pattern
    )
    foreach ($key in $Assets.Keys) {
        if ($key -like $Pattern) {
            return $Assets[$key]
        }
    }
    return $null
}

function Invoke-FileDownload {
    param(
        [string]$Url,
        [string]$Destination,
        [bool]$AllowResume = $true
    )
    $curlCmd = Get-Command 'curl.exe' -ErrorAction SilentlyContinue
    if ($null -ne $curlCmd) {
        $curlArgs = @('-fL', '--progress-bar', '--retry', '3', '--retry-delay', '3')
        if ($AllowResume) {
            $curlArgs += @('-C', '-')
        }
        $curlArgs += @('-A', $UserAgent, '-o', $Destination, $Url)
        & $curlCmd.Source @curlArgs
        $code = $LASTEXITCODE
        if ($code -eq 33 -and $AllowResume) {
            Write-Host '[提示] 断点续传不支持，改为重新完整下载...' -ForegroundColor Yellow
            if (Test-Path -LiteralPath $Destination) {
                Remove-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue
            }
            $retryArgs = @('-fL', '--progress-bar', '--retry', '3', '--retry-delay', '3', '-A', $UserAgent, '-o', $Destination, $Url)
            & $curlCmd.Source @retryArgs
            $code = $LASTEXITCODE
        }
        if ($code -ne 0) {
            throw "curl.exe 下载失败（退出码 $code）：$Url"
        }
        return
    }

    Write-Host '[提示] 未找到 curl.exe，使用 PowerShell 内置下载...' -ForegroundColor Yellow
    Invoke-WebRequest -Uri $Url -OutFile $Destination -UseBasicParsing -Headers @{ 'User-Agent' = $UserAgent }
}

function Get-PortableSha256 {
    param([string]$FilePath)
    # Works even when the caller uses PowerShell 7's module search path.
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        $stream = [IO.File]::OpenRead($FilePath)
        try {
            return [BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-', '').ToLowerInvariant()
        } finally {
            $stream.Dispose()
        }
    } finally {
        $algorithm.Dispose()
    }
}

function Get-ExpectedSha256 {
    param(
        [string]$SumsPath,
        [string]$FileName
    )
    if (-not (Test-Path -LiteralPath $SumsPath)) {
        return $null
    }
    $lines = Get-Content -LiteralPath $SumsPath -ErrorAction SilentlyContinue
    foreach ($line in $lines) {
        $trimmed = $line.Trim()
        if ($trimmed -match '^([0-9a-fA-F]{64})\s+\*?(.+)$') {
            $hash = $Matches[1].ToLowerInvariant()
            $name = $Matches[2].Trim()
            if ($name -ieq $FileName) {
                return $hash
            }
        }
    }
    return $null
}

function Stop-PortableProcesses {
    param([string]$RootDir)
    $prefix = $RootDir.TrimEnd('\', '/') + '\'
    $dataDir = Join-Path $RootDir 'Snap.Hutao.Data'

    # 1. Gracefully close main UI processes running from this directory
    $mainProcs = @()
    try {
        $mainProcs = @(Get-CimInstance Win32_Process -Filter "Name = 'Snap.Hutao.Remastered.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) })
    } catch {
    }
    foreach ($mp in $mainProcs) {
        try {
            $p = Get-Process -Id $mp.ProcessId -ErrorAction SilentlyContinue
            if ($null -ne $p -and -not $p.HasExited) {
                Write-Host "正在关闭运行中的主程序（PID $($p.Id)）..."
                $null = $p.CloseMainWindow()
                $null = $p.WaitForExit(10000)
            }
        } catch {
        }
    }

    # 2. Force-stop remaining processes strictly inside this portable folder
    foreach ($exeName in @('Snap.Hutao.Remastered.exe', 'Snap.Hutao.FpsUnlocker.exe', 'Snap.Hutao.Portable.exe')) {
        try {
            $procs = @(Get-CimInstance Win32_Process -Filter "Name = '$exeName'" -ErrorAction SilentlyContinue |
                Where-Object { $_.ExecutablePath -and $_.ExecutablePath.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) })
            foreach ($proc in $procs) {
                Write-Host "正在结束残留进程 $exeName（PID $($proc.ProcessId)）..."
                Stop-Process -Id $proc.ProcessId -Force -ErrorAction SilentlyContinue
            }
        } catch {
        }
    }

    # 3. Stop WebView2 child processes using this folder's Snap.Hutao.Data
    try {
        $wvProcs = @(Get-CimInstance Win32_Process -Filter "Name = 'msedgewebview2.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -and $_.CommandLine.IndexOf($dataDir, [StringComparison]::OrdinalIgnoreCase) -ge 0 })
        foreach ($wp in $wvProcs) {
            Stop-Process -Id $wp.ProcessId -Force -ErrorAction SilentlyContinue
        }
    } catch {
    }

    Start-Sleep -Milliseconds 800
}

function Expand-ArchiveFast {
    param(
        [string]$ZipPath,
        [string]$DestinationDir
    )
    if (Test-Path -LiteralPath $DestinationDir) {
        Remove-Item -LiteralPath $DestinationDir -Recurse -Force
    }
    New-Item -ItemType Directory -Force -Path $DestinationDir | Out-Null

    $sevenZip = $null
    $cmd7z = Get-Command '7z.exe' -ErrorAction SilentlyContinue
    if ($null -ne $cmd7z) {
        $sevenZip = $cmd7z.Source
    } elseif (Test-Path -LiteralPath 'C:\Program Files\7-Zip\7z.exe') {
        $sevenZip = 'C:\Program Files\7-Zip\7z.exe'
    }

    if ($sevenZip) {
        Write-Host '使用 7-Zip 解压更新包...'
        & $sevenZip x -y "-o$DestinationDir" $ZipPath | Out-Host
        if ($LASTEXITCODE -ne 0) {
            throw "7-Zip 解压失败（退出码 $LASTEXITCODE）"
        }
        return
    }

    $tarCmd = Get-Command 'tar.exe' -ErrorAction SilentlyContinue
    if ($null -ne $tarCmd) {
        Write-Host '使用 Windows 内置 tar.exe 解压更新包...'
        & $tarCmd.Source -xf $ZipPath -C $DestinationDir
        if ($LASTEXITCODE -eq 0) {
            return
        }
        Write-Host "[提示] tar.exe 解压返回 $LASTEXITCODE，回退使用 Expand-Archive..." -ForegroundColor Yellow
        Remove-Item -LiteralPath $DestinationDir -Recurse -Force -ErrorAction SilentlyContinue
        New-Item -ItemType Directory -Force -Path $DestinationDir | Out-Null
    }

    Write-Host '使用 PowerShell Expand-Archive 解压更新包（大文件可能需要几分钟）...'
    Expand-Archive -LiteralPath $ZipPath -DestinationPath $DestinationDir -Force
}

# Limit migration to the existing Hutao folder layout. Never execute copied files.
function Test-LocalComponentDirectory {
    param([string]$Path)
    try {
        if (!(Test-Path -LiteralPath $Path -PathType Container)) { return $false }
        $current = [IO.DirectoryInfo]::new($Path)
        while ($null -ne $current) {
            if ($current.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
            $current = $current.Parent
        }
        return $true
    } catch { return $false }
}

function Test-X64PeFile {
    param(
        [string]$FilePath,
        [bool]$ExpectDll
    )
    try {
        if (-not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
            return $false
        }
        $item = Get-Item -LiteralPath $FilePath -ErrorAction Stop
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            return $false
        }
        if ($item.Length -lt 64) {
            return $false
        }
        $fs = [IO.File]::Open($FilePath, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        try {
            $dos = New-Object byte[] 64
            if ($fs.Read($dos, 0, 64) -ne 64) { return $false }
            if ($dos[0] -ne 0x4D -or $dos[1] -ne 0x5A) { return $false }
            $peOffset = [BitConverter]::ToInt32($dos, 60)
            if ($peOffset -lt 64 -or $peOffset -gt ($item.Length - 24)) { return $false }
            $null = $fs.Seek($peOffset, [IO.SeekOrigin]::Begin)
            $pe = New-Object byte[] 24
            if ($fs.Read($pe, 0, 24) -ne 24) { return $false }
            if ($pe[0] -ne 0x50 -or $pe[1] -ne 0x45 -or $pe[2] -ne 0 -or $pe[3] -ne 0) { return $false }
            $machine = [BitConverter]::ToUInt16($pe, 4)
            $chars = [BitConverter]::ToUInt16($pe, 22)
            $isDll = (($chars -band 0x2000) -ne 0)
            return ($machine -eq 0x8664) -and ($isDll -eq $ExpectDll)
        } finally {
            $fs.Close()
        }
    } catch {
        return $false
    }
}

function Test-AllowedContentDeliveryFileName {
    param([string]$FileName)
    if ($FileName -ieq 'Snap.Hutao.Remastered.FullTrust.exe') {
        return $true
    }
    if ($FileName -match '^Snap\.Hutao\.Remastered\.UnlockerIsland_(\d+\.\d+(?:\.\d+){0,2})\.dll$') {
        return $true
    }
    return $false
}

function Merge-LocalContentDelivery {
    param([string]$RootDir)

    $destDir = Join-Path (Join-Path $RootDir 'App') 'OfflineContentDelivery'
    $destFull = [IO.Path]::GetFullPath($destDir).TrimEnd('\', '/')
    $destExists = Test-Path -LiteralPath $destFull -PathType Container

    if (Test-Path -LiteralPath $destFull) {
        if (!$destExists -or !(Test-LocalComponentDirectory $destFull)) { throw '本地组件目录不可用。' }
    }
    $candidates = New-Object System.Collections.Generic.List[string]
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)

    function Add-CandidateDir {
        param([string]$PathToAdd)
        if ([string]::IsNullOrWhiteSpace($PathToAdd)) { return }
        try {
            $full = [IO.Path]::GetFullPath($PathToAdd).TrimEnd('\', '/')
            if ($full -ieq $destFull) { return }
            if ($seen.Add($full) -and (Test-LocalComponentDirectory $full)) {
                $candidates.Add($full)
            }
        } catch {
        }
    }

    Add-CandidateDir (Join-Path (Join-Path (Join-Path $RootDir 'Snap.Hutao.Data') 'Repository') 'Snap.ContentDelivery')

    $documents = [Environment]::GetFolderPath([Environment+SpecialFolder]::MyDocuments)
    if ($documents) {
        foreach ($folder in @('Hutao', 'HutaoAlpha', 'HutaoCanary')) {
            Add-CandidateDir (Join-Path (Join-Path (Join-Path $documents $folder) 'Repository') 'Snap.ContentDelivery')
        }
    }

    $userProfile = [Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile)
    if (-not [string]::IsNullOrWhiteSpace($userProfile)) {
        $docs = Join-Path $userProfile 'Documents'
        foreach ($folder in @('Hutao', 'HutaoAlpha', 'HutaoCanary')) {
            Add-CandidateDir (Join-Path (Join-Path (Join-Path $docs $folder) 'Repository') 'Snap.ContentDelivery')
        }
    }

    $localAppData = [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)
    if (-not [string]::IsNullOrWhiteSpace($localAppData)) {
        Add-CandidateDir (Join-Path (Join-Path (Join-Path $localAppData 'SnapHutaoRemastered') 'Repository') 'Snap.ContentDelivery')
        Add-CandidateDir (Join-Path (Join-Path (Join-Path $localAppData 'Hutao') 'Repository') 'Snap.ContentDelivery')

        $packagesDir = Join-Path $localAppData 'Packages'
        if (Test-Path -LiteralPath $packagesDir -PathType Container) {
            try {
                $pkgs = @(Get-ChildItem -LiteralPath $packagesDir -Directory -Filter '*Hutao*' -ErrorAction SilentlyContinue)
                foreach ($pkg in $pkgs) {
                    $ls = Join-Path $pkg.FullName 'LocalState'
                    foreach ($folder in @('Hutao', 'HutaoAlpha', 'HutaoCanary')) {
                        Add-CandidateDir (Join-Path (Join-Path (Join-Path $ls $folder) 'Repository') 'Snap.ContentDelivery')
                    }
                    Add-CandidateDir (Join-Path (Join-Path $ls 'Repository') 'Snap.ContentDelivery')
                    $lc = Join-Path (Join-Path $pkg.FullName 'LocalCache') 'Local'
                    Add-CandidateDir (Join-Path (Join-Path (Join-Path $lc 'Hutao') 'Repository') 'Snap.ContentDelivery')
                }
            } catch {
            }
        }
    }

    try {
        $parent = Split-Path -Parent $RootDir
        if (-not [string]::IsNullOrWhiteSpace($parent) -and (Test-Path -LiteralPath $parent -PathType Container)) {
            $siblings = @(Get-ChildItem -LiteralPath $parent -Directory -Filter '*Hutao*' -ErrorAction SilentlyContinue)
            foreach ($sib in $siblings) {
                Add-CandidateDir (Join-Path (Join-Path $sib.FullName 'App') 'OfflineContentDelivery')
                Add-CandidateDir (Join-Path (Join-Path (Join-Path $sib.FullName 'Snap.Hutao.Data') 'Repository') 'Snap.ContentDelivery')
                Add-CandidateDir (Join-Path (Join-Path $sib.FullName 'Repository') 'Snap.ContentDelivery')
            }
        }
    } catch {
    }

    $existingValid = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    if ($destExists) {
        try {
            $curFiles = @(Get-ChildItem -LiteralPath $destFull -File -ErrorAction SilentlyContinue)
            foreach ($cf in $curFiles) {
                if (-not (Test-AllowedContentDeliveryFileName $cf.Name)) { continue }
                $isDll = $cf.Name.EndsWith('.dll', [StringComparison]::OrdinalIgnoreCase)
                if (Test-X64PeFile -FilePath $cf.FullName -ExpectDll $isDll) {
                    $null = $existingValid.Add($cf.Name)
                }
            }
        } catch {
        }
    }

    $imported = New-Object System.Collections.Generic.List[string]
    $firstSource = $null

    foreach ($cand in $candidates) {
        try {
            $files = @(Get-ChildItem -LiteralPath $cand -File -ErrorAction SilentlyContinue)
            foreach ($f in $files) {
                if (-not (Test-AllowedContentDeliveryFileName $f.Name)) { continue }
                if ($existingValid.Contains($f.Name)) { continue }
                $isDll = $f.Name.EndsWith('.dll', [StringComparison]::OrdinalIgnoreCase)
                if (-not (Test-X64PeFile -FilePath $f.FullName -ExpectDll $isDll)) { continue }

                if (-not $destExists) {
                    New-Item -ItemType Directory -Force -Path $destFull | Out-Null
                    $destExists = $true
                }

                $dstFile = Join-Path $destFull $f.Name
                if (Test-Path -LiteralPath $dstFile) {
                    $destItem = Get-Item -LiteralPath $dstFile -Force
                    if ($destItem.PSIsContainer -or ($destItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
                }
                $tmpFile = Join-Path $destFull ([IO.Path]::GetRandomFileName())
                $srcHash = Get-PortableSha256 $f.FullName
                $sourceManifest = Join-Path $cand 'SHA256SUMS.txt'
                if (Test-Path -LiteralPath $sourceManifest -PathType Leaf) {
                    $advertised = Get-ExpectedSha256 $sourceManifest $f.Name
                    if (!$advertised -or $advertised -ne $srcHash) { continue }
                }
                try {
                    [IO.File]::Copy($f.FullName, $tmpFile, $false)
                    if ($srcHash -ne (Get-PortableSha256 $tmpFile)) { continue }
                    Move-Item -LiteralPath $tmpFile -Destination $dstFile -Force
                } finally {
                    if (Test-Path -LiteralPath $tmpFile) {
                        Remove-Item -LiteralPath $tmpFile -Force -ErrorAction SilentlyContinue
                    }
                }
                $null = $existingValid.Add($f.Name)
                $imported.Add($f.Name)
                if (-not $firstSource) { $firstSource = $cand }
            }
        } catch {
        }
    }

    if ($destExists -and $existingValid.Count -gt 0) {
        $manifestPath = Join-Path $destFull 'SHA256SUMS.txt'
        if ((Test-Path -LiteralPath $manifestPath) -and ((Get-Item -LiteralPath $manifestPath -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw '本地校验清单为链接，已跳过。'
        }
        if (($imported.Count -gt 0) -or (-not (Test-Path -LiteralPath $manifestPath))) {
            $allValid = @(Get-ChildItem -LiteralPath $destFull -File -ErrorAction SilentlyContinue |
                Where-Object { (Test-AllowedContentDeliveryFileName $_.Name) -and (Test-X64PeFile -FilePath $_.FullName -ExpectDll ($_.Name.EndsWith('.dll', [StringComparison]::OrdinalIgnoreCase))) } |
                Sort-Object Name)
            $sb = New-Object System.Text.StringBuilder
            foreach ($vf in $allValid) {
                $h = Get-PortableSha256 $vf.FullName
                $null = $sb.Append($h).Append('  ').Append($vf.Name).Append("`n")
            }
            $tmpManifest = Join-Path $destFull ([IO.Path]::GetRandomFileName())
            [IO.File]::WriteAllText($tmpManifest, $sb.ToString(), $utf8NoBom)
            Move-Item -LiteralPath $tmpManifest -Destination $manifestPath -Force
        }
    }

    if ($imported.Count -gt 0) {
        Write-Host "已自动检测到并合入本机旧版注入组件（来源: $firstSource）: $($imported -join '、')" -ForegroundColor Green
    }
}

function Sync-LocalComponents {
    param([string]$RootDir)
    $app = Join-Path $RootDir 'App'
    if (!(Test-LocalComponentDirectory $app)) { return }
    if (!(Test-Path -LiteralPath (Join-Path $app 'Snap.Hutao.Remastered.exe') -PathType Leaf)) { return }
    try {
        Merge-LocalContentDelivery -RootDir $RootDir
        # The previous updater cannot run new post-install steps. An installation
        # without this marker is checked on first launch by the new launcher.
        $marker = Join-Path $app '.local-components-checked'
        if (!(Test-Path -LiteralPath $marker)) {
            [IO.File]::Open($marker, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write).Dispose()
        }
    } catch {
        Write-Host "[提示] 本机旧版组件同步未完成，保留已有文件。$($_.Exception.Message)" -ForegroundColor Yellow
    }
}

try {
    $rawDir = $env:HUTAO_UPDATER_DIR
    if ([string]::IsNullOrWhiteSpace($rawDir)) {
        $rawDir = (Get-Location).Path
    }
    $baseDir = $rawDir.TrimEnd('\', '/')
    if ($baseDir -match '^[A-Za-z]:$') {
        $baseDir = $baseDir + '\'
    }

    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  Snap Hutao Remastered 便携版在线更新器' -ForegroundColor Cyan
    Write-Host "  仓库: $RepoFull" -ForegroundColor Cyan
    Write-Host "  目录: $baseDir" -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan

    if ($syncLocalOnly) {
        if (!$checkOnly) { Sync-LocalComponents -RootDir $baseDir }
        exit 0
    }

    $currentVerStr = Get-LocalVersionString $baseDir
    $currentVer = [Version]$currentVerStr
    Write-Host "当前本地版本: $currentVerStr"

    Write-Host '正在检查 GitHub Releases 最新版本...'
    $release = Get-LatestReleaseInfo
    $latestVerStr = $release.Version
    $latestVer = [Version]$latestVerStr
    Write-Host "远端最新版本: $($release.Tag)（来源: $($release.Source)）"

    $appDir = Join-Path $baseDir 'App'
    $metaCheck = Join-Path (Join-Path (Join-Path $appDir 'BundledMetadata') 'CHS') 'GenshinMetadata.hutaobin'
    $imgCheck = Join-Path (Join-Path $appDir 'BundledImages') 'manifest.json'
    $hasLocalResources = (Test-Path -LiteralPath $metaCheck) -and (Test-Path -LiteralPath $imgCheck)

    $updateAsset = Get-AssetByPattern $release.Assets '*-Portable-Update-win-x64.zip'
    $fullAsset = Get-AssetByPattern $release.Assets '*-Portable-Full-win-x64.zip'
    $sumsAsset = Get-AssetByPattern $release.Assets 'SHA256SUMS.txt'

    $selectedAsset = $null
    $isIncremental = $false
    if ($hasLocalResources -and (-not $forceFull) -and ($null -ne $updateAsset)) {
        $selectedAsset = $updateAsset
        $isIncremental = $true
    } elseif ($null -ne $fullAsset) {
        $selectedAsset = $fullAsset
        $isIncremental = $false
    } elseif ($null -ne $updateAsset) {
        $selectedAsset = $updateAsset
        $isIncremental = $true
    } else {
        throw "在 $($release.Tag) 中未找到可下载的便携版压缩包。"
    }

    $sizeText = ''
    if ($selectedAsset.Size -gt 0) {
        $sizeText = " ($([math]::Round($selectedAsset.Size / 1MB, 2)) MB)"
    }
    $modeLabel = if ($isIncremental) { '增量更新包（保留本地离线元数据与图标资源）' } else { '完整便携包（含全部离线元数据与图标资源）' }

    if (($latestVer -le $currentVer) -and (-not $force)) {
        Write-Host ''
        Write-Host "当前已经是最新版本（$currentVerStr）。" -ForegroundColor Green
        if (!$checkOnly) { Sync-LocalComponents -RootDir $baseDir }
        if ($checkOnly -or $nonInteractive) {
            exit 0
        }
        $launcherExe = Join-Path $baseDir 'Snap.Hutao.Portable.exe'
        if ((Test-Path -LiteralPath $launcherExe) -and (-not $noLaunch)) {
            $ans = Read-Host '是否直接启动程序？[Y/n]'
            if ([string]::IsNullOrWhiteSpace($ans) -or $ans.Trim().StartsWith('y', [StringComparison]::OrdinalIgnoreCase)) {
                Start-Process -FilePath $launcherExe -WorkingDirectory $baseDir -ArgumentList '--skip-update-check' | Out-Null
            }
        }
        exit 0
    }

    Write-Host ''
    Write-Host "发现可安装版本: $($release.Tag)" -ForegroundColor Green
    Write-Host "将使用: $($selectedAsset.Name)$sizeText"
    Write-Host "模式  : $modeLabel"
    Write-Host "地址  : $($selectedAsset.Url)"

    if ($checkOnly) {
        exit 0
    }

    $hasExistingInstall = (Test-Path -LiteralPath (Join-Path $baseDir 'Snap.Hutao.Portable.exe')) -or (Test-Path -LiteralPath (Join-Path $appDir 'Snap.Hutao.Remastered.exe'))
    if (-not $hasExistingInstall -and -not $nonInteractive) {
        Write-Host ''
        Write-Host '提示: 当前目录似乎尚未安装 Snap Hutao Remastered 便携版。' -ForegroundColor Yellow
        $ans = Read-Host "是否在当前目录下载并解压 $($release.Tag)？[y/N]"
        if (-not $ans -or -not $ans.Trim().StartsWith('y', [StringComparison]::OrdinalIgnoreCase)) {
            Write-Host '已取消。'
            exit 0
        }
    }

    $tmpDir = Join-Path $baseDir '_update_tmp'
    $stageDir = Join-Path $tmpDir 'stage'
    $backupAppDir = Join-Path $tmpDir 'App.old'
    $zipPath = Join-Path $tmpDir $selectedAsset.Name
    $sumsPath = Join-Path $tmpDir 'SHA256SUMS.txt'

    New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null

    if ($null -eq $sumsAsset) {
        throw '该版本缺少 SHA256SUMS.txt，已停止更新。'
    }
    Write-Host '正在下载校验文件 SHA256SUMS.txt ...'
    Invoke-FileDownload -Url $sumsAsset.Url -Destination $sumsPath -AllowResume $false
    $expectedHash = Get-ExpectedSha256 $sumsPath $selectedAsset.Name
    if (-not $expectedHash) {
        throw "SHA256SUMS.txt 缺少 $($selectedAsset.Name) 的 SHA-256 校验值，已停止更新。"
    }

    if ((Test-Path -LiteralPath $zipPath -PathType Leaf) -and ((Get-PortableSha256 $zipPath) -eq $expectedHash)) {
        Write-Host '缓存的安装包已通过 SHA-256 校验，跳过下载。' -ForegroundColor Green
    } else {
        Write-Host "正在下载 $($selectedAsset.Name)$sizeText ..."
        Invoke-FileDownload -Url $selectedAsset.Url -Destination $zipPath -AllowResume $true
        if ((Get-PortableSha256 $zipPath) -ne $expectedHash) {
            Write-Host '[警告] SHA-256 不匹配，将重新下载完整文件。' -ForegroundColor Yellow
            Remove-Item -LiteralPath $zipPath -Force
            Invoke-FileDownload -Url $selectedAsset.Url -Destination $zipPath -AllowResume $false
            if ((Get-PortableSha256 $zipPath) -ne $expectedHash) {
                Remove-Item -LiteralPath $zipPath -Force -ErrorAction SilentlyContinue
                throw 'SHA-256 校验失败，原程序未被修改。'
            }
        }
        Write-Host 'SHA-256 校验通过。' -ForegroundColor Green
    }

    Write-Host '正在解压更新包到临时目录...'
    Expand-ArchiveFast -ZipPath $zipPath -DestinationDir $stageDir

    $stageAppDir = Join-Path $stageDir 'App'
    $stageExe = Join-Path $stageAppDir 'Snap.Hutao.Remastered.exe'
    $stagePri = Join-Path $stageAppDir 'resources.pri'
    $stageLauncher = Join-Path $stageDir 'Snap.Hutao.Portable.exe'
    if (-not (Test-Path -LiteralPath $stageExe) -or -not (Test-Path -LiteralPath $stagePri) -or -not (Test-Path -LiteralPath $stageLauncher)) {
        throw '更新包结构校验失败（缺少 App\Snap.Hutao.Remastered.exe、resources.pri 或 Snap.Hutao.Portable.exe），已中止更新。'
    }

    Stop-PortableProcesses -RootDir $baseDir

    if (Test-Path -LiteralPath $backupAppDir) {
        Remove-Item -LiteralPath $backupAppDir -Recurse -Force
    }

    $preserveNames = @('OfflineContentDelivery')
    if ($isIncremental) {
        $preserveNames += @('BundledMetadata', 'BundledImages')
    }

    $movedPreserve = @()
    $oldAppBackedUp = $false
    $newAppInstalled = $false

    try {
        # Preserve local folders before replacing App
        if (Test-Path -LiteralPath $appDir) {
            foreach ($name in $preserveNames) {
                $src = Join-Path $appDir $name
                $dst = Join-Path $stageAppDir $name
                if (Test-Path -LiteralPath $src) {
                    if (Test-Path -LiteralPath $dst) {
                        Remove-Item -LiteralPath $dst -Recurse -Force
                    }
                    Write-Host "保留本地目录: App\$name"
                    Move-Item -LiteralPath $src -Destination $dst
                    $movedPreserve += $name
                }
            }

            $renamed = $false
            for ($attempt = 1; $attempt -le 5; $attempt++) {
                try {
                    Move-Item -LiteralPath $appDir -Destination $backupAppDir
                    $renamed = $true
                    break
                } catch {
                    if ($attempt -eq 5) { throw }
                    Write-Host "等待文件句柄释放（第 $attempt/5 次）..." -ForegroundColor Yellow
                    Stop-PortableProcesses -RootDir $baseDir
                    Start-Sleep -Seconds 1
                }
            }
            $oldAppBackedUp = $renamed
        }

        Move-Item -LiteralPath $stageAppDir -Destination $appDir
        $newAppInstalled = $true

        # Copy root files (never touch Snap.Hutao.Data or App)
        $rootItems = @(Get-ChildItem -LiteralPath $stageDir -Force)
        foreach ($item in $rootItems) {
            if ($item.Name -ieq 'App' -or $item.Name -ieq 'Snap.Hutao.Data') {
                continue
            }
            $target = Join-Path $baseDir $item.Name
            if ($item.PSIsContainer) {
                Copy-Item -LiteralPath $item.FullName -Destination $target -Recurse -Force
            } else {
                Copy-Item -LiteralPath $item.FullName -Destination $target -Force
            }
        }

        $verFile = Join-Path $baseDir 'portable-version.txt'
        [IO.File]::WriteAllText($verFile, $latestVerStr, $utf8NoBom)
    } catch {
        Write-Host "[错误] 替换文件失败，正在自动回滚: $($_.Exception.Message)" -ForegroundColor Red
        try {
            if ($newAppInstalled -and (Test-Path -LiteralPath $appDir)) {
                Move-Item -LiteralPath $appDir -Destination $stageAppDir -Force
            }
            if ($oldAppBackedUp -and (Test-Path -LiteralPath $backupAppDir)) {
                Move-Item -LiteralPath $backupAppDir -Destination $appDir -Force
            }
            foreach ($name in $movedPreserve) {
                $backSrc = Join-Path $stageAppDir $name
                $backDst = Join-Path $appDir $name
                if ((Test-Path -LiteralPath $backSrc) -and (Test-Path -LiteralPath $appDir) -and (-not (Test-Path -LiteralPath $backDst))) {
                    Move-Item -LiteralPath $backSrc -Destination $backDst -Force
                }
            }
        } catch {
            Write-Host "[严重] 自动回滚时发生异常: $($_.Exception.Message)" -ForegroundColor Red
            Write-Host "请手动检查 $tmpDir 目录。" -ForegroundColor Red
        }
        throw
    }

    Sync-LocalComponents -RootDir $baseDir

    Write-Host '正在清理临时更新文件...'
    try {
        Remove-Item -LiteralPath $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    } catch {
        Write-Host "[提示] 部分临时文件未能立即清理，可稍后手动删除 _update_tmp。" -ForegroundColor Yellow
    }

    Write-Host ''
    Write-Host "更新完成！已从 $currentVerStr 更新到 $latestVerStr。" -ForegroundColor Green
    Write-Host '个人数据目录 Snap.Hutao.Data 已完整保留。' -ForegroundColor Green

    if (-not $noLaunch) {
        $launcherExe = Join-Path $baseDir 'Snap.Hutao.Portable.exe'
        if (Test-Path -LiteralPath $launcherExe) {
            Write-Host '正在启动 Snap Hutao Remastered ...'
            Start-Process -FilePath $launcherExe -WorkingDirectory $baseDir -ArgumentList '--skip-update-check' | Out-Null
        }
    }
    exit 0
} catch {
    Write-Host ''
    Write-Host "[失败] $($_.Exception.Message)" -ForegroundColor Red
    Pause-IfInteractive '更新未完成，按回车键退出...'
    [Environment]::Exit(1)
}
