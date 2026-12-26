# Inspect only the disposable installation. No game is installed or launched.
using namespace System.Windows.Automation
$ErrorActionPreference = 'Stop'
$root = Join-Path $env:RUNNER_TEMP 'Hutao Update'
trap { Write-Output "::error::$($_.Exception.Message -replace '[\r\n]+', ' ')"; exit 1 }

function Select-SettingsItem($Parent, [string[]]$Names, [string]$ClassPattern) {
    for ($attempt = 0; $attempt -lt 15; $attempt++) {
        foreach ($label in $Names) {
            $condition = [PropertyCondition]::new([AutomationElement]::NameProperty, $label)
            $matchesFound = $Parent.FindAll([TreeScope]::Descendants, $condition)
            foreach ($entry in $matchesFound) {
                $item = $entry
                for ($level = 0; $level -lt 4 -and $null -ne $item; $level++) {
                    if ($item.Current.ClassName -match $ClassPattern -and $item.Current.IsEnabled) {
                        $action = $null
                        if ($item.TryGetCurrentPattern([InvokePattern]::Pattern, [ref]$action)) {
                            $action.Invoke()
                            return $true
                        }
                        if ($item.TryGetCurrentPattern([SelectionItemPattern]::Pattern, [ref]$action)) {
                            $action.Select()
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
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $screen = [AutomationElement]::FromHandle($Handle)
    if (!(Select-SettingsItem $screen @('Game Launcher', '启动游戏', '啟動遊戲') 'NavigationViewItem')) {
        Write-Output '::notice::Game Launcher navigation item is not accessible through UI Automation on this desktop'
        return
    }
    if (!(Select-SettingsItem $screen @('Injection Options','注入选项','注入選項') 'Pivot.*Item|TabItem')) {
        Write-Output '::notice::The launch options tab is not accessible through UI Automation on this desktop'
        return
    }
    Start-Sleep -Seconds 3
    $boxes = $screen.FindAll([TreeScope]::Descendants, [PropertyCondition]::new([AutomationElement]::ClassNameProperty, 'NumberBox'))
    foreach ($box in $boxes) {
        $pattern = $null
        if ($box.TryGetCurrentPattern([RangeValuePattern]::Pattern, [ref]$pattern)) {
            $range = $pattern.Current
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
        Write-Output "::notice::WinUI automation unavailable ($($_.Exception.GetType().Name))"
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
