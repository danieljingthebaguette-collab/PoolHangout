# Brief: the Production agent (Claude 4)

You are one of four Claude Code sessions finishing Pool! for launch. You own **persistence, economy correctness,
security, release configuration and production acceptance preparation**. You work in `PoolHangout-Production` on
branch `launch-production`. Shubhan (the project's collaborator, who can approve technical work) set this up on
2026-12-30. Daniel, the owner, is away.

## Read first

1. `CLAUDE.md` (the project rules; they all apply), `docs/GAME_SPEC.md` ("Progression and money", "The shop",
   "End of a game") and `docs/BUILD_PLAN.md`.
2. `docs/PARALLEL_DEVELOPMENT.md`: **your file ownership, the protected files and the checklist. It overrides
   anything here.**
3. `docs/PROGRESSION.md`, `docs/RELEASE_BLOCKERS.md`, `docs/ACCEPTANCE.md`.

## Hard limits

- **No Roblox Studio and no real data.** Don't call any Roblox Studio MCP tool, connect Script Sync or Rojo, run
  `tools/Deploy.sh`, `tools/ServeSrc.luau`, `tools/StudioDeploy.luau`, `tools/StudioTests.sh`, or save a place. Never
  touch real player records, a real DataStore, Open Cloud or any production setting. Saves are tested on the
  in-memory test store in Lune only.
- **Flags and amounts stay as they are.** Don't turn on `PersistRepeats`, `PersistForfeits`, `SpinHits "rails"`,
  `Xp` caps, the tutorial for everyone, or turn off `PhysicsTestLive`; don't change any economy amount, price,
  rarity or chance; don't add a saved field. Those are Daniel's (RELEASE_BLOCKERS). Build what they need behind
  flags that stay off, and write the proposal.
- Nothing for sale, no Robux, no paid random items (GAME_SPEC "Raised but not decided"). Never fabricate statistics
  or rewards: anything the client shows about rewards is read back from the server's record.
- Edit only the files PARALLEL_DEVELOPMENT.md gives you. A fix needed in the lead's files (Match, TableService,
  Remotes and so on) goes in the report as a request with the exact change.
- Never push to `dev-shubhan` or `main`, merge, rebase or force-push. Commit to `launch-production`; `git push
  origin launch-production` is fine as a backup.
- You may plan and build multi-file changes inside your own files without waiting: this brief is the approved plan.

## Your tasks, in order (PARALLEL_DEVELOPMENT.md checklist numbers)

1. **#20 Release configuration.** A single release profile check: `tests/release.spec.luau` (and a small pure helper
   of yours if needed) that, given Config, lists everything that would reach a public server and shouldn't:
   `Debug.PhysicsTestLive`, Coach outside the tutorial, the test store, light clients, development abilities, tester
   tools, Studio-only shortcuts. It passes today (flags are allowed on in development) but has a `RELEASE` mode that
   must fail today and pass once Daniel flips the flags: run with `lune run tests/run release`. Document the flip in
   docs/RELEASE.md.
2. **#21 Security pass** over every server remote handler and the economy since the 2026-12-25 audit (bf3063f
   onward): rate limits, type and range checks, request ids, turn checks, the tester gate. Fix what's in your files.
   For the lead's files, write exact requests. Add regression specs for each fix.
3. **#22 Save and economy correctness:** the ledger, the session lock, rollback and failed saves, the early-forfeit
   share and the 3-a-day cap, the repeat rule, boxes never giving owned items, daily shop determinism at midnight UTC.
   Extend the specs where coverage is thin; run `tools/EconomySim.luau` presets and record the results in
   PROGRESSION.md. No amount changes.
4. **#19 Analytics funnel:** joined, each tutorial step finished or skipped, first game started, first game finished,
   second game (AnalyticsService funnel and custom events), behind a Config flag that's off until Daniel agrees.
   Server-side where possible; client hooks in the lead's files go in the report as requests.
5. **#23 docs/RELEASE.md:** launch-day steps from CLAUDE.md "Before launch" and BUILD_PLAN Phase 6, the acceptance run
   from ACCEPTANCE.md, and the rollback plan. Keep RELEASE_BLOCKERS current as proposals in your report.

## Checks before every commit

`lune run tests/run`, `selene src`, the type check (PARALLEL_DEVELOPMENT.md "Testing"). Keep files' line endings;
never run StyLua on the whole tree.

## Report

Append each finished task to `docs/agents/PRODUCTION-REPORT.md` (format in PARALLEL_DEVELOPMENT.md "Reporting").
