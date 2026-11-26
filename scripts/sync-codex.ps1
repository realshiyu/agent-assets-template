param(
    [switch]$PullUpstream,
    [switch]$DryRun,
    [string]$ReposDir = (Join-Path $env:USERPROFILE ".gemini\config\repos")
)

$ErrorActionPreference = "Stop"
$AssetsRoot = Split-Path -Parent $PSScriptRoot
$CodexDir = Join-Path $env:USERPROFILE ".codex"
$CodexSkillsDir = Join-Path $CodexDir "skills"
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

Write-Host "=== Syncing assets to Codex ($CodexDir) ==="

# 1. Sync rules/AGENTS.md (+ optional rules/memory-core.md) -> ~/.codex/AGENTS.md
$agentsMd = (Read-Utf8 (Join-Path $AssetsRoot "rules\AGENTS.md")).TrimStart([char]0xFEFF).TrimEnd()
$memoryCorePath = Join-Path $AssetsRoot "rules\memory-core.md"
if (Test-Path $memoryCorePath) {
    $memoryCoreMd = (Read-Utf8 $memoryCorePath).TrimStart([char]0xFEFF).Trim()
    $combinedAgentsMd = $agentsMd + "`n`n---`n`n" + $memoryCoreMd + "`n"
} else {
    $combinedAgentsMd = $agentsMd + "`n"
}
Write-Utf8 (Join-Path $CodexDir "AGENTS.md") $combinedAgentsMd

# 2. Sync custom skills -> ~/.codex/skills/<name> (preserves .system and unmanaged skills)
$customSrcRoot = Join-Path $AssetsRoot "skills\custom"
$customCount = 0
if (Test-Path $customSrcRoot) {
    Get-ChildItem -Path $customSrcRoot -Directory | ForEach-Object {
        Sync-Directory $_.FullName (Join-Path $CodexSkillsDir $_.Name)
        $customCount++
    }
}

# 3. Sync upstream GitHub skills -> ~/.codex/skills/<name>
$upstreamCount = 0
$upstreamPath = Join-Path $AssetsRoot "skills\upstream.json"
if (Test-Path $upstreamPath) {
    $upstream = (Read-Utf8 $upstreamPath) | ConvertFrom-Json
    foreach ($repo in @($upstream.repos)) {
        if (-not $repo) { continue }
        $repoPath = Ensure-Repo $repo
        $skillsSearchRoot = Join-Path $repoPath $repo.skillsRoot
        if (-not (Test-Path $skillsSearchRoot)) {
            if ($DryRun) {
                Write-Host "[DryRun] Would sync $($repo.skills.Count) skills from $skillsSearchRoot -> $CodexSkillsDir"
                $upstreamCount += $repo.skills.Count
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
            Sync-Directory $skillMap[$skillName] (Join-Path $CodexSkillsDir $skillName)
            $upstreamCount++
        }
    }
}
Write-Host "Synced Codex: AGENTS.md, $customCount custom skill(s), $upstreamCount upstream skill(s)"

# 4. Non-destructive check for MCP servers in ~/.codex/config.toml
$codexConfig = Join-Path $CodexDir "config.toml"
$mcpPath = Join-Path $AssetsRoot "mcp\servers.json"
if (Test-Path $mcpPath) {
    $mcpData = (Read-Utf8 $mcpPath) | ConvertFrom-Json
    $mcpProps = @($mcpData.mcpServers.PSObject.Properties)
    if ($mcpProps.Count -gt 0) {
        $tomlText = if (Test-Path $codexConfig) { Read-Utf8 $codexConfig } else { "" }

        foreach ($prop in $mcpProps) {
            $srvName = $prop.Name
            $srv = $prop.Value
            $pattern = "(?m)^\s*\[mcp_servers\.$([regex]::Escape($srvName))\]\s*$"
            if ($tomlText -notmatch $pattern) {
                Write-Warning "MCP '$srvName' is not configured in $codexConfig. Add this block manually if needed:"
                Write-Host "[mcp_servers.$srvName]"
                if ($srv.command) {
                    Write-Host "command = '$($srv.command)'"
                    if ($srv.args) {
                        $argsFormatted = ($srv.args | ForEach-Object { "`"$_`"" }) -join ", "
                        Write-Host "args = [$argsFormatted]"
                    }
                } elseif ($srv.url) {
                    Write-Host "url = '$($srv.url)'"
                }
            } else {
                Write-Host "Verified MCP '$srvName' present in $codexConfig"
            }
        }
    }
}

Write-Host "Codex sync complete."
