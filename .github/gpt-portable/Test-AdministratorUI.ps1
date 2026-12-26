# Only on an isolated Windows runner. Open the native file dialog with an
# empty file, never a real game, and never interact with an OS consent screen.
using namespace System.Windows.Automation
using namespace System.Security.Principal
param([ValidateSet('Draft','Full','Update','Control')][string]$Mode)
$ErrorActionPreference = 'Stop'
$phase = 'prepare'
trap {
    Write-Output "::error::$Mode $phase at $($_.InvocationInfo.ScriptLineNumber) $($_.Exception.Message -replace '[\r\n]+',' ')"
    exit 1
}
if ($env:GITHUB_ACTIONS -ne 'true' -or !$env:RUNNER_TEMP -or $env:SNAP_HUTAO_PROFILE_ROOT) { throw 'Requires disposable Windows runner' }
if (![WindowsPrincipal]::new([WindowsIdentity]::GetCurrent()).IsInRole([WindowsBuiltInRole]::Administrator)) {
    throw 'This test requires an already elevated Windows runner.'
}
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;

public static class PortablePickerWindow {
    [DllImport("user32.dll")] private static extern IntPtr GetLastActivePopup(IntPtr window);
    [DllImport("user32.dll")] private static extern IntPtr GetWindow(IntPtr window, uint command);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] private static extern int GetClassName(IntPtr window, StringBuilder text, int max);
    public static IntPtr Find(IntPtr owner, uint expectedId) {
        foreach (IntPtr handle in new [] { GetLastActivePopup(owner), GetWindow(owner, 6) }) {
            if (handle == IntPtr.Zero || handle == owner) continue;
            uint pid;
            GetWindowThreadProcessId(handle, out pid);
            if (pid != expectedId) continue;
            var cls = new StringBuilder(80);
            GetClassName(handle, cls, cls.Capacity);
            if (cls.ToString() == "#32770") return handle;
        }
        return IntPtr.Zero;
    }
}
'@
$root = Join-Path $env:RUNNER_TEMP "Hutao $Mode"
$profileRoot = Join-Path $root 'Snap.Hutao.Data'
$exe = Join-Path $root 'App\Snap.Hutao.Remastered.exe'
$launcher = Join-Path $root 'Snap.Hutao.Portable.exe'
$db = Join-Path $profileRoot 'Userdata.db'
$settings = Join-Path $profileRoot 'settings.json'
$elevateKey = 'Snap::Hutao::Application::Elevation::AutoRestartAsAdmin'
$countKey = 'Snap::Hutao::Application::LaunchTimes'
$version = if ($Mode -eq 'Control') { '0.2.7.261226' } else { '0.2.8.261226' }
if ((Get-Item $exe).VersionInfo.ProductVersion -ne $version) { throw 'Unexpected release' }
if (!(Test-Path "$profileRoot\marker.txt")) { throw 'Missing test marker' }
if ($Mode -ne 'Update' -and ((Test-Path $db) -or (Test-Path $settings))) { throw 'Existing application data on clean run' }
$game = if ($Mode -eq 'Full') { 'GenshinImpact.exe' } else { 'YuanShen.exe' }
$sample = Join-Path $env:RUNNER_TEMP "Game Path 测试 $Mode\$game"

function Start-TestApp([bool]$Direct) {
    if ($Direct) {
        # As after ShellExecute, no launcher-provided environment is inherited.
        $null = Start-Process $exe -WorkingDirectory "$root\App" -PassThru
    } else {
        $stub = Start-Process $launcher -WorkingDirectory $root -ArgumentList '--skip-update-check' -PassThru
        if (!$stub.WaitForExit(60000) -or $stub.ExitCode -ne 0) { throw 'Portable launch failed' }
    }
    for ($n = 0; $n -lt 60; $n++) {
        Start-Sleep 1
        $app = Get-Process -Name Snap.Hutao.Remastered -ErrorAction SilentlyContinue |
            Where-Object { $_.Path -eq $exe -and $_.Responding -and $_.MainWindowHandle -and $_.MainWindowTitle.Contains($version) } |
            Select-Object -First 1
        if ($app -and (Test-Path $db) -and (Test-Path $settings)) {
            Start-Sleep 5
            return $app
        }
    }
    throw 'No responsive application with the expected profile'
}

function Close-TestApp($App) {
    if (!$App.HasExited -and $App.Path -eq $exe) {
        $null = $App.CloseMainWindow()
        if (!$App.WaitForExit(6000)) { $App.Kill(); $null = $App.WaitForExit(5000) }
    }
}
function Find-ById($Parent, [string]$Id) {
    return $Parent.FindFirst([TreeScope]::Descendants,[PropertyCondition]::new([AutomationElement]::AutomationIdProperty,$Id))
}
function Get-ScreenItems($Parent) {
    return $Parent.FindAll([TreeScope]::Descendants, [Condition]::TrueCondition)
}
function Invoke-Item($Element) {
    $action = $null
    if ($Element.TryGetCurrentPattern([InvokePattern]::Pattern, [ref]$action)) { $action.Invoke(); return }
    if ($Element.TryGetCurrentPattern([SelectionItemPattern]::Pattern, [ref]$action)) { $action.Select(); return }
    throw "Not selectable: $($Element.Current.ClassName) $($Element.Current.Name)"
}
function Open-Section($Screen, [string[]]$Names) {
    for ($k = 0; $k -lt 15; $k++) {
        $labels = @()
        foreach ($item in (Get-ScreenItems $Screen)) {
            if ($item.Current.ClassName -notmatch 'NavigationViewItem|ListViewItem') { continue }
            $name = $item.Current.Name
            $labels += $name
            if ($name -in $Names) {
                Invoke-Item $item
                Start-Sleep 2
                return
            }
        }
        Start-Sleep 1
    }
    throw "Cannot find $($Names[0]) among $($labels -join ' / ')"
}
function Open-LauncherPage($Screen) {
    Open-Section $Screen @('Game Launcher','Launch Game','启动游戏','啟動遊戲')
}
function Get-AdminToggle($Screen) {
    Open-Section $Screen @('Settings','设置','設定','設置')
    $titles = @('Auto Restart as Admin','启动时自动以管理员权限重启','啟動時自動以管理員權限重啟')
    $restarts = @('Restart with Administrator Mode','以管理员身份重启','以管理員身份重啟')
    for ($k=0; $k -lt 12; $k++) {
        $state = $null
        $toggle = $null
        $labels = @()
        foreach ($node in (Get-ScreenItems $Screen)) {
            $name = $node.Current.Name
            if ($name -in $restarts -and $node.Current.ClassName -like '*Button*') {
                $state = !$node.Current.IsEnabled
            }
            if ($name -match 'Admin|管理員|管理员') { $labels += "$($node.Current.ClassName) $name" }
            if ($name -notin $titles) { continue }
            $parent = $node
            for ($level=0; $level -lt 4 -and $parent; $level++) {
                $pattern = $null
                if ($parent.TryGetCurrentPattern([TogglePattern]::Pattern,[ref]$pattern)) { $toggle = $parent; break }
                $toggle = $parent.FindFirst([TreeScope]::Descendants, [PropertyCondition]::new([AutomationElement]::IsTogglePatternAvailableProperty,$true))
                if ($toggle) { break }
                $parent = [TreeWalker]::ControlViewWalker.GetParent($parent)
            }
        }
        if ($toggle -and $state) { return $toggle }
        Start-Sleep 1
    }
    throw "Missing admin toggle or the app is not elevated. $($labels -join ' / ')"
}
function Confirm-AdminToggle($Toggle, [bool]$Expected) {
    $action = $Toggle.GetCurrentPattern([TogglePattern]::Pattern)
    if (($action.Current.ToggleState -eq [ToggleState]::On) -ne $Expected) { throw "Unexpected admin switch. Expected $Expected" }
}
function Confirm-SavedPreference([bool]$Expected) {
    $json = Get-Content $settings -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($json.$elevateKey -isnot [bool] -or $json.$elevateKey -ne $Expected) { throw "Expected saved admin preference $Expected" }
}
function Choose-GamePath($Screen, $App) {
    $picker = $null
    for ($n=0; $n -lt 15; $n++) {
        $picker = Find-ById $Screen 'GamePathPicker'
        if (!$picker -and $Mode -eq 'Control') {
            foreach ($node in (Get-ScreenItems $Screen)) {
                if ($node.Current.Name -in 'Game Path','游戏路径','遊戲路徑') {
                    $card = $node
                    for ($k=0; $k -lt 4 -and $card; $k++) {
                        if ($card.GetCurrentPropertyValue([AutomationElement]::IsInvokePatternAvailableProperty)) {
                            $picker = $card
                            break
                        }
                        $card = [TreeWalker]::ControlViewWalker.GetParent($card)
                    }
                }
                if ($picker) { break }
            }
        }
        if ($picker -and $picker.Current.IsEnabled) { break }
        Start-Sleep 1
    }
    if (!$picker -or !$picker.Current.IsEnabled) {
        $details = foreach ($node in (Get-ScreenItems $Screen)) {
            if ($node.Current.Name -match 'Path|game|游戏|路徑|路径') { "$($node.Current.ClassName) $($node.Current.Name)" }
        }
        throw "Game path picker not available. $(($details | Select-Object -First 12) -join ' / ')"
    }
    Write-Output "::notice::$Mode ready to open the file dialog from $($picker.Current.ClassName) $($picker.Current.Name)"
    $invoke = $picker.GetCurrentPattern([InvokePattern]::Pattern)
    # Dispatch from a separate runspace, because a modal file picker may block Invoke().
    $worker = [powershell]::Create()
    $null = $worker.AddScript('param($item) $item.Invoke()').AddArgument($invoke)
    $pending = $worker.BeginInvoke()
    try {
        $dialog = $null
        $owner = [IntPtr]$Screen.Current.NativeWindowHandle
        for ($n=0; $n -lt 35; $n++) {
            $handle = [PortablePickerWindow]::Find($owner, $App.Id)
            if ($handle -ne [IntPtr]::Zero) {
                $dialog = [AutomationElement]::FromHandle($handle)
                break
            }
            if ($App.HasExited) { throw 'Portable app closed while opening file dialog' }
            if ($worker.HadErrors) { throw $worker.Streams.Error[0] }
            Start-Sleep -Milliseconds 500
        }
        if (!$dialog -or $dialog.Current.ProcessId -ne $App.Id) { throw 'File dialog did not open in the portable process' }
        Start-Sleep 1
        Write-Output "::notice::$Mode opened the native picker in the portable process"
        $value = $null
        $details = @()
        foreach ($node in (Get-ScreenItems $dialog)) {
            $id = $node.Current.AutomationId
            $name = $node.Current.Name
            if ($node.Current.ControlType -in [ControlType]::ComboBox,[ControlType]::Edit) {
                $details += "$($node.Current.ClassName) $id $name"
                if ($id -eq '1148' -or $name -match 'File name|文件名|檔案名稱') {
                    $pattern = $null
                    if ($node.TryGetCurrentPattern([ValuePattern]::Pattern, [ref]$pattern) -and !$pattern.Current.IsReadOnly) {
                        $value = $pattern
                        if ($node.Current.ControlType -eq [ControlType]::Edit) { break }
                    }
                }
            }
        }
        if (!$value) { throw "No filename input on the native file picker. $($details -join ' / ')" }
        $null = New-Item -ItemType Directory -Path (Split-Path -Parent $sample) -Force
        [IO.File]::WriteAllBytes($sample,[byte[]]@())
        $value.SetValue($sample)
        Start-Sleep -Milliseconds 400
        if ($value.Current.Value -ne $sample) { throw 'Filename input did not take the test path' }
        $ok = Find-ById $dialog '1'
        if (!$ok -or !$ok.Current.IsEnabled) { throw 'Cannot confirm file selection' }
        Invoke-Item $ok
        if (!$pending.AsyncWaitHandle.WaitOne(12000)) { throw 'File picker did not close' }
        $null = $worker.EndInvoke($pending)
        if ($worker.HadErrors) { throw $worker.Streams.Error[0] }
    } finally {
        if ($pending.IsCompleted) { $worker.Dispose() }
    }
}
function Confirm-GamePath {
    python "$PSScriptRoot/Test-SavedGamePath.py" $Mode
    if ($LASTEXITCODE) { throw 'Selected game path was not saved in the portable database' }
}

$phase='first window'
$window = Start-TestApp $false
try {
    $screen = [AutomationElement]::FromHandle($window.MainWindowHandle)
    if ($Mode -ne 'Update') {
        $phase='launcher page'
        Open-LauncherPage $screen
        $phase='choose file'
        Choose-GamePath $screen $window
        Start-Sleep 3
        Confirm-GamePath
        Write-Output "::notice::$Mode first window saved $game from a Unicode path via the Windows file dialog"
    }
    $phase='admin preference'
    $enabled = $Mode -in 'Draft','Full'
    $admin = Get-AdminToggle $screen
    Confirm-AdminToggle $admin $enabled
    Confirm-SavedPreference $enabled
    Write-Output "::notice::$Mode detected elevated app and admin switch $enabled before user changes"
    if ($enabled) {
        $admin.GetCurrentPattern([TogglePattern]::Pattern).Toggle()
        Start-Sleep 1
        Confirm-AdminToggle $admin $false
        Confirm-SavedPreference $false
        Write-Output "::notice::$Mode saved opt-out in the portable profile"
    }
} finally {
    Close-TestApp $window
}

if ($Mode -notin 'Control','Update') {
    $phase='profile recovery'
    $before = (Get-Content $settings -Raw -Encoding UTF8 | ConvertFrom-Json).$countKey
    if (!$before) { throw 'Missing launch count' }
    $window = Start-TestApp $true
    try {
        $screen = [AutomationElement]::FromHandle($window.MainWindowHandle)
        $after = (Get-Content $settings -Raw -Encoding UTF8 | ConvertFrom-Json).$countKey
        if ($after -ne ([int]$before + 1)) { throw 'Direct launch did not use the same settings file' }
        Open-LauncherPage $screen
        Start-Sleep 2
        if (Find-ById $screen 'GamePathPicker') { throw 'Path was lost after relaunch' }
        if (!(Find-ById $screen 'FrameRateTab')) {
            $tab = Get-ScreenItems $screen | Where-Object { $_.Current.Name -in 'Frame rate','帧率解锁','幀率解鎖' } | Select-Object -First 1
            if (!$tab) { throw 'Saved path was not loaded in the launcher page' }
        }
        Confirm-GamePath
        $phase='opt-out reload'
        $admin = Get-AdminToggle $screen
        Confirm-AdminToggle $admin $false
        Confirm-SavedPreference $false
        $admin.GetCurrentPattern([TogglePattern]::Pattern).Toggle()
        Start-Sleep 1
        Confirm-AdminToggle $admin $true
        Confirm-SavedPreference $true
        Write-Output "::notice::$Mode preserved the game path and opt-out without the launcher environment and allowed re-enabling admin"
    } finally {
        Close-TestApp $window
    }
    # Separate the UI profiles for the following frame-rate tests.
    Move-Item -LiteralPath $profileRoot -Destination (Join-Path $env:RUNNER_TEMP "Admin profile $Mode")
    $null = New-Item -ItemType Directory -Path $profileRoot
    Set-Content -LiteralPath "$profileRoot\marker.txt" -Value 'disposable' -Encoding ascii
}
