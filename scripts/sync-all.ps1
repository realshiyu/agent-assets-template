param(
    [ValidateSet("All", "Antigravity", "Codex")]
    [string]$Target = "All",
    [switch]$PullUpstream,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

if ($Target -in @("All", "Antigravity")) {
    & (Join-Path $PSScriptRoot "sync-antigravity.ps1") -PullUpstream:$PullUpstream -DryRun:$DryRun
}

if ($Target -in @("All", "Codex")) {
    # Pull upstream repos only once when Target is All
    $pullForCodex = $PullUpstream -and ($Target -eq "Codex")
    & (Join-Path $PSScriptRoot "sync-codex.ps1") -PullUpstream:$pullForCodex -DryRun:$DryRun
}
