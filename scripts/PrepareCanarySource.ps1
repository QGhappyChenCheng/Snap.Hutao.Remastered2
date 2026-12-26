# actions/checkout has already checked out the exact event SHA. Never merge
# other branches, fetch PR heads or write back to the remote from Canary.
$ErrorActionPreference = 'Stop'

if ($env:GITHUB_EVENT_NAME -notin 'push', 'workflow_dispatch' -or $env:GITHUB_REF -cnotmatch '^refs/heads/.+') {
    throw 'Canary requires a branch push or a manual branch run.'
}
if ($env:GITHUB_EVENT_NAME -eq 'push' -and $env:GITHUB_REF -cmatch '^refs/heads/((build|release)(/|$)|dependabot/|dev$)') {
    throw 'This branch has a separate CI workflow.'
}
if ($env:SIGN_REQUESTED -eq 'true' -and ($env:GITHUB_EVENT_NAME -ne 'workflow_dispatch' -or $env:GITHUB_REF -cne 'refs/heads/main')) {
    throw 'Only a manual Canary run on main can request CI signing.'
}

$sha = git rev-parse --verify HEAD
if ($LASTEXITCODE -ne 0 -or $env:GITHUB_SHA -cnotmatch '^[0-9a-f]{40}$' -or $sha -cne $env:GITHUB_SHA) {
    throw 'The checked-out commit does not match the Canary event.'
}

Write-Output "::notice::Verified Canary source $sha"
@"
### Canary · Windows x64 Native AOT

Source commit ``$sha``. The build uses the public source at this commit. Canary artifacts stay in Actions for seven days.

构建使用上方提交的公开源码。测试产物仅在 Actions 中保留七天，正式版与便携版更新源保持不变。
"@ | Out-File -LiteralPath $env:GITHUB_STEP_SUMMARY -Append -Encoding utf8
