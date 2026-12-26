# Non-runnable 128-byte test records. These have no sections or code.
function New-TestRecord([string]$Path, [byte]$Id, [bool]$Library, [bool]$X64 = $true) {
    $data = [byte[]]::new(128)
    $data[0] = 77; $data[1] = 90; $data[60] = 64
    $data[64] = 80; $data[65] = 69
    if ($X64) { $data[68] = 100; $data[69] = 134 }
    if ($Library) { $data[87] = 32 }
    $data[127] = $Id
    [IO.File]::WriteAllBytes($Path, $data)
}
function New-LocalSyncFixture([string]$Root) {
    $prior = Join-Path (Split-Path -Parent $Root) 'Hutao Previous/App/OfflineContentDelivery'
    $source = Join-Path $Root 'Snap.Hutao.Data/Repository/Snap.ContentDelivery'
    New-Item -ItemType Directory -Force -Path $prior,$source | Out-Null
    $exe = 'Snap.Hutao.Remastered.FullTrust.exe'
    $dll = 'Snap.Hutao.Remastered.UnlockerIsland_7.3.0.dll'
    New-TestRecord (Join-Path $prior $exe) 1 $false
    New-TestRecord (Join-Path $source $dll) 2 $true
    New-TestRecord (Join-Path $prior 'Snap.Hutao.Remastered.UnlockerIsland_8.0.dll') 3 $true $false
    New-TestRecord (Join-Path $prior 'Extra.dll') 4 $true
    New-TestRecord (Join-Path $prior 'Snap.Hutao.Remastered.UnlockerIsland_8.1.dll') 5 $true
    $rows = @(
        ((Get-FileHash -LiteralPath (Join-Path $prior $exe)).Hash + '  ' + $exe),
        (('0' * 64) + '  Snap.Hutao.Remastered.UnlockerIsland_8.1.dll')
    )
    [IO.File]::WriteAllLines((Join-Path $prior 'SHA256SUMS.txt'), [string[]]$rows, [Text.Encoding]::ASCII)
}
function Confirm-LocalSyncFixture([string]$Root) {
    $dir = Join-Path $Root 'App/OfflineContentDelivery'
    $manifest = @(Get-Content -LiteralPath (Join-Path $dir 'SHA256SUMS.txt'))
    if ($manifest.Count -ne 2) { throw "Wrong number of synchronized components: $($manifest.Count)" }
    $names = @('Snap.Hutao.Remastered.FullTrust.exe', 'Snap.Hutao.Remastered.UnlockerIsland_7.3.0.dll')
    for ($i=0; $i -lt $names.Count; $i++) {
        $file = Join-Path $dir $names[$i]
        if ([IO.File]::ReadAllBytes($file)[127] -ne ($i + 1)) { throw "Wrong data in $file" }
        if ($manifest -notcontains ((Get-FileHash -LiteralPath $file).Hash + '  ' + $names[$i])) { throw "Incorrect manifest for $file" }
    }
    foreach ($bad in 'Extra.dll', 'Snap.Hutao.Remastered.UnlockerIsland_8.0.dll', 'Snap.Hutao.Remastered.UnlockerIsland_8.1.dll') {
        if (Test-Path -LiteralPath (Join-Path $dir $bad)) { throw "Unexpected file $bad" }
    }
    if (!(Test-Path -LiteralPath (Join-Path $Root 'App/.local-components-checked'))) { throw 'Migration did not finish' }
}
