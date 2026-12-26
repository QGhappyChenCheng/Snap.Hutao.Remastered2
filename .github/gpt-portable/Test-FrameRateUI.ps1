# Run only on disposable, game-free GitHub-hosted Windows workers.
using namespace System.Windows.Automation
param([ValidateSet('Full','Update','Previous','Draft')][string]$Mode)
$ErrorActionPreference = 'Stop'
$folder = if ($Mode -eq 'Previous') { 'Update' } else { $Mode }
$root = Join-Path $env:RUNNER_TEMP "Hutao $folder"
if (!$env:GITHUB_ACTIONS -or !$env:RUNNER_TEMP -or !(Test-Path "$root\Snap.Hutao.Data\marker.txt")) { throw 'Missing hosted worker fixture' }
$version = if ($Mode -eq 'Previous') { '0.2.7.261226' } else { '0.2.8.261226' }
$profileDb = Join-Path $root 'Snap.Hutao.Data\Userdata.db'
$launcher = Join-Path $root 'Snap.Hutao.Portable.exe'
$mainExe = Join-Path $root 'App\Snap.Hutao.Remastered.exe'
$case = 'startup'
trap {
    Write-Output "::error::$Mode $case line $($_.InvocationInfo.ScriptLineNumber) $($_.Exception.Message -replace '[\r\n]+', ' ')"
    exit 1
}
if ((Get-Item $mainExe).VersionInfo.ProductVersion -ne $version) { throw 'Wrong test binary' }
if ($Mode -in 'Full','Draft' -and (Test-Path "$root\App\OfflineContentDelivery")) { throw 'Expected a clean install' }
function Start-PortableWindow([bool]$OpenSettings) {
    $cli = @('--skip-update-check')
    if ($OpenSettings) { $cli += 'hutao://launch?uid=ui-check-no-account' }
    $process = Start-Process $launcher -ArgumentList $cli -PassThru -WorkingDirectory $root
    if (!$process.WaitForExit(60000) -or $process.ExitCode -ne 0) { throw 'Launcher failed' }
    for ($i = 0; $i -lt 60; $i++) {
        Start-Sleep -Seconds 1
        $window = Get-Process -Name Snap.Hutao.Remastered -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -eq $mainExe -and $_.MainWindowHandle -ne 0 -and $_.Responding -and $_.MainWindowTitle.Contains($version) } |
            Select-Object -First 1
        if ($window -and (Test-Path $profileDb)) { Start-Sleep -Seconds 5; return $window }
    }
    throw "No responsive $version window or disposable profile"
}
function Close-PortableWindow($Window) {
    if (!$Window.HasExited) {
        $null = $Window.CloseMainWindow()
        if (!$Window.WaitForExit(5000)) { $Window.Kill(); $null = $Window.WaitForExit(5000) }
    }
}
function Set-DisposableCase([string]$Key) {
    python "$PSScriptRoot/Test-FpsProfile.py" $Mode $Key
    if ($LASTEXITCODE) { throw "Disposable profile check failed for $Key" }
}
if ($Mode -ne 'Update') {
    if (Test-Path $profileDb) { throw 'Disposable profile was not empty' }
    $boot = Start-PortableWindow $false
    Close-PortableWindow $boot
}
if ($Mode -eq 'Previous') {
    Set-DisposableCase 'previous'
    Write-Output '::notice::Initialized a genuine 0.2.7 profile with admin opt-out, independent FPS and saved 144/30 FPS'
    return
}
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
function Select-OptionsTab($Screen, [bool]$FrameRate) {
    $names = if ($FrameRate) { @('Frame rate','帧率解锁','幀率解鎖') } else { @('Injection Options','注入选项','注入選項') }
    $tab = $null
    for ($i = 0; $i -lt 14 -and !$tab; $i++) {
        $peers = $Screen.FindAll([TreeScope]::Descendants, [Condition]::TrueCondition)
        foreach ($peer in $peers) {
            try {
                if ($peer.Current.Name -notin $names -and !($FrameRate -and $peer.Current.AutomationId -eq 'FrameRateTab')) { continue }
                $parent = $peer
                for ($level=0; $level -lt 4 -and $null -ne $parent; $level++) {
                    if ($parent.Current.ClassName -match 'Pivot.*Item|TabItem|RadioButton' -or $parent.Current.ControlType -eq [ControlType]::TabItem) {
                        $tab = $parent
                        break
                    }
                    $parent = [TreeWalker]::ControlViewWalker.GetParent($parent)
                }
            } catch {}
            if ($tab) { break }
        }
        if (!$tab -and $i -eq 4 -and $FrameRate) {
            $p = Start-Process $launcher -ArgumentList @('--skip-update-check','hutao://launch?uid=ui-check-no-account') -PassThru -WorkingDirectory $root
            $null = $p.WaitForExit(8000)
        }
        if (!$tab) { Start-Sleep 1 }
    }
    if (!$tab) { throw "Missing tab $($names[0])" }
    $action = $null
    if ($tab.TryGetCurrentPattern([SelectionItemPattern]::Pattern, [ref]$action)) { $action.Select() }
    elseif ($tab.TryGetCurrentPattern([InvokePattern]::Pattern, [ref]$action)) { $action.Invoke() }
    else { throw "No selection on $($names[0])" }
    Start-Sleep -Seconds 2
}
function Get-Control($Screen, [string]$Id) {
    $filter = [PropertyCondition]::new([AutomationElement]::AutomationIdProperty, $Id)
    for ($i=0; $i -lt 12; $i++) {
        $control = $Screen.FindFirst([TreeScope]::Descendants, $filter)
        if ($null -ne $control) { return $control }
        Start-Sleep -Milliseconds 300
    }
    $summary = @()
    foreach ($el in $Screen.FindAll([TreeScope]::Descendants, [Condition]::TrueCondition)) {
        if ($el.Current.ClassName -match 'ToggleSwitch|NumberBox|PivotItem') {
            $summary += "$($el.Current.ClassName) $($el.Current.AutomationId) $($el.Current.Name)"
        }
    }
    throw "Missing $Id. Visible controls $(($summary | Select-Object -First 8) -join ' / ')"
}
function Assert-Enabled($Control, [bool]$Expected) {
    for ($i=0; $i -lt 10; $i++) {
        if ($Control.Current.IsEnabled -eq $Expected) { return }
        Start-Sleep -Milliseconds 200
    }
    throw "Wrong enabled state for $($Control.Current.AutomationId), expected $Expected"
}
function Read-Switch($Control) {
    $toggle = $Control.GetCurrentPattern([TogglePattern]::Pattern)
    return ($toggle.Current.ToggleState -eq [ToggleState]::On)
}
function Assert-Switch($Control, [bool]$Expected) {
    for ($i=0; $i -lt 12; $i++) {
        if ((Read-Switch $Control) -eq $Expected) { return }
        Start-Sleep -Milliseconds 150
    }
    throw "Wrong state for $($Control.Current.AutomationId), expected $Expected"
}
function Set-Switch($Control, [bool]$Next) {
    Assert-Enabled $Control $true
    if ((Read-Switch $Control) -ne $Next) {
        $Control.GetCurrentPattern([TogglePattern]::Pattern).Toggle()
        Start-Sleep -Milliseconds 500
    }
    Assert-Switch $Control $Next
}
function Assert-Range($Control, [int]$Target) {
    $range = $Control.GetCurrentPattern([RangeValuePattern]::Pattern).Current
    if ($range.Minimum -ne 10 -or $range.Maximum -ne 240 -or $range.Value -ne $Target) {
        throw "Wrong limits or target for $($Control.Current.AutomationId), got $($range.Minimum) $($range.Maximum) $($range.Value)"
    }
}

# No account or game binary is present. Open only the settings UI on a disposable path.
$scenarios = if ($Mode -eq 'Update') { @('saved','again','legacy-only') } else { @('fresh','again','high') }
foreach ($case in $scenarios) {
    Set-DisposableCase $case
    $window = Start-PortableWindow $true
    try {
        $screen = [AutomationElement]::FromHandle($window.MainWindowHandle)
        $expectedMaster = $case -eq 'legacy-only'
        $expectedFps = $case -in 'saved','again'
        $expectedBackground = $case -in 'saved','again'
        $foreground = 120
        $background = 10
        if ($case -eq 'high') { $foreground = 240; $background = 240 }
        if ($case -eq 'legacy-only') { $foreground = 165; $background = 24 }
        if ($case -eq 'saved' -or ($case -eq 'again' -and $Mode -eq 'Update')) { $foreground = 144; $background = 30 }
        Select-OptionsTab $screen $true
        $fps = Get-Control $screen 'IndependentFpsSwitch'
        $bgSwitch = Get-Control $screen 'BackgroundFpsSwitch'
        $fgBox = Get-Control $screen 'ForegroundFpsTarget'
        $bgBox = Get-Control $screen 'BackgroundFpsTarget'
        Assert-Enabled $fps $true
        Assert-Switch $fps $expectedFps
        Assert-Switch $bgSwitch $expectedBackground
        Assert-Enabled $fgBox $expectedFps
        Assert-Enabled $bgSwitch $expectedFps
        Assert-Enabled $bgBox ($expectedFps -and $expectedBackground)
        Assert-Range $fgBox $foreground
        Assert-Range $bgBox $background
        Write-Output "::notice::$Mode verified $case targets $foreground/$background and initial FPS $expectedFps"
        Set-Switch $fps $true
        Assert-Enabled $fgBox $true
        Set-Switch $bgSwitch $true
        Assert-Enabled $bgBox $true
        Set-Switch $fps $false
        Assert-Enabled $fgBox $false
        Assert-Enabled $bgSwitch $false
        Assert-Enabled $bgBox $false
        Set-Switch $fps $true
        Assert-Switch $bgSwitch $true
        Assert-Enabled $bgBox $true
        Select-OptionsTab $screen $false
        $master = Get-Control $screen 'LegacyMasterSwitch'
        $fov = Get-Control $screen 'LegacyFovSwitch'
        Assert-Enabled $master $true
        Assert-Switch $master $expectedMaster
        Assert-Enabled $fov $expectedMaster
        Assert-Switch $fov $false
        Set-Switch $master $true
        Assert-Enabled $fov $true
        Set-Switch $master $false
        Assert-Enabled $fov $false
        Select-OptionsTab $screen $true
        Assert-Switch (Get-Control $screen 'IndependentFpsSwitch') $true
        Assert-Enabled (Get-Control $screen 'ForegroundFpsTarget') $true
        Assert-Range (Get-Control $screen 'ForegroundFpsTarget') $foreground
        Assert-Enabled (Get-Control $screen 'BackgroundFpsTarget') $true
        Write-Output "::notice::$Mode $case confirmed separate toggles, legacy gating and FPS active with master off"
        $window.Refresh()
        if ($window.HasExited -or !$window.Responding) { throw 'Application stopped responding' }
        if ($case -eq $scenarios[0]) { Write-Output "::notice::Updated application responsive with title $($window.MainWindowTitle)" }
        if (Get-Process -Name 'Snap.Hutao.FpsUnlocker','Snap.Hutao.Remastered.FullTrust' -ErrorAction SilentlyContinue) {
            throw 'Opening settings alone should not run optional components'
        }
    } finally {
        Close-PortableWindow $window
    }
}
Set-DisposableCase 'end'
Write-Output "::notice::$Mode confirmed independent FPS-on/master-off persistence"
