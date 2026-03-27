Set-StrictMode -Version Latest

function Resolve-ProjectPath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Path does not exist: $Path"
    }

    return (Resolve-Path -LiteralPath $Path).Path
}

function Get-NormalizedRelativePath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BasePath,

        [Parameter(Mandatory = $true)]
        [string]$TargetPath
    )

    try {
        $normalizedBase = [System.Text.RegularExpressions.Regex]::Replace($BasePath, '[\\/]+$', '')
        $baseUri = New-Object System.Uri(($normalizedBase + '/'))
        $targetUri = New-Object System.Uri($TargetPath)
        return [System.Uri]::UnescapeDataString($baseUri.MakeRelativeUri($targetUri).ToString()).Replace([char]92, [char]47)
    }
    catch {
        return $TargetPath
    }
}

function Parse-ImportantFiles {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProjectRoot,

        [string[]]$Entries = @()
    )

    $items = @()

    foreach ($entry in $Entries) {
        if ([string]::IsNullOrWhiteSpace($entry)) {
            continue
        }

        $parts = $entry -split '\|', 2
        $rawPath = $parts[0].Trim()
        $note = ''

        if ($parts.Count -gt 1) {
            $note = $parts[1].Trim()
        }

        $candidatePath = $rawPath
        if (-not [System.IO.Path]::IsPathRooted($candidatePath)) {
            $candidatePath = Join-Path $ProjectRoot $candidatePath
        }

        $resolvedPath = $candidatePath
        if (Test-Path -LiteralPath $candidatePath) {
            $resolvedPath = (Resolve-Path -LiteralPath $candidatePath).Path
        }

        $items += [pscustomobject]@{
            path = $resolvedPath
            relative_path = Get-NormalizedRelativePath -BasePath $ProjectRoot -TargetPath $resolvedPath
            note = $note
            exists = (Test-Path -LiteralPath $resolvedPath)
        }
    }

    return $items
}

function Get-WorkspaceTree {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProjectRoot,

        [Parameter(Mandatory = $true)]
        [string]$ExcludedRoot,

        [int]$MaxFiles = 200
    )

    $excludedPrefix = $ExcludedRoot.TrimEnd('\', '/')
    $files = Get-ChildItem -LiteralPath $ProjectRoot -File -Recurse -Force -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -notlike "$excludedPrefix*" } |
        Sort-Object FullName |
        Select-Object -First $MaxFiles

    $items = foreach ($file in $files) {
        [pscustomobject]@{
            relative_path = Get-NormalizedRelativePath -BasePath $ProjectRoot -TargetPath $file.FullName
            path = $file.FullName
            size = $file.Length
        }
    }

    return @($items)
}

function Get-GitSnapshot {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProjectRoot
    )

    $gitCommand = Get-Command git -ErrorAction SilentlyContinue
    if (-not $gitCommand) {
        return [pscustomobject]@{
            available = $false
            repository = $false
            reason = 'git executable not available'
        }
    }

    $branch = & git -C $ProjectRoot rev-parse --abbrev-ref HEAD 2>$null
    if ($LASTEXITCODE -ne 0) {
        return [pscustomobject]@{
            available = $true
            repository = $false
            reason = 'not a git repository'
        }
    }

    $statusLines = @(& git -C $ProjectRoot status --short 2>$null)
    $headCommit = & git -C $ProjectRoot rev-parse HEAD 2>$null
    $latestSubject = & git -C $ProjectRoot log -1 --pretty=%s 2>$null
    $diffStat = @(& git -C $ProjectRoot diff --stat 2>$null)

    return [pscustomobject]@{
        available = $true
        repository = $true
        branch = ($branch | Select-Object -First 1)
        head = ($headCommit | Select-Object -First 1)
        latest_subject = ($latestSubject | Select-Object -First 1)
        status = @($statusLines | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
        diff_stat = @($diffStat | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    }
}

function New-HandoffMarkdown {
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Data
    )

    $lines = @()
    $lines += '# Handoff'
    $lines += ''
    $lines += "Generated at: $($Data.generated_at)"
    $lines += "Project root: $($Data.source.project_root)"
    $lines += ''
    $lines += '## Task'
    $lines += ''
    $lines += "Title: $($Data.task.title)"

    if ($Data.task.summary) {
        $lines += ''
        $lines += $Data.task.summary
    }

    if ($Data.conversation.summary) {
        $lines += ''
        $lines += '## Conversation Summary'
        $lines += ''
        $lines += $Data.conversation.summary
    }

    $sectionMap = @(
        @{ Title = 'Completed'; Values = $Data.state.completed },
        @{ Title = 'Decisions'; Values = $Data.state.decisions },
        @{ Title = 'Known Issues'; Values = $Data.state.known_issues },
        @{ Title = 'Assumptions'; Values = $Data.state.assumptions },
        @{ Title = 'Next Steps'; Values = $Data.state.next_steps }
    )

    foreach ($section in $sectionMap) {
        $values = @($section.Values)
        if ($values.Count -eq 0) {
            continue
        }

        $lines += ''
        $lines += "## $($section.Title)"
        $lines += ''
        foreach ($value in $values) {
            $lines += "- $value"
        }
    }

    $importantFiles = @($Data.workspace.important_files)
    if ($importantFiles.Count -gt 0) {
        $lines += ''
        $lines += '## Important Files'
        $lines += ''
        foreach ($file in $importantFiles) {
            $suffix = ''
            if ($file.note) {
                $suffix = " - $($file.note)"
            }
            $lines += "- $($file.relative_path) ($($file.path))$suffix"
        }
    }

    if ($Data.workspace.git.repository) {
        $lines += ''
        $lines += '## Git'
        $lines += ''
        $lines += "- Branch: $($Data.workspace.git.branch)"
        if ($Data.workspace.git.head) {
            $lines += "- Head: $($Data.workspace.git.head)"
        }
        if ($Data.workspace.git.latest_subject) {
            $lines += "- Latest commit: $($Data.workspace.git.latest_subject)"
        }
        foreach ($statusLine in @($Data.workspace.git.status)) {
            $lines += "- Status: $statusLine"
        }
    }
    elseif ($Data.workspace.git.reason) {
        $lines += ''
        $lines += '## Git'
        $lines += ''
        $lines += "- $($Data.workspace.git.reason)"
    }

    $workspaceTree = @($Data.workspace.workspace_tree)
    if ($workspaceTree.Count -gt 0) {
        $lines += ''
        $lines += '## Workspace Snapshot'
        $lines += ''
        foreach ($item in $workspaceTree) {
            $lines += "- $($item.relative_path)"
        }
    }

    $lines += ''
    $lines += '## Attachments'
    $lines += ''
    $lines += "- JSON: $($Data.attachments.handoff_json)"
    $lines += "- Markdown: $($Data.attachments.handoff_markdown)"
    if ($Data.attachments.import_prompt) {
        $lines += "- Import prompt: $($Data.attachments.import_prompt)"
    }
    if ($Data.attachments.transcript_path) {
        $lines += "- Transcript: $($Data.attachments.transcript_path)"
    }

    return ($lines -join [Environment]::NewLine)
}

function New-ImportPrompt {
    param(
        [Parameter(Mandatory = $true)]
        [psobject]$Data
    )

    $lines = @()
    $lines += '# Import Prompt'
    $lines += ''
    $lines += 'Use this handoff as the starting context for the current workspace.'
    $lines += ''
    $lines += "Task: $($Data.task.title)"

    if ($Data.task.summary) {
        $lines += "Task summary: $($Data.task.summary)"
    }

    if ($Data.conversation.summary) {
        $lines += "Conversation summary: $($Data.conversation.summary)"
    }

    $collectionMap = @(
        @{ Label = 'Completed'; Values = $Data.state.completed },
        @{ Label = 'Decisions'; Values = $Data.state.decisions },
        @{ Label = 'Known issues'; Values = $Data.state.known_issues },
        @{ Label = 'Assumptions'; Values = $Data.state.assumptions },
        @{ Label = 'Next steps'; Values = $Data.state.next_steps }
    )

    foreach ($collection in $collectionMap) {
        $values = @($collection.Values)
        if ($values.Count -eq 0) {
            continue
        }

        $lines += ''
        $lines += "$($collection.Label):"
        foreach ($value in $values) {
            $lines += "- $value"
        }
    }

    $importantFiles = @($Data.workspace.important_files)
    if ($importantFiles.Count -gt 0) {
        $lines += ''
        $lines += 'Important files to read first:'
        foreach ($file in $importantFiles) {
            $suffix = ''
            if ($file.note) {
                $suffix = " - $($file.note)"
            }
            $lines += "- $($file.path)$suffix"
        }
    }

    $lines += ''
    $lines += 'Handoff files:'
    $lines += "- JSON: $($Data.attachments.handoff_json)"
    $lines += "- Markdown: $($Data.attachments.handoff_markdown)"
    if ($Data.attachments.transcript_path) {
        $lines += "- Transcript: $($Data.attachments.transcript_path)"
    }

    $lines += ''
    $lines += 'Before continuing, verify that the workspace still matches this handoff and call out any drift.'

    return ($lines -join [Environment]::NewLine)
}
