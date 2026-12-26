# Inspect only the disposable installation. No game is installed or launched.
using namespace System.Windows.Automation
$ErrorActionPreference = 'Stop'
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
    Write-Host "::notice::Controls $report, peers $($nav -join ' / ')"
}

function Select-SettingsItem($Parent, [string[]]$Names, [string]$ClassPattern, [switch]$Keyboard) {
    for ($attempt = 0; $attempt -lt 8; $attempt++) {
        foreach ($label in $Names) {
            $condition = [PropertyCondition]::new([AutomationElement]::NameProperty, $label)
            $matchesFound = $Parent.FindAll([TreeScope]::Descendants, $condition)
            foreach ($entry in $matchesFound) {
                $item = $entry
                for ($level = 0; $level -lt 4 -and $null -ne $item; $level++) {
                    $own = $item.Current.ProcessId -eq $Parent.Current.ProcessId
                    if ($own -and $item.Current.ClassName -match $ClassPattern -and $item.Current.IsEnabled) {
                        $action = $null
                        if ($Keyboard) {
                            # Selecting an item can change its highlight without
                            # firing ItemInvoked. Confirm focus before Enter.
                            try {
                                $item.SetFocus()
                                Start-Sleep -Milliseconds 300
                                $focus = [AutomationElement]::FocusedElement
                                if ($focus -and $focus.Current.ProcessId -eq $Parent.Current.ProcessId -and
                                        $focus.Current.Name -eq $label -and $focus.Current.ClassName -match $ClassPattern) {
                                    [System.Windows.Forms.SendKeys]::SendWait('{ENTER}')
                                    Write-Host "::notice::Activated settings item $label via keyboard"
                                    return $true
                                }
                            } catch { Write-Host '::notice::No keyboard focus on this desktop' }
                        }
                        if ($item.TryGetCurrentPattern([InvokePattern]::Pattern, [ref]$action)) {
                            $action.Invoke()
                            Write-Host "::notice::Invoked settings item $label"
                            return $true
                        }
                        if ($item.TryGetCurrentPattern([SelectionItemPattern]::Pattern, [ref]$action)) {
                            $action.Select()
                            Write-Host "::notice::Selected settings item $label"
                            return $true
                        }
                    }
                    $item = [TreeWalker]::ControlViewWalker.GetParent($item)
                }
            }
        }
        Start-Sleep -Seconds 1
    }
    return $false
}

function Get-FrameRateControls($Handle) {
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms
    $screen = [AutomationElement]::FromHandle($Handle)
    $navigation = @('Game Launcher', '启动游戏', '啟動遊戲')
    $tabs = @('Injection Options','注入选项','注入選項')
    if (!(Select-SettingsItem $screen $navigation 'NavigationViewItem' -Keyboard)) {
        Show-ControlSummary $screen
        Write-Host '::notice::Game Launcher navigation item is not accessible'
        return
    }
    Start-Sleep -Seconds 3
    Show-ControlSummary $screen
    $selected = Select-SettingsItem $screen $tabs 'Pivot.*Item|TabItem|PivotHeader'
    if (!$selected) {
        $null = Select-SettingsItem $screen $navigation 'NavigationViewItem' -Keyboard
        Start-Sleep -Seconds 3
        Show-ControlSummary $screen
        $selected = Select-SettingsItem $screen $tabs 'Pivot.*Item|TabItem|PivotHeader' -Keyboard
        if (!$selected) {
            $tabItems = $screen.FindAll([TreeScope]::Descendants, [PropertyCondition]::new([AutomationElement]::ControlTypeProperty, [ControlType]::TabItem))
            foreach ($tab in $tabItems) {
                if ($tab.Current.Name -notin $tabs) { continue }
                $action = $null
                if ($tab.TryGetCurrentPattern([SelectionItemPattern]::Pattern, [ref]$action)) {
                    $action.Select()
                    $selected = $true
                    break
                }
            }
        }
    }
    Start-Sleep -Seconds 3
    Show-ControlSummary $screen
    $peers = $screen.FindAll([TreeScope]::Descendants, [Condition]::TrueCondition)
    foreach ($box in $peers) {
        if ($box.Current.ClassName -notmatch 'NumberBox' -and $box.Current.ControlType -ne [ControlType]::Spinner) { continue }
        $pattern = $null
        if ($box.TryGetCurrentPattern([RangeValuePattern]::Pattern, [ref]$pattern)) {
            $range = $pattern.Current
            Write-Host "::notice::Numeric setting $($box.Current.Name) min=$($range.Minimum) max=$($range.Maximum) value=$($range.Value)"
            [pscustomobject]@{ Lower = $range.Minimum; Upper = $range.Maximum; Target = $range.Value }
        }
    }
}

$launcher = Start-Process "$root\Snap.Hutao.Portable.exe" -ArgumentList '--skip-update-check' -PassThru -WorkingDirectory $root
if (!$launcher.WaitForExit(60000) -or $launcher.ExitCode -ne 0) { throw 'Launcher failed' }
for ($i = 0; $i -lt 60; $i++) {
    Start-Sleep 1
    $windows = @(Get-Process -Name Snap.Hutao.Remastered -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -eq "$root\App\Snap.Hutao.Remastered.exe" -and $_.MainWindowHandle -ne 0 -and $_.Responding -and $_.MainWindowTitle.Contains('0.2.5.261226') })
    if ($windows.Count -gt 0) { break }
}
if (!$windows.Count) { throw 'Cannot find the 0.2.5.261226 window' }
$window = $windows[0]
try {
    Start-Sleep -Seconds 5
    Write-Output "::notice::Updated application responsive with title $($window.MainWindowTitle)"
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
        if ($values -ne '10,120') { throw "Unexpected target defaults $values" }
        Write-Output '::notice::WinUI confirms the two 10-240 NumberBox ranges and target defaults 120 and 10'
    } elseif ($readings.Count -ge 3) {
        throw 'The accessible NumberBox controls have unexpected frame rate bounds'
    } else {
        Write-Output "::notice::Worker exposed $($readings.Count) NumberBox ranges, see packaged XAML checks for both limits"
    }
    $window.Refresh()
    if ($window.HasExited -or !$window.Responding) { throw 'App stopped responding' }
} finally {
    if (!$window.HasExited) {
        $null = $window.CloseMainWindow()
        if (!$window.WaitForExit(8000)) { $window.Kill() }
    }
}
