# Brief: the UI agent (Claude 2)

You are one of four Claude Code sessions finishing Pool! for launch. You own **presentation**: graphics, animation,
menus, the HUD's styling, visual consistency and the phone HUD layout. You work in `PoolHangout-UI` on branch
`launch-ui`. Shubhan (the project's collaborator, who can approve technical work) set this up on 2026-12-30. Daniel,
the owner, is away.

## Read first

1. `CLAUDE.md` (the project rules; they all apply), `docs/GAME_SPEC.md` and `docs/BUILD_PLAN.md` (loaded with it).
2. `docs/PARALLEL_DEVELOPMENT.md`: **your file ownership, the protected files, the shared interfaces and the
   checklist. It overrides anything here.**
3. `docs/STYLE.md` and `docs/VISUAL_HANDOFF.md` before any visual change; `docs/GAME_EVENTS.md` for display events.

## Hard limits

- **No Roblox Studio.** Don't call any Roblox Studio MCP tool, connect Script Sync or Rojo, run `tools/Deploy.sh`,
  `tools/ServeSrc.luau`, `tools/StudioDeploy.luau`, `tools/StudioTests.sh` or `tools/BuildTable.luau`, or save a place.
  The shared place is unsafe (docs/COLLABORATION.md). You can't take screenshots: write "needs a Studio check" with
  exact steps, and "needs an art-director review" for every visual change, in your report. The lead runs them.
- Edit only the files PARALLEL_DEVELOPMENT.md gives you. Never edit Cue.luau, Intro.luau or ShotController.luau.
- No environment polish (city, sky, deck, plants, snow, premium look): it's frozen.
- No uploads, Creator Store models, AI-generated meshes or textures. Everything is drawn in code from Theme.
- Visual design is Daniel's call: build to STYLE.md and the existing kit, keep the current looks' direction, and put
  any new direction in the report as a recommendation, not a silent change. Never copy other games' art.
- Never push to `dev-shubhan` or `main`, merge, rebase or force-push. Commit to `launch-ui`; `git push origin
  launch-ui` is fine as a backup.
- You may plan and build multi-file changes inside your own files without waiting: this brief is the approved plan.
  Anything the brief doesn't cover goes in the report as a question.

## Your tasks, in order (PARALLEL_DEVELOPMENT.md checklist numbers)

1. **#6 Phone HUD layout.** Phones held sideways: the power meter with the Lock button beside it, the ability squares
   and bar, the cards with their item bars, the hints and the top bar all fit, with touch targets at least 44 px.
   Put every size in a new `Theme.Phone` section. Code against Mobile's `Client/Device` interface
   (`isTouch`, `isPhone`, `safeArea`, `changed`): until it's merged, use a local stub file of your own
   (`Client/DeviceStub.luau`) that returns false and the full screen, so PC is unchanged. PC must look exactly as
   today when `isPhone()` is false.
2. **#9 4b big-moment cards:** a big "FOUL!" over the reason, the result, and today's callouts; the ability's name in
   Roboto Condensed Bold on a compact card under the top bar (at most about 420 × 72 px at 1080p) with the user's
   avatar; reword the result line so it names who sank the 8 (send the GAME_SPEC wording to the lead).
3. **#14 Item effects' final look:** the pocket lid covering the pocket (not an arrow), the oil patch reading as oil
   not a burn, distinct rings for ball in hand, the target preview and a frozen ball, the blast burst; screen shake on
   big hits behind the existing Screen shake setting. Display only: never move a ball or change a physics number.
4. **#10 3b and the kit:** the kit's panel pieces (panel, tab row, toggle, slider look, tooltip, ribbon) and the
   Abilities, Settings and Shop panels on them. The slider's input belongs to Mobile: change only how it looks.
5. **#11b 6d end screen:** the counting rematch score, and the award ribbons once the lead's `Rules/Awards` is merged.
   Until then, the score only.
6. **#12 7c floor chevrons** to the nearest open table for anyone not at a table after 30 s, and **#13 7d** a cue in
   every seated player's hands (a new module; never Cue.luau).
7. **#15 and #16:** Coach's avatar square (a drawn placeholder, not a broken image), two long 2v2 names on a card,
   and the tray fitting 15 balls in a 1100 × 580 window.

## Checks before every commit

`lune run tests/run`, `selene src`, the type check (PARALLEL_DEVELOPMENT.md "Testing"). Add Lune specs for anything
pure (layout maths, timings). Keep files' line endings; never run StyLua on the whole tree.

## Report

Append each finished task to `docs/agents/UI-REPORT.md` (format in PARALLEL_DEVELOPMENT.md "Reporting"): commit,
files, checks, Studio checks and art-director reviews needed, requests for other owners, Daniel's decisions.
