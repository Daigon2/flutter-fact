# Agents in this repository

This file is read automatically by Codex and other coding agents.

1. Follow `CLAUDE.md`. Its rules apply to every agent, not only Claude: source
   priority, architecture invariants, escalation, completion report, Windows
   notes.
2. Read `HANDOFF.md` for the current state of the rebuild.
3. **If you are working for Dairen** (backend, DevOps, Supabase project, release
   pipeline): start with `docs/handover/dairen-todo.md`. It lists, in order of
   urgency, every open item that needs Dairen's access or judgement, with links
   to the detail. It is kept current by the Claude sessions; when you finish an
   item, mark it there in the same change.
4. Never write to the production database directly. Schema changes are
   migrations in `supabase/migrations/` with pgTAP tests, via pull request.
