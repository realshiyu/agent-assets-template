param(
    [switch]$PullUpstream,
    [switch]$DryRun,
    [string]$PluginName = "personal-assets",
    [string]$ReposDir = (Join-Path $env:USERPROFILE ".gemini\config\repos")
)

$ErrorActionPreference = "Stop"
$AssetsRoot = Split-Path -Parent $PSScriptRoot
$PluginsDir = Join-Path $env:USERPROFILE ".gemini\config\plugins"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Read-Utf8([string]$Path) {
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

function Write-Utf8([string]$Path, [string]$Content) {
    if ($DryRun) {
        Write-Host "[DryRun] Write $Path"
        return
    }
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Content, $Utf8NoBom)
}

function Sync-Directory([string]$Source, [string]$Destination) {
    if ($DryRun) {
        Write-Host "[DryRun] Sync dir $Source -> $Destination"
        return
    }
    $parent = Split-Path -Parent $Destination
    if ($parent -and -not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    if (Test-Path $Destination) {
        Remove-Item -Recurse -Force $Destination
    }
    Copy-Item -Recurse -Force $Source $Destination
}

function Ensure-Repo($Repo) {
    $repoPath = Join-Path $ReposDir $Repo.name
    if (-not (Test-Path (Join-Path $repoPath ".git"))) {
        if ($DryRun) {
            Write-Host "[DryRun] git clone $($Repo.repoUrl) $repoPath"
            return $repoPath
        }
        if (-not (Test-Path $ReposDir)) {
            New-Item -ItemType Directory -Path $ReposDir -Force | Out-Null
        }
        Write-Host "Cloning $($Repo.repoUrl) -> $repoPath"
        git clone $Repo.repoUrl $repoPath | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "git clone failed for $($Repo.name)" }
    } elseif ($PullUpstream) {
        if ($DryRun) {
            Write-Host "[DryRun] git -C $repoPath pull --ff-only"
        } else {
            Write-Host "Pulling $($Repo.name)..."
            git -C $repoPath pull --ff-only | Out-Host
            if ($LASTEXITCODE -ne 0) { throw "git pull failed for $($Repo.name)" }
        }
    }
    return $repoPath
}

Write-Host "=== Syncing assets to Antigravity ($PluginsDir) ==="

# 1. Sync personal bundle -> local Antigravity plugin
$personalPlugin = Join-Path $PluginsDir $PluginName
$personalManifest = [ordered]@{
    name        = $PluginName
    displayName = "Personal Agent Assets"
    version     = "1.0.0"
    description = "Personal rules, memory recall skill, custom skills, and MCP servers managed from a single Git SSOT."
} | ConvertTo-Json -Depth 5
Write-Utf8 (Join-Path $personalPlugin "plugin.json") ($personalManifest + "`n")

$mcpPath = Join-Path $AssetsRoot "mcp\servers.json"
if (Test-Path $mcpPath) {
    $mcpContent = Read-Utf8 $mcpPath
    Write-Utf8 (Join-Path $personalPlugin "mcp_config.json") $mcpContent
}

$syncedRules = @()
$agentsMdPath = Join-Path $AssetsRoot "rules\AGENTS.md"
if (Test-Path $agentsMdPath) {
    $agentsMd = Read-Utf8 $agentsMdPath
    $ruleContent = "---`ntrigger: always_on`n---`n`n" + $agentsMd.TrimStart([char]0xFEFF)
    Write-Utf8 (Join-Path $personalPlugin "rules\global-rules.md") $ruleContent
    $syncedRules += "rules/global-rules.md"
}

$memoryCorePath = Join-Path $AssetsRoot "rules\memory-core.md"
if (Test-Path $memoryCorePath) {
    $memoryCoreMd = Read-Utf8 $memoryCorePath
    $memoryRuleContent = "---`ntrigger: always_on`n---`n`n" + $memoryCoreMd.TrimStart([char]0xFEFF)
    Write-Utf8 (Join-Path $personalPlugin "rules\memory-core.md") $memoryRuleContent
    $syncedRules += "rules/memory-core.md"
}

$customSrcRoot = Join-Path $AssetsRoot "skills\custom"
$customDstRoot = Join-Path $personalPlugin "skills"
$expectedCustom = @()
if (Test-Path $customSrcRoot) {
    Get-ChildItem -Path $customSrcRoot -Directory | ForEach-Object {
        $expectedCustom += $_.Name
        Sync-Directory $_.FullName (Join-Path $customDstRoot $_.Name)
    }
}
if ((Test-Path $customDstRoot) -and -not $DryRun) {
    Get-ChildItem -Path $customDstRoot -Directory | Where-Object { $_.Name -notin $expectedCustom } | ForEach-Object {
        Remove-Item -Recurse -Force $_.FullName
    }
}
Write-Host "Synced ${PluginName}: $($syncedRules -join ', '), mcp_config.json, $($expectedCustom.Count) custom skill(s)"

# 2. Sync upstream GitHub repos -> standalone plugins (physical copies; avoids Windows junction discovery gaps)
$upstreamPath = Join-Path $AssetsRoot "skills\upstream.json"
if (Test-Path $upstreamPath) {
    $upstream = (Read-Utf8 $upstreamPath) | ConvertFrom-Json
    foreach ($repo in @($upstream.repos)) {
        if (-not $repo) { continue }
        $repoPath = Ensure-Repo $repo
        $pluginDir = Join-Path $PluginsDir $repo.name
        $skillsDst = Join-Path $pluginDir "skills"

        $version = "1.0.0"
        if ($repo.upstreamManifest) {
            $upManifestPath = Join-Path $repoPath $repo.upstreamManifest
            if (Test-Path $upManifestPath) {
                $upData = (Read-Utf8 $upManifestPath) | ConvertFrom-Json
                if ($upData.version) { $version = $upData.version }
            }
        }

        $manifestObj = [ordered]@{
            name        = $repo.name
            displayName = $repo.displayName
            version     = $version
            description = $repo.description
            author      = $repo.author
            homepage    = $repo.homepage
            repository  = $repo.repository
        }
        Write-Utf8 (Join-Path $pluginDir "plugin.json") (($manifestObj | ConvertTo-Json -Depth 5) + "`n")

        $skillsSearchRoot = Join-Path $repoPath $repo.skillsRoot
        if (-not (Test-Path $skillsSearchRoot)) {
            if ($DryRun) {
                Write-Host "[DryRun] Would sync $($repo.skills.Count) skills from $skillsSearchRoot -> $skillsDst"
                continue
            }
            throw "Skills root not found: $skillsSearchRoot"
        }

        $skillMap = @{}
        Get-ChildItem -Path $skillsSearchRoot -Filter "SKILL.md" -Recurse | ForEach-Object {
            $skillMap[$_.Directory.Name] = $_.Directory.FullName
        }

        foreach ($skillName in $repo.skills) {
            if (-not $skillMap.ContainsKey($skillName)) {
                Write-Warning "Skill '$skillName' not found in $($repo.name); skipped."
                continue
            }
            Sync-Directory $skillMap[$skillName] (Join-Path $skillsDst $skillName)
        }
        $newSkills = @($skillMap.Keys | Where-Object { $_ -notin $repo.skills } | Sort-Object)
        if ($newSkills.Count -gt 0) {
            Write-Host "Upstream new skills in $($repo.name) (not in upstream.json): $($newSkills -join ', ')"
        }
        Write-Host "Synced plugin $($repo.name) (v$version): $($repo.skills.Count) skill(s)"
    }
}

Write-Host "Antigravity sync complete."
