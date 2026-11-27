param(
    [int]$CoreRuleMaxBytes = 24000,
    [int]$CoreRuleWarnBytes = 18000,
    [int]$CoreRuleWarnLines = 200,
    [int]$TopicWarnBytes = 10240,
    [switch]$FailOnError
)

$ErrorActionPreference = "Stop"
$AssetsRoot = Split-Path -Parent $PSScriptRoot
$RulesDir = Join-Path $AssetsRoot "rules"
$MemoryDir = Join-Path $AssetsRoot "memory"
$TopicsDir = Join-Path $MemoryDir "topics"
$LogsDir = Join-Path $MemoryDir "logs"

$errors = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]

function Read-Utf8([string]$Path) {
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

function Strip-CodeBlocks([string]$Content) {
    $noFenced = [regex]::Replace($Content, '(?s)```.*?```', '')
    return [regex]::Replace($noFenced, '`[^`\r\n]+`', '')
}

function Get-RelativeLinks([string]$Content) {
    $cleaned = Strip-CodeBlocks $Content
    $links = New-Object System.Collections.Generic.List[string]
    $linkMatches = [regex]::Matches($cleaned, '\[[^\]]+\]\(([^)]+)\)')
    foreach ($m in $linkMatches) {
        $rawTarget = $m.Groups[1].Value.Trim()
        if (-not $rawTarget) { continue }
        # Strip optional markdown link title
        if ($rawTarget -match '^([^\s]+)\s+"[^"]*"$') {
            $rawTarget = $Matches[1]
        }
        $rawTarget = $rawTarget.Trim('<', '>')
        if ($rawTarget -match '^(?i)(https?://|file://|mailto:|sidecar://|customization://)') { continue }
        if ($rawTarget.StartsWith('#')) { continue }
        $hashIdx = $rawTarget.IndexOf('#')
        $pathPart = if ($hashIdx -ge 0) { $rawTarget.Substring(0, $hashIdx) } else { $rawTarget }
        $pathPart = $pathPart.Trim()
        if ($pathPart) {
            $links.Add($pathPart)
        }
    }
    return $links
}

Write-Host "=== Memory Health Check ($AssetsRoot) ==="

# 1. Injected Context Budget
$ruleTargets = @(
    @{ Name = "rules/AGENTS.md"; Path = (Join-Path $RulesDir "AGENTS.md"); IsCoreMemory = $false },
    @{ Name = "rules/memory-core.md"; Path = (Join-Path $RulesDir "memory-core.md"); IsCoreMemory = $true }
)

foreach ($rt in $ruleTargets) {
    if (-not (Test-Path $rt.Path)) {
        $warnings.Add("Missing rule file: $($rt.Name)")
        continue
    }
    $bytes = [System.IO.File]::ReadAllBytes($rt.Path).Length
    $lines = ([System.IO.File]::ReadAllLines($rt.Path, [System.Text.Encoding]::UTF8)).Length
    Write-Host ("  {0}: {1} B, {2} lines" -f $rt.Name, $bytes, $lines)
    if ($bytes -ge $CoreRuleMaxBytes) {
        $errors.Add("Injected context limit exceeded (>= $CoreRuleMaxBytes B): $($rt.Name) is $bytes B")
    } elseif ($rt.IsCoreMemory -and ($bytes -gt $CoreRuleWarnBytes -or $lines -gt $CoreRuleWarnLines)) {
        $warnings.Add("Core memory approaching header budget (> $CoreRuleWarnBytes B or > $CoreRuleWarnLines lines): $($rt.Name) is $bytes B, $lines lines")
    }
}

# 2. memory/index.md <-> memory/topics/*.md bidirectional integrity
$indexPath = Join-Path $MemoryDir "index.md"
$indexedTopics = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::OrdinalIgnoreCase)

if (-not (Test-Path $indexPath)) {
    $errors.Add("Missing master index: memory/index.md")
} else {
    $indexContent = Read-Utf8 $indexPath
    $indexLinks = Get-RelativeLinks $indexContent
    foreach ($rel in $indexLinks) {
        $resolved = [System.IO.Path]::GetFullPath((Join-Path $MemoryDir $rel.Replace('/', '\')))
        if (-not (Test-Path $resolved)) {
            $errors.Add("Broken link in index.md: $rel")
        } else {
            $relNorm = $rel.Replace('\', '/')
            if ($relNorm -match '^(?:\./)?topics/([^/]+\.md)$') {
                [void]$indexedTopics.Add($matches[1])
            }
        }
    }
}

$topicFiles = @()
if (Test-Path $TopicsDir) {
    $topicFiles = @(Get-ChildItem -Path $TopicsDir -Filter "*.md" -File | Sort-Object Name)
}

Write-Host ("  memory/topics/*.md: {0} files" -f $topicFiles.Count)
foreach ($tf in $topicFiles) {
    if (-not $indexedTopics.Contains($tf.Name)) {
        $errors.Add("Orphan topic missing from index.md: topics/$($tf.Name)")
    }
}

# 3. memory/topics/*.md internal links & size budget
foreach ($tf in $topicFiles) {
    $bytes = [System.IO.File]::ReadAllBytes($tf.FullName).Length
    if ($bytes -gt $TopicWarnBytes) {
        $warnings.Add("Oversized topic (> $TopicWarnBytes B): topics/$($tf.Name) ($bytes B) - consider splitting into cross-linked sub-pages")
    }
    $content = Read-Utf8 $tf.FullName
    $links = Get-RelativeLinks $content
    foreach ($rel in $links) {
        $resolved = [System.IO.Path]::GetFullPath((Join-Path $TopicsDir $rel.Replace('/', '\')))
        if (-not (Test-Path $resolved)) {
            $errors.Add("Broken link in topics/$($tf.Name): $rel")
        }
    }
}

# 4. memory/logs/*.md frontmatter check
$logFiles = @()
if (Test-Path $LogsDir) {
    $logFiles = @(Get-ChildItem -Path $LogsDir -Filter "*.md" -File | Sort-Object Name)
}
Write-Host ("  memory/logs/*.md: {0} files" -f $logFiles.Count)

foreach ($lf in $logFiles) {
    $raw = Read-Utf8 $lf.FullName
    $trimmed = $raw.TrimStart([char]0xFEFF)
    if ($trimmed -match '(?s)^---\r?\n(.*?)\r?\n---(?:\r?\n|$)') {
        $fm = $matches[1]
        $hasDate = $fm -match '(?m)^date\s*:'
        $hasSource = $fm -match '(?m)^source\s*:'
        if (-not ($hasDate -and $hasSource)) {
            $warnings.Add("Missing required frontmatter keys (date/source) in logs/$($lf.Name)")
        }
    } else {
        $warnings.Add("Missing standard YAML frontmatter in logs/$($lf.Name)")
    }
}

if ($errors.Count -eq 0) {
    Write-Host ("Memory health: OK (0 errors, {0} warnings)" -f $warnings.Count)
} else {
    Write-Host ("Memory health: ISSUES FOUND ({0} errors, {1} warnings)" -f $errors.Count, $warnings.Count)
}

foreach ($e in $errors) {
    Write-Host "  [ERROR] $e"
}
foreach ($w in $warnings) {
    Write-Host "  [WARN]  $w"
}

if ($FailOnError -and $errors.Count -gt 0) {
    exit 1
}
exit 0
