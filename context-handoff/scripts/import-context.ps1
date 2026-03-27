[CmdletBinding()]
param(
    [string]$InputPath = "",
    [ValidateSet("prompt", "summary", "markdown", "json")]
    [string]$Format = "prompt",
    [string]$OutputPath = ""
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "context-handoff.lib.ps1")

if (-not $InputPath) {
    $candidates = @(
        (Join-Path (Get-Location).Path "handoff\\handoff.json"),
        (Join-Path (Get-Location).Path "handoff.json")
    )

    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) {
            $InputPath = $candidate
            break
        }
    }
}

if (-not $InputPath) {
    throw "No handoff file was provided and no default handoff.json was found."
}

$resolvedInputPath = Resolve-ProjectPath -Path $InputPath
$data = Get-Content -LiteralPath $resolvedInputPath -Raw | ConvertFrom-Json

switch ($Format) {
    "json" {
        $content = $data | ConvertTo-Json -Depth 8
    }
    "markdown" {
        $content = New-HandoffMarkdown -Data $data
    }
    "summary" {
        $summaryLines = @()
        $summaryLines += "Task: $($data.task.title)"
        if ($data.task.summary) {
            $summaryLines += "Task summary: $($data.task.summary)"
        }
        if ($data.conversation.summary) {
            $summaryLines += "Conversation summary: $($data.conversation.summary)"
        }
        $summaryLines += "Important files: $(@($data.workspace.important_files).Count)"
        $summaryLines += "Next steps: $(@($data.state.next_steps).Count)"
        $content = $summaryLines -join [Environment]::NewLine
    }
    default {
        $content = New-ImportPrompt -Data $data
    }
}

if ($OutputPath) {
    $parent = Split-Path -Parent $OutputPath
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $content | Set-Content -LiteralPath $OutputPath -Encoding UTF8
}

Write-Output $content
