# Inspect only the disposable installation. No game is installed or launched.
using namespace System.Windows.Automation
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/LocalSyncFixture.ps1"
$root = Join-Path $env:RUNNER_TEMP 'Hutao Update'
trap { Write-Output "::error::$($_.Exception.Message -replace '[\r\n]+', ' ')"; exit 1 }

function Show-ControlSummary($Screen) {
    $items = $Screen.FindAll([TreeScope]::Descendants, [Condition]::TrueCondition)
    $classes = @{}
    $nav = @()
    foreach ($el in $items) {
        try {
            $class = $el.Current.ClassName
            $type = $el.Current.ControlType.ProgrammaticName -replace '^ControlType\.',''
            if ($class -match 'NavigationViewItem|Pivot|NumberBox|Dialog|LaunchGame|TabItem' -or $type -in 'TabItem','Tab','Spinner') {
                $id = "$type/$class"
                $classes[$id] += 1
            }
            if ($type -eq 'TabItem' -or $class -match 'Pivot.*Item|NumberBox' -or $el.Current.Name -in @('Game Launcher','启动游戏','啟動遊戲','Injection Options','注入选项','注入選項')) {
                $patterns = ($el.GetSupportedPatterns() | ForEach-Object { $_.ProgrammaticName -replace 'PatternIdentifiers.Pattern','' }) -join ','
                $name = $el.Current.Name
                $nav += "$class($name,$($el.Current.IsEnabled),$patterns)"
            }
        } catch {}
    }
    $report = ($classes.Keys | ForEach-Object { "$_=$($classes[$_])" }) -join ' '
    Write-Host "Controls $report, peers $($nav -join ' / ')"
}

function Show-SelectedPage($Screen) {
    $peers = $Screen.FindAll([TreeScope]::Descendants, [Condition]::TrueCondition)
    $classes = @{}
    $selected = @()
    $visible = @()
    foreach ($peer in $peers) {
        try {
            $class = $peer.Current.ClassName -replace '^Microsoft.UI.Xaml.Controls\.',''
            if ($class) { $classes[$class] += 1 }
            $name = $peer.Current.Name
            if ($name -in 'Game Options','Custom startup','Injection Options','Frame Rate Hot Switch','Target Frame Rate','游戏选项','注入选项','目标帧率','遊戲選項','注入選項') {
                $visible += "$name ($class)"
            }
            if ($class -eq 'NavigationViewItem') {
                $pattern = $null
                if ($peer.TryGetCurrentPattern([SelectionItemPattern]::Pattern, [ref]$pattern) -and $pattern.Current.IsSelected) {
                    $selected += $name
                }
            }
        } catch {}
    }
    $sample = ($classes.Keys | Sort-Object | Select-Object -First 65 | ForEach-Object { "$_=$($classes[$_])" }) -join ' '
    Write-Host "Page selection [$($selected -join ',')] launch labels [$($visible -join ',')] control classes $sample"
    return ($selected -contains 'Game Launcher' -or $selected -contains '启动游戏' -or $selected -contains '啟動遊戲')
}

function Get-FrameRateControls($Handle) {
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $screen = [AutomationElement]::FromHandle($Handle)
    $tabs = @('Injection Options','注入选项','注入選項')
    Start-Sleep -Seconds 3
    $onPage = Show-SelectedPage $screen
    if (!$onPage) {
        # Also exercise activation after the primary window has finished startup.
        $second = Start-Process "$root\Snap.Hutao.Portable.exe" -ArgumentList @('--skip-update-check','hutao://launch?uid=ui-check-no-account') -PassThru -WorkingDirectory $root
        $null = $second.WaitForExit(8000)
        Start-Sleep -Seconds 5
        $onPage = Show-SelectedPage $screen
    }
    $tab = $null
    for ($attempt=0; $attempt -lt 12 -and !$tab; $attempt++) {
        $peers = $screen.FindAll([TreeScope]::Descendants, [Condition]::TrueCondition)
        foreach ($item in $peers) {
            try {
                if ($item.Current.Name -notin $tabs) { continue }
                $parent = $item
                for ($level=0; $level -lt 4 -and $null -ne $parent; $level++) {
                    if ($parent.Current.ClassName -match 'Pivot.*Item|TabItem|ListViewItem|RadioButton' -or $parent.Current.ControlType -eq [ControlType]::TabItem) {
                        $tab = $parent
                        break
                    }
                    $parent = [TreeWalker]::ControlViewWalker.GetParent($parent)
                }
                if ($tab) { break }
            } catch {}
        }
        if (!$tab) { Start-Sleep 1 }
    }
    $null = Show-SelectedPage $screen
    Show-ControlSummary $screen
    if (!$tab) {
        Write-Host 'No settings tab found for the empty test profile'
        return
    }
    $action = $null
    if ($tab.TryGetCurrentPattern([SelectionItemPattern]::Pattern, [ref]$action)) {
        $action.Select()
        Write-Host 'Selected the launch options tab'
    } elseif ($tab.TryGetCurrentPattern([InvokePattern]::Pattern, [ref]$action)) {
        $action.Invoke()
        Write-Host 'Opened the launch options tab'
    }
    Start-Sleep -Seconds 4
    Show-ControlSummary $screen
    $null = Show-SelectedPage $screen
    $peers = $screen.FindAll([TreeScope]::Descendants, [Condition]::TrueCondition)
    foreach ($box in $peers) {
        if ($box.Current.ClassName -match 'ToggleSwitch' -and $box.Current.AutomationId -in 'TargetFpsToggleSwitch','DisablePlayerPerspectiveToggleSwitch') {
            $toggle = $null
            if ($box.TryGetCurrentPattern([TogglePattern]::Pattern, [ref]$toggle)) {
                Write-Host "Toggle $($box.Current.AutomationId) state=$($toggle.Current.ToggleState)"
            }
        }
        if ($box.Current.ClassName -notmatch 'NumberBox' -and $box.Current.ControlType -ne [ControlType]::Spinner) { continue }
        $pattern = $null
        if ($box.TryGetCurrentPattern([RangeValuePattern]::Pattern, [ref]$pattern)) {
            $range = $pattern.Current
            Write-Host "Numeric setting $($box.Current.Name) min=$($range.Minimum) max=$($range.Maximum) value=$($range.Value)"
            [pscustomobject]@{ Lower = $range.Minimum; Upper = $range.Maximum; Target = $range.Value }
        } elseif ($box.TryGetCurrentPattern([ValuePattern]::Pattern, [ref]$pattern)) {
            Write-Host "Numeric setting $($box.Current.Name) available as value=$($pattern.Current.Value)"
        }
    }
}

# Activation opens the settings page. This non-numeric fixture UID cannot
# match a game account, so the empty profile returns before starting any game.
if (!$env:GITHUB_ACTIONS -or !$env:RUNNER_TEMP -or !(Test-Path "$root\Snap.Hutao.Data\marker.txt")) { throw 'Requires a hosted test worker' }

# On first run there is no selected path and the app intentionally shows
# only the path picker. Let the released program create its own empty schema.
$profile = Join-Path $root 'Snap.Hutao.Data'
$db = Join-Path $profile 'Userdata.db'
if (Test-Path $db) { throw 'Expected the new disposable profile to be empty' }
$first = Start-Process "$root\Snap.Hutao.Portable.exe" -ArgumentList '--skip-update-check' -PassThru -WorkingDirectory $root
if (!$first.WaitForExit(60000) -or $first.ExitCode) { throw 'First launch failed' }
$boot = $null
for ($i=0; $i -lt 60; $i++) {
    Start-Sleep 1
    $boot = Get-Process -Name Snap.Hutao.Remastered -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -eq "$root\App\Snap.Hutao.Remastered.exe" -and $_.MainWindowHandle -ne 0 -and $_.Responding } |
        Select-Object -First 1
    if ($boot -and (Test-Path $db)) { break }
}
if (!$boot -or !(Test-Path $db)) { throw 'Empty profile database not initialized' }
Start-Sleep 4
Confirm-LocalSyncFixture $root
Write-Output '::notice::0.2.5 first-launch recovery verified the imported fixture bytes and manifest'
$null = $boot.CloseMainWindow()
if (!$boot.WaitForExit(4000)) { $boot.Kill(); $null = $boot.WaitForExit(5000) }

# Exercise display of fresh, high and in-range settings using a path string
# only. No game executable or credentials are present on the hosted worker.
$fixture = @'
import json, os, sqlite3, sys
from pathlib import Path
root = Path(os.environ['RUNNER_TEMP']) / 'Hutao Update'
profile = root / 'Snap.Hutao.Data'
assert os.environ.get('GITHUB_ACTIONS') == 'true' and (profile / 'marker.txt').is_file()
assert (profile / 'Userdata.db').is_file()
game = root / 'EmptyFixture' / 'Unavailable.exe'
game.parent.mkdir(exist_ok=True)
assert not game.exists()
mode = sys.argv[1]
db = sqlite3.connect(profile / 'Userdata.db')
with db:
    assert db.execute('SELECT COUNT(*) FROM users').fetchone()[0] == 0
    base = 'Snap::Hutao::Game::Path'
    settings = {base: str(game), base + '::Entries': json.dumps([{'Path':str(game)}])}
    if mode != 'fresh':
        top, bg = {'high':(2000,300), 'saved':(144,30)}[mode]
        key = 'Snap::Hutao::Game::Island::FrameRate'
        settings[key] = str(top)
        settings[key + '::Background::Target'] = str(bg)
    db.executemany('INSERT INTO settings (Key, Value) VALUES (?, ?) ON CONFLICT(Key) DO UPDATE SET Value=excluded.Value', settings.items())
db.close()
'@

foreach ($case in @('fresh','high','saved')) {
    $fixture | python - $case
    if ($LASTEXITCODE) { throw "Disposable profile setup failed for $case" }
    Write-Host "Opening settings for the $case test case"
    $launcher = Start-Process "$root\Snap.Hutao.Portable.exe" -ArgumentList @('--skip-update-check','hutao://launch?uid=ui-check-no-account') -PassThru -WorkingDirectory $root
    if (!$launcher.WaitForExit(60000) -or $launcher.ExitCode -ne 0) { throw 'Launcher failed' }
    for ($i = 0; $i -lt 60; $i++) {
        Start-Sleep 1
        $windows = @(Get-Process -Name Snap.Hutao.Remastered -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -eq "$root\App\Snap.Hutao.Remastered.exe" -and $_.MainWindowHandle -ne 0 -and $_.Responding -and $_.MainWindowTitle.Contains('0.2.6.261226') })
        if ($windows.Count -gt 0) { break }
    }
    if (!$windows.Count) { throw 'Cannot find the 0.2.6.261226 window' }
    $window = $windows[0]
    try {
        Start-Sleep -Seconds 5
        if ($case -eq 'fresh') { Write-Output "::notice::Updated application responsive with title $($window.MainWindowTitle)" }
        # Some hosted Windows workers do not expose WinUI peers on the service desktop.
        $readings = @()
        try {
            foreach ($reading in (Get-FrameRateControls $window.MainWindowHandle)) {
                if ($reading -is [string]) { Write-Output $reading } else { $readings += $reading }
            }
        } catch {
            Write-Output "::notice::WinUI automation unavailable ($($_.Exception.GetType().Name) at line $($_.InvocationInfo.ScriptLineNumber))"
        }
        $fps = @($readings | Where-Object { $_.Lower -eq 10 -and $_.Upper -eq 240 })
        if ($fps.Count -ge 2) {
            $values = ($fps.Target | Sort-Object) -join ','
            $expected = @{fresh='10,120';high='240,240';saved='30,144'}[$case]
            if ($values -ne $expected) { throw "Wrong $case targets $values, expected $expected" }
            if ($case -eq 'fresh') { Write-Output '::notice::WinUI confirms the two 10-240 NumberBox ranges and target defaults 120 and 10' }
            Write-Output "::notice::Verified $case targets $values on the installed WinUI page"
        } elseif ($readings.Count -ge 3) {
            throw 'The accessible NumberBox controls have unexpected frame rate bounds'
        } else {
            throw "Expected both 10-240 FPS WinUI NumberBox controls, received $($fps.Count)"
        }
        $window.Refresh()
        if ($window.HasExited -or !$window.Responding) { throw 'App stopped responding' }
    } finally {
        if (!$window.HasExited) {
            $null = $window.CloseMainWindow()
            if (!$window.WaitForExit(4000)) { $window.Kill(); $null = $window.WaitForExit(5000) }
        }
    }
}
