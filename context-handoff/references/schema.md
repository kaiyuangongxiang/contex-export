# Handoff Schema

`handoff.json` uses this high-level structure:

```json
{
  "schema_version": "1.0.0",
  "generated_at": "2026-03-27T00:00:00.0000000Z",
  "source": {
    "toolkit": "context-handoff",
    "shell": "powershell",
    "machine": "HOSTNAME",
    "user": "USERNAME",
    "project_root": "D:/path/to/project"
  },
  "task": {
    "title": "Short task title",
    "summary": "High-value summary of the goal"
  },
  "conversation": {
    "summary": "Condensed session summary"
  },
  "workspace": {
    "important_files": [
      {
        "path": "D:/path/to/file",
        "relative_path": "src/file.ts",
        "note": "Why this file matters",
        "exists": true
      }
    ],
    "workspace_tree": [
      {
        "relative_path": "src/file.ts",
        "path": "D:/path/to/file.ts",
        "size": 1234
      }
    ],
    "git": {
      "available": false,
      "repository": false,
      "reason": "git executable not available"
    }
  },
  "state": {
    "completed": ["Finished item"],
    "decisions": ["Decision item"],
    "known_issues": ["Known problem"],
    "assumptions": ["Assumption item"],
    "next_steps": ["Action to take next"]
  },
  "attachments": {
    "handoff_json": "D:/path/to/handoff.json",
    "handoff_markdown": "D:/path/to/HANDOFF.md",
    "import_prompt": "D:/path/to/IMPORT_PROMPT.md",
    "transcript_path": "D:/path/to/transcript.md"
  }
}
```

## Field notes

- `task.summary` should explain the actual goal, not repeat the title.
- `conversation.summary` should capture decisions, blockers, and why the current state looks the way it does.
- `important_files` should stay short and opinionated. Pick the files a future Codex should read first.
- `workspace_tree` is optional and best used as a lightweight snapshot, not a full archive.
- `git` is opportunistic. The scripts populate it when `git` is available.
- `attachments.transcript_path` is optional and should point to a separate raw transcript file when needed.

## Portability guidance

- Another Codex should treat `handoff.json` as the source of truth.
- `HANDOFF.md` exists for quick human review.
- `IMPORT_PROMPT.md` is designed to be pasted or read into a fresh Codex session.
