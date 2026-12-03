<!--
Title: [type] lowercase summary
Types: feat, fix, perf, refactor, chore, docs. The title becomes the squash commit.
-->

## What

## Why

<!-- Link the issue, e.g. "Closes #123". -->

## How it was verified

<!--
Commands run and tests added. For a UI change: screenshots at phone portrait,
phone landscape and desktop (1000px or wider), in a dark and a light theme.
Say what you could not verify.
-->

## Risk

<!--
Database migration? Writes to a MangaBaka account? New OAuth scope, permission,
entitlement or dependency? How to roll it back. Write "None" if none apply.
-->

## Checklist

- [ ] `flutter analyze --fatal-warnings --fatal-infos` and `flutter test` pass
- [ ] A bug fix includes a test that fails without it
- [ ] New strings are keys in `assets/lang/en.json` only
- [ ] A new screen is in the smoke route table
- [ ] Docs are updated if a rule or the architecture changed
- [ ] No AI tool files (`CLAUDE.md`, `AGENTS.md`, `.claude/`, …) are included
