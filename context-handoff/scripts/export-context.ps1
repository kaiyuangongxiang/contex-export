[CmdletBinding()]
param(
    [string]$ProjectRoot = ".",
    [string]$OutputDir,
    [string]$TaskTitle = "Untitled task",
    [string]$TaskSummary = "",
    [string]$ConversationSummary = "",
    [string[]]$Completed = @(),
    [string[]]$Decisions = @(),
    [string[]]$KnownIssues = @(),
    [string[]]$NextSteps = @(),
    [string[]]$Assumptions = @(),
    [string[]]$ImportantFile = @(),
    [string]$TranscriptPath = "",
    [switch]$IncludeWorkspaceTree,
    [int]$MaxWorkspaceFiles = 200,
    [switch]$SkipGit
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "context-handoff.lib.ps1")

$resolvedProjectRoot = Resolve-ProjectPath -Path $ProjectRoot

if (-not $OutputDir) {
    $OutputDir = Join-Path $resolvedProjectRoot "handoff"
}

if (-not (Test-Path -LiteralPath $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}

$resolvedOutputDir = Resolve-ProjectPath -Path $OutputDir

$resolvedTranscriptPath = ""
if ($TranscriptPath) {
    $resolvedTranscriptPath = Resolve-ProjectPath -Path $TranscriptPath
}

$importantFiles = Parse-ImportantFiles -ProjectRoot $resolvedProjectRoot -Entries $ImportantFile
$workspaceTree = @()
if ($IncludeWorkspaceTree) {
    $workspaceTree = Get-WorkspaceTree -ProjectRoot $resolvedProjectRoot -ExcludedRoot $resolvedOutputDir -MaxFiles $MaxWorkspaceFiles
}

$gitSnapshot = [pscustomobject]@{
    available = $false
    repository = $false
    reason = "git snapshot skipped"
}
if (-not $SkipGit) {
    $gitSnapshot = Get-GitSnapshot -ProjectRoot $resolvedProjectRoot
}

$jsonPath = Join-Path $resolvedOutputDir "handoff.json"
$markdownPath = Join-Path $resolvedOutputDir "HANDOFF.md"
$importPromptPath = Join-Path $resolvedOutputDir "IMPORT_PROMPT.md"

$payload = [ordered]@{
    schema_version = "1.0.0"
    generated_at = (Get-Date).ToUniversalTime().ToString("o")
    source = [ordered]@{
        toolkit = "context-handoff"
        shell = "powershell"
        machine = $env:COMPUTERNAME
        user = $env:USERNAME
        project_root = $resolvedProjectRoot
    }
    task = [ordered]@{
        title = $TaskTitle
        summary = $TaskSummary
    }
    conversation = [ordered]@{
        summary = $ConversationSummary
    }
    workspace = [ordered]@{
        important_files = @($importantFiles)
        workspace_tree = @($workspaceTree)
        git = $gitSnapshot
    }
    state = [ordered]@{
        completed = @($Completed)
        decisions = @($Decisions)
        known_issues = @($KnownIssues)
        assumptions = @($Assumptions)
        next_steps = @($NextSteps)
    }
    attachments = [ordered]@{
        handoff_json = $jsonPath
        handoff_markdown = $markdownPath
        import_prompt = $importPromptPath
        transcript_path = $resolvedTranscriptPath
    }
}

$jsonContent = $payload | ConvertTo-Json -Depth 8
$jsonContent | Set-Content -LiteralPath $jsonPath -Encoding UTF8

$data = Get-Content -LiteralPath $jsonPath -Raw | ConvertFrom-Json
$markdownContent = New-HandoffMarkdown -Data $data
$importPromptContent = New-ImportPrompt -Data $data

$markdownContent | Set-Content -LiteralPath $markdownPath -Encoding UTF8
$importPromptContent | Set-Content -LiteralPath $importPromptPath -Encoding UTF8

Write-Output "handoff_json=$jsonPath"
Write-Output "handoff_markdown=$markdownPath"
Write-Output "import_prompt=$importPromptPath"
