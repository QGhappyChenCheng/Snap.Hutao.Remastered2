@echo off
setlocal
chcp 65001 >nul
set "HUTAO_UPDATER_SCRIPT=%~f0"
set "HUTAO_UPDATER_DIR=%~dp0"
set "HUTAO_UPDATER_ARGS=%*"
(powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "[Console]::InputEncoding=[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false); $raw=[IO.File]::ReadAllText($env:HUTAO_UPDATER_SCRIPT,(New-Object System.Text.UTF8Encoding($false))); $m='#__HUTAO_'+'PS_PAYLOAD__'; $i=$raw.IndexOf($m); if($i -lt 0){throw 'Updater payload missing'}; & ([scriptblock]::Create($raw.Substring($i+$m.Length)))" & if errorlevel 1 (exit /b 1) else (exit /b 0))
#__HUTAO_PS_PAYLOAD__
$ErrorActionPreference = 'Stop'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {
}

$RepoOwner = 'QGhappyChenCheng'
$RepoName = 'Snap.Hutao.Remastered-GPTRefrash'
$RepoFull = "$RepoOwner/$RepoName"
$ApiLatestUrl = "https://api.github.com/repos/$RepoFull/releases/latest"
$WebLatestUrl = "https://github.com/$RepoFull/releases/latest"
$UserAgent = 'Snap-Hutao-Portable-Updater/1.0'

# Parse arguments passed through the batch wrapper
$checkOnly = $false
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

function Get-LatestReleaseInfo {
    # Primary: GitHub REST API (returns full asset list and sizes)
    try {
        $headers = @{
            'User-Agent' = $UserAgent
            'Accept'     = 'application/vnd.github+json'
        }
        $rel = Invoke-RestMethod -Uri $ApiLatestUrl -Headers $headers -TimeoutSec 20
        if ($null -ne $rel -and -not [string]::IsNullOrWhiteSpace($rel.tag_name)) {
            $verStr = Extract-VersionString $rel.tag_name
            if ($verStr) {
                $assetMap = @{}
                if ($null -ne $rel.assets) {
                    foreach ($a in $rel.assets) {
                        $assetMap[$a.name] = [pscustomobject]@{
                            Name = [string]$a.name
                            Url  = [string]$a.browser_download_url
                            Size = [long]$a.size
                        }
                    }
                }
                return [pscustomobject]@{
                    Source  = 'api'
                    Tag     = [string]$rel.tag_name
                    Version = $verStr
                    Assets  = $assetMap
                    HtmlUrl = [string]$rel.html_url
                }
            }
        }
    } catch {
        Write-Host "[提示] GitHub API 暂不可用（$($_.Exception.Message)），尝试使用 Releases 重定向方式检测..." -ForegroundColor Yellow
    }

    # Fallback: HEAD redirect on releases/latest (avoids API rate limits)
    $location = $null
    try {
        $req = [Net.HttpWebRequest]::Create($WebLatestUrl)
        $req.Method = 'HEAD'
        $req.AllowAutoRedirect = $false
        $req.Timeout = 20000
        $req.UserAgent = $UserAgent
        $resp = $req.GetResponse()
        try {
            $location = $resp.Headers['Location']
        } finally {
            $resp.Close()
        }
    } catch {
        $errResp = $_.Exception.Response
        if ($null -ne $errResp) {
            try {
                $location = $errResp.Headers['Location']
            } finally {
                try { $errResp.Close() } catch {}
            }
        }
        if (-not $location) {
            throw "无法连接 GitHub Releases（$($_.Exception.Message)）。"
        }
    }

    if ([string]::IsNullOrWhiteSpace($location)) {
        throw 'GitHub Releases 未返回最新版本跳转地址。'
    }

    $tag = $location.TrimEnd('/')
    $slash = $tag.LastIndexOf('/')
    if ($slash -ge 0) {
        $tag = $tag.Substring($slash + 1)
    }
    $verStr = Extract-VersionString $tag
    if (-not $verStr) {
        throw "无法从标签名解析版本号：$tag"
    }

    $baseDl = "https://github.com/$RepoFull/releases/download/$tag"
    $candidates = @(
        "Snap.Hutao.Remastered-$verStr-Portable-Update-win-x64.zip",
        "Snap.Hutao.Remastered-$verStr-Portable-Full-win-x64.zip",
        'SHA256SUMS.txt'
    )
    $assetMap = @{}
    foreach ($name in $candidates) {
        $url = "$baseDl/$name"
        $probe = Test-RemoteAssetUrl $url
        if ($probe.Exists) {
            $assetMap[$name] = [pscustomobject]@{
                Name = $name
                Url  = $url
                Size = $probe.Size
            }
        }
    }

    return [pscustomobject]@{
        Source  = 'redirect'
        Tag     = $tag
        Version = $verStr
        Assets  = $assetMap
        HtmlUrl = "https://github.com/$RepoFull/releases/tag/$tag"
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

function Get-ArchiveSha256 {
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

    if ((Test-Path -LiteralPath $zipPath -PathType Leaf) -and ((Get-ArchiveSha256 $zipPath) -eq $expectedHash)) {
        Write-Host '缓存的安装包已通过 SHA-256 校验，跳过下载。' -ForegroundColor Green
    } else {
        Write-Host "正在下载 $($selectedAsset.Name)$sizeText ..."
        Invoke-FileDownload -Url $selectedAsset.Url -Destination $zipPath -AllowResume $true
        if ((Get-ArchiveSha256 $zipPath) -ne $expectedHash) {
            Write-Host '[警告] SHA-256 不匹配，将重新下载完整文件。' -ForegroundColor Yellow
            Remove-Item -LiteralPath $zipPath -Force
            Invoke-FileDownload -Url $selectedAsset.Url -Destination $zipPath -AllowResume $false
            if ((Get-ArchiveSha256 $zipPath) -ne $expectedHash) {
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
