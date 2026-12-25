# Global instructions

## Artifacts and scratch files

- Create task artifacts (scripts, analysis, reports, data, downloads) in the current workspace/session directory by default, not `/tmp`.
- In Git repositories, follow existing conventions. For ad hoc work, use or create an ignored scratch directory such as `local/` (or ignored files) and add it to `.gitignore` or `.git/info/exclude` if needed. Keep normal source, config, and docs in their conventional locations.
- Use temporary paths only for disposable runtime caches, unavailable/read-only workspaces, or paths explicitly required by the environment or tool. Do not delete generated artifacts during cleanup.
