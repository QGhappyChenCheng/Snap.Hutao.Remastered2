# Test only our own WinUI windows with a disposable profile on the hosted Windows runner.
using namespace System.Windows.Automation
param([ValidateSet('Draft','Full','Update')][string]$Mode, [switch]$Offline)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
trap { Write-Output "::error::$Mode line $($_.InvocationInfo.ScriptLineNumber) $($_.Exception.Message -replace '[\r\n]+',' ')"; exit 1 }
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted' -or !$env:RUNNER_TEMP) { throw 'Requires a hosted test worker' }
$expected = if ($Mode -eq 'Draft') { '0.2.8.261226' } else { '0.2.9.261226' }
$base = Join-Path $env:RUNNER_TEMP "Hutao $Mode"
if ((Get-Content "$base\portable-version.txt" -Raw).Trim() -ne '0.2.9.261226') { throw 'Wrong application version' }
if (!(Test-Path "$base\Snap.Hutao.Data\marker.txt")) { throw 'Missing test marker' }
$root = Join-Path $env:RUNNER_TEMP ('Release window ' + $Mode + '-' + $Offline.IsPresent)
if (Test-Path $root) { throw 'Test folder already exists' }
$profile = "$root\Snap.Hutao.Data"
New-Item -Type Directory -Path $profile -Force | Out-Null
$null = New-Item -Type Junction -Path "$root\App" -Target "$base\App"
Copy-Item "$base\Snap.Hutao.Portable.exe","$base\portable-version.txt" $root
$settings = "$profile\settings.json"
$lastKey = 'Snap::Hutao::Application::Update::LastVersion'
$state = @{ $lastKey='0.2.8.261226'; 'Snap::Hutao::Application::Elevation::AutoRestartAsAdmin'=$false }
[IO.File]::WriteAllText($settings, ($state | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
function Get-WebViewRuntime {
    foreach ($parent in [Environment]::GetFolderPath('ProgramFilesX86'),$env:ProgramFiles,$env:LOCALAPPDATA) {
        $binary = Get-ChildItem "$parent\Microsoft\EdgeWebView\Application\*\msedgewebview2.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($binary) { return $binary }
    }
}
if (!(Get-WebViewRuntime)) {
    $installer = Join-Path $env:RUNNER_TEMP 'MicrosoftEdgeWebview2Setup.exe'
    curl.exe -fsSL --retry 2 -o $installer 'https://go.microsoft.com/fwlink/p/?LinkId=2124703'
    if ($LASTEXITCODE) { throw 'Microsoft WebView2 setup download failed' }
    $signature = Get-AuthenticodeSignature $installer
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'CN=Microsoft Corporation[, ]') { throw 'Untrusted WebView2 setup' }
    $setup = Start-Process $installer -ArgumentList '/silent /install' -PassThru
    if (!$setup.WaitForExit(180000) -or !(Get-WebViewRuntime)) { throw 'WebView2 setup failed' }
}
Write-Output "::notice::WebView2 runtime $((Get-WebViewRuntime).VersionInfo.ProductVersion) for a disposable $Mode profile"
Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes
$process = $null
$observed = $false
$owned = 0
$labels = @()
$rule = $null
try {
    if ($Offline) {
        # This is an ephemeral GitHub VM, with a separate WebView2 profile.
        # Scope the temporary block to the WebView2 runtime executable only.
        $runtime = (Get-WebViewRuntime).FullName
        if ([IO.Path]::GetFileName($runtime) -ne 'msedgewebview2.exe') { throw 'Missing runtime' }
        $name = 'Hutao-WebView2-Test-' + [guid]::NewGuid().ToString()
        $rule = New-NetFirewallRule -Name $name -DisplayName $name -Direction Outbound -Program $runtime -Profile Any -Action Block
        $active = @((Get-NetFirewallProfile) | Where-Object { $_.Enabled -eq 'True' })
        Write-Output "::notice::Offline case limited to msedgewebview2.exe on the test VM ($($active.Count) enabled profiles)"
    }
    $launcher = Start-Process "$root\Snap.Hutao.Portable.exe" -ArgumentList '--skip-update-check' -PassThru -WorkingDirectory $root
    if (!$launcher.WaitForExit(45000) -or $launcher.ExitCode) { throw 'Launcher failed' }
    for ($i = 0; $i -lt 50 -and !$observed; $i++) {
        Start-Sleep 1
        if (!$process) {
            $process = Get-Process -Name 'Snap.Hutao.Remastered' -ErrorAction SilentlyContinue |
                Where-Object { $_.Path -eq "$root\App\Snap.Hutao.Remastered.exe" -or $_.Path -eq "$base\App\Snap.Hutao.Remastered.exe" } | Select-Object -First 1
            if (!$process) { continue }
        }
        if ($process.HasExited) { throw 'Application exited before showing the release' }
        $filter = [PropertyCondition]::new([AutomationElement]::ProcessIdProperty, [int]$process.Id)
        $windows = [AutomationElement]::RootElement.FindAll([TreeScope]::Children, $filter)
        $owned = [Math]::Max([int]$windows.Count, [int]$owned)
        foreach ($window in $windows) {
            try {
                $names = @($window.Current.Name)
                foreach ($type in [ControlType]::Document,[ControlType]::Text) {
                    $elements = $window.FindAll([TreeScope]::Descendants,[PropertyCondition]::new([AutomationElement]::ControlTypeProperty,$type))
                    foreach ($child in $elements) { $names += $child.Current.Name }
                }
                foreach ($name in $names) {
                    if ($name -match 'GitHub|GPTRefrash|snaphutaorp|ERR_|WebView2' -and $labels.Count -lt 4) {
                        $label = $name.Substring(0, [Math]::Min(100,$name.Length))
                        if ($labels -notcontains $label) { $labels += $label }
                    }
                    if ($Offline) {
                        if ($name -like "*$expected*" -and $name -like '*GPTRefrash*' -and $name -like '*GitHub*') {
                            throw 'The WebView reached GitHub despite the test rule'
                        }
                        if ($name -match 'GitHub could not load|GPTRefrash release notes|GPTRefrash . Release notes') { $observed = $true }
                    } elseif ($name -like "*$expected*" -and $name -like '*GPTRefrash*' -and $name -like '*GitHub*') {
                        $observed = $true
                    }
                }
                if ($observed) { break }
            } catch [ElementNotAvailableException] { continue }
        }
    }
    $saved = (Get-Content $settings -Raw -Encoding UTF8 | ConvertFrom-Json).$lastKey
    if (!$observed) {
        $web = Test-Path "$profile\WebView2"
        throw "No matching release document. Windows $owned, WebView profile $web, version $saved, labels $($labels -join ' ')"
    }
    if ($saved -ne '0.2.9.261226') { throw 'Missing first-launch version change' }
    if ($Offline) {
        Write-Output "::notice::$Mode verified the bilingual retry page after a simulated GitHub connection failure"
    } else {
        Write-Output "::notice::$Mode verified GitHub release $expected in the real startup WebView2 window after upgrading from 0.2.8"
    }
} finally {
    if ($process -and !$process.HasExited) {
        $null = $process.CloseMainWindow()
        if (!$process.WaitForExit(5000)) { $process.Kill(); $null = $process.WaitForExit(5000) }
    }
    if ($rule) {
        Remove-NetFirewallRule -Name $rule.Name
        Write-Output '::notice::Removed the temporary WebView2 test rule'
    }
}
