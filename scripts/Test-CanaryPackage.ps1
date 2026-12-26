[CmdletBinding()]
param(
    [Parameter(Mandatory)][version]$Version,
    [switch]$Signed
)
$ErrorActionPreference = 'Stop'

$path = "src/output/Snap.Hutao.Remastered.Canary-$Version.msix"
$package = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $path).Path)
try {
    $reader = [IO.StreamReader]::new($package.GetEntry('AppxManifest.xml').Open())
    try { $identity = ([xml]$reader.ReadToEnd()).Package.Identity }
    finally { $reader.Dispose() }

    if ($identity.Name -ne '52127695-c6a7-406e-916a-693b905e8ba7' -or
        $identity.Publisher -ne 'CN=SnapHutaoRemasteringProject CI' -or
        $identity.ProcessorArchitecture -ne 'x64' -or $identity.Version -ne $Version.ToString()) {
        throw "Unexpected Canary identity, publisher, architecture or version ($($identity.Name), $($identity.Version))"
    }
    if ([bool]$package.GetEntry('AppxSignature.p7x') -ne $Signed.IsPresent) {
        throw 'MSIX signature presence differs from the requested signing mode.'
    }
    foreach ($file in 'Snap.Hutao.Remastered.exe', 'resources.pri') {
        if ($package.GetEntry($file).Length -le 0) { throw "Missing Canary payload file $file" }
    }
    if ($package.Entries.FullName -match '(^|/)Snap\.Hutao\.Remastered\.pdb$|\.(pfx|p12)$') {
        throw 'The package includes a signing key or application symbols.'
    }
} finally {
    $package.Dispose()
}
if ((Get-Item -LiteralPath 'artifacts/nativeaot-symbols/Snap.Hutao.Remastered.pdb').Length -le 0) {
    throw 'Missing separate Native AOT symbols.'
}
$hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
$mode = if ($Signed) { 'CI signed / CI 测试签名' } else { 'Unsigned, for inspection only / 未签名，仅供检查' }
Write-Output "::notice::Verified Canary MSIX $Version ($mode) SHA256 $hash"
@"
- MSIX ``$Version`` · $mode
- SHA-256 ``$hash``
"@ | Out-File -LiteralPath $env:GITHUB_STEP_SUMMARY -Append -Encoding utf8
