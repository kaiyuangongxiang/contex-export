---
name: "context-handoff"
description: "Use when the user wants to export the current Codex task context into portable files, import a prior handoff into a new Codex session, or maintain a reusable JSON plus Markdown handoff workflow across workspaces."
---

# Context Handoff

This skill creates portable handoff artifacts for Codex work using zero-dependency PowerShell scripts.

Use it when the user wants one of these:

1. Export the current task context for another Codex session.
2. Import a previously exported handoff and continue from it.
3. Keep a durable machine-readable `handoff.json` plus human-readable `HANDOFF.md`.

## Files

- `scripts/export-context.ps1` writes `handoff.json`, `HANDOFF.md`, and `IMPORT_PROMPT.md`.
- `scripts/import-context.ps1` reads a handoff and prints a reusable import prompt or summary.
- `references/schema.md` documents the JSON structure and field meanings.

## Export workflow

When the user asks to export context:

1. Synthesize the current conversation into concise fields before running the script.
2. Capture these items explicitly:
   - task title
   - task summary
   - conversation summary
   - completed work
   - decisions
   - known issues
   - assumptions
   - next steps
   - important files
3. Prefer important files in `path|note` form so the JSON stays useful for later imports.
4. Run the export script with only the information you actually know. Do not invent missing facts.
5. Tell the user where the three output files were written.

Example:

```powershell
$importantFiles = @(
  "context-handoff/scripts/export-context.ps1|Writes the handoff bundle",
  "context-handoff/scripts/import-context.ps1|Reads a handoff into a prompt"
)

powershell -ExecutionPolicy Bypass -File .\context-handoff\scripts\export-context.ps1 `
  -ProjectRoot . `
  -TaskTitle "Build context handoff toolkit" `
  -TaskSummary "Create portable export and import support for Codex sessions." `
  -ConversationSummary "Designed a script-first handoff flow with a skill as the Codex entry point." `
  -Completed "Created export script", "Created import script" `
  -Decisions "Use PowerShell for zero-dependency portability" `
  -NextSteps "Smoke-test the generated files" `
  -ImportantFile $importantFiles `
  -IncludeWorkspaceTree
```

## Import workflow

When the user asks to import context:

1. Look for `handoff/handoff.json` first, then `handoff.json`.
2. Read `handoff.json` before reading the markdown files.
3. Use `IMPORT_PROMPT.md` or `scripts/import-context.ps1` to restate the imported context.
4. Verify whether the workspace still matches the handoff and call out drift before making changes.
5. Treat `next_steps` as a starting plan, not a hard requirement.

Example:

```powershell
powershell -ExecutionPolicy Bypass -File .\context-handoff\scripts\import-context.ps1 `
  -InputPath .\handoff\handoff.json `
  -Format prompt
```

## Limits

- These scripts cannot automatically extract Codex's hidden internal thread state.
- Export quality depends on the summary Codex writes into the handoff fields.
- The handoff captures workspace facts, explicit decisions, and next steps. It does not recreate the original thread identity.

## Guidance

- Prefer stable summaries over dumping raw chat logs.
- If a transcript exists, store its path in `TranscriptPath` instead of pasting the whole transcript into JSON.
- Keep `conversation summary` under a few paragraphs so a future Codex can load it quickly.
- On import, read the JSON first and only open extra files when needed.

