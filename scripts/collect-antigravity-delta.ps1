param(
    [switch]$AdvanceCursor,
    [int]$LookbackHours = 24,
    [int]$MaxCharsPerMessage = 4000,
    [string[]]$SkipPromptMarkers = @(
        "每周例行维护任务",
        "每日记忆增量沉淀任务"
    ),
    [string]$BrainDir = (Join-Path $env:USERPROFILE ".gemini\antigravity\brain")
)

$ErrorActionPreference = "Stop"
$AssetsRoot = Split-Path -Parent $PSScriptRoot
$MemoryDir = Join-Path $AssetsRoot "memory"
$CursorPath = Join-Path $MemoryDir ".cursor.json"
$InboxPath = Join-Path $MemoryDir ".delta-inbox.md"
$PendingCursorPath = Join-Path $MemoryDir ".cursor.pending.json"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Read-Utf8([string]$Path) {
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

function Write-Utf8([string]$Path, [string]$Content) {
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Content, $Utf8NoBom)
}

function Format-MessageExcerpt([string]$Text, [int]$MaxChars, [int]$StepIdx) {
    if ($Text.Length -le $MaxChars) {
        return $Text
    }
    $headLen = [int][Math]::Floor($MaxChars * 0.65)
    $tailLen = $MaxChars - $headLen
    $omitted = $Text.Length - $headLen - $tailLen
    $head = $Text.Substring(0, $headLen).TrimEnd()
    $tail = $Text.Substring($Text.Length - $tailLen).TrimStart()
    return "$head`n... [middle truncated ($omitted chars omitted); verify step $StepIdx in transcript.jsonl if exact details needed] ...`n$tail"
}

if ($AdvanceCursor) {
    if (-not (Test-Path $PendingCursorPath)) {
        Write-Host "No pending cursor snapshot found; cursor unchanged."
        exit 0
    }
    $pendingJson = Read-Utf8 $PendingCursorPath
    Write-Utf8 $CursorPath $pendingJson
    Remove-Item -Force $PendingCursorPath
    Write-Host "Advanced memory distillation cursor: $CursorPath"
    exit 0
}

$cursor = @{
    last_run_utc  = ""
    conversations = @{}
}
if (Test-Path $CursorPath) {
    $rawCursor = (Read-Utf8 $CursorPath) | ConvertFrom-Json
    if ($rawCursor.last_run_utc) { $cursor.last_run_utc = [string]$rawCursor.last_run_utc }
    if ($rawCursor.conversations) {
        foreach ($prop in $rawCursor.conversations.PSObject.Properties) {
            $cursor.conversations[$prop.Name] = [int]$prop.Value.last_step_index
        }
    }
}

$cutoffUtc = (Get-Date).ToUniversalTime().AddHours(-$LookbackHours)
$currentConvId = $env:ANTIGRAVITY_CONVERSATION_ID

if (-not (Test-Path $BrainDir)) {
    throw "Antigravity brain directory not found: $BrainDir"
}

$newCursorMap = @{}
foreach ($k in $cursor.conversations.Keys) {
    $newCursorMap[$k] = $cursor.conversations[$k]
}

$sections = New-Object System.Collections.Generic.List[string]
$scannedConvs = 0
$deltaConvs = 0
$deltaTurns = 0

$convDirs = Get-ChildItem -Path $BrainDir -Directory | Sort-Object LastWriteTime
foreach ($dir in $convDirs) {
    $convId = $dir.Name
    if ($currentConvId -and ($convId -eq $currentConvId)) { continue }

    $transcriptPath = Join-Path $dir.FullName ".system_generated\logs\transcript.jsonl"
    if (-not (Test-Path $transcriptPath)) { continue }

    $tf = Get-Item $transcriptPath
    $hasPrior = $cursor.conversations.ContainsKey($convId)
    if (-not $hasPrior -and ($tf.LastWriteTimeUtc -lt $cutoffUtc)) {
        continue
    }

    $scannedConvs++
    $prevStep = if ($hasPrior) { [int]$cursor.conversations[$convId] } else { -1 }
    $maxStep = $prevStep
    $isAutomation = $false
    $entries = New-Object System.Collections.Generic.List[string]

    $lines = [System.IO.File]::ReadAllLines($transcriptPath, [System.Text.Encoding]::UTF8)
    foreach ($line in $lines) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try {
            $obj = $line | ConvertFrom-Json
        } catch {
            continue
        }

        $stepIdx = if ($null -ne $obj.step_index) { [int]$obj.step_index } else { -1 }
        if ($stepIdx -gt $maxStep) { $maxStep = $stepIdx }

        if ($obj.type -eq "USER_INPUT" -and $obj.content) {
            foreach ($marker in $SkipPromptMarkers) {
                if ($marker -and ($obj.content -like "*$marker*")) {
                    $isAutomation = $true
                    break
                }
            }
            if ($isAutomation) { break }
        }

        if ($stepIdx -le $prevStep) { continue }

        if ($obj.type -eq "USER_INPUT" -and $obj.content) {
            $text = [string]$obj.content
            if ($text -match '(?s)<USER_REQUEST>\s*(.*?)\s*</USER_REQUEST>') {
                $text = $matches[1].Trim()
            } else {
                $text = $text.Trim()
            }
            $text = Format-MessageExcerpt $text $MaxCharsPerMessage $stepIdx
            if ($text) {
                $ts = if ($obj.created_at) { [string]$obj.created_at } else { "" }
                $entries.Add("### [User | step $stepIdx | $ts]`n$text")
            }
        } elseif ($obj.type -eq "PLANNER_RESPONSE" -and $obj.content) {
            $text = ([string]$obj.content).Trim()
            $text = Format-MessageExcerpt $text $MaxCharsPerMessage $stepIdx
            if ($text) {
                $ts = if ($obj.created_at) { [string]$obj.created_at } else { "" }
                $entries.Add("### [Assistant | step $stepIdx | $ts]`n$text")
            }
        }
    }

    if ($maxStep -ge 0) {
        $newCursorMap[$convId] = $maxStep
    }

    if (-not $isAutomation -and $entries.Count -gt 0) {
        $deltaConvs++
        $deltaTurns += $entries.Count
        $header = "## Conversation: $convId (updated: $($tf.LastWriteTime.ToString('yyyy-MM-dd HH:mm')))`n- Transcript: $transcriptPath"
        $sections.Add($header + "`n`n" + ($entries -join "`n`n"))
    }
}

$pendingObj = [ordered]@{
    last_run_utc  = (Get-Date).ToUniversalTime().ToString("o")
    conversations = [ordered]@{}
}
foreach ($k in ($newCursorMap.Keys | Sort-Object)) {
    $pendingObj.conversations[$k] = [ordered]@{ last_step_index = $newCursorMap[$k] }
}
Write-Utf8 $PendingCursorPath (($pendingObj | ConvertTo-Json -Depth 5) + "`n")

$inboxHeader = "# Antigravity Incremental Conversation Delta`n`n- Generated: $((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))`n- Scanned conversations: $scannedConvs`n- Conversations with new dialogue: $deltaConvs`n- Extracted user/assistant turns: $deltaTurns`n"
if ($sections.Count -gt 0) {
    $inboxBody = $inboxHeader + "`n---`n`n" + ($sections -join "`n`n---`n`n") + "`n"
} else {
    $inboxBody = $inboxHeader + "`n(No new Antigravity conversation dialogue since last cursor.)`n"
}
Write-Utf8 $InboxPath $inboxBody

Write-Host "Delta collected: scanned=$scannedConvs, changed_conversations=$deltaConvs, turns=$deltaTurns"
Write-Host "Inbox written: $InboxPath"
