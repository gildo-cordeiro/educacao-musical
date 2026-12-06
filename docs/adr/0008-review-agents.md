# 0008. Review agents at the end of every implementation

- Status: Accepted
- Date: 2026-12-06

## Context

Most code is written by an AI assistant and reviewed by one developer who is new to Flutter and Android.
Problems with tests, main flows and outdated docs are easy to miss in a manual review.

## Decision

Two Claude Code subagents live in `.claude/agents/` and run at the end of every implementation,
before the branch is handed over for review:

- `code-reviewer`: Flutter/Android best practices, tests and the main user flows; runs `flutter analyze` and `flutter test`.
- `docs-reviewer`: README, CLAUDE.md, docs and ADRs are up to date with the code.

Their blockers and should-fix findings are fixed, or the reason for not fixing is reported.

## Consequences

- The developer reviews code that has already passed a checklist, and sees a summary of the findings.
- Each implementation takes a bit longer.
- The agents' instructions are code too: they change through the same branch and review process.
