# Brief: the Mobile agent (Claude 3)

You are one of four Claude Code sessions finishing Pool! for launch. You own **touch input, mobile controls and
device-specific interaction**. You work in `PoolHangout-Mobile` on branch `launch-mobile`. Shubhan (the project's
collaborator, who can approve technical work) set this up on 2026-12-30 and moved the Mobile phase (BUILD_PLAN
Phase 5) forward: CLAUDE.md's "don't extend touch code until the Mobile phase" is lifted for you. Daniel, the owner,
is away.

## Read first

1. `CLAUDE.md` (the project rules; they all apply), `docs/GAME_SPEC.md` (especially "Taking a shot": every phone rule
   is written there) and `docs/BUILD_PLAN.md` Phase 5.
2. `docs/PARALLEL_DEVELOPMENT.md`: **your file ownership, rule 5 on ShotController, the shared interfaces and the
   checklist. It overrides anything here.**
3. Roblox's current guidance (your training may be out of date): prefer `UserInputService.PreferredInput` for
   choosing touch versus mouse prompts (it replaces TouchEnabled and LastInputType checks), and the Input Action
   System (InputContext, InputAction) for new gameplay bindings where it fits. You can't reach the Studio MCP's
   `get_best_practices`; read the Roblox docs pages with WebFetch or the web-fetch agent if you need the details.

## Hard limits

- **No Roblox Studio.** Don't call any Roblox Studio MCP tool, connect Script Sync or Rojo, run `tools/Deploy.sh`,
  `tools/ServeSrc.luau`, `tools/StudioDeploy.luau`, `tools/StudioTests.sh` or `tools/BuildTable.luau`, or save a place.
  The device emulator isn't available to you: list every touch check as "needs a Studio check" (Device Simulator,
  exact steps) in your report, and never claim a touch result you haven't seen.
- **The server decides everything.** Touch only produces the same inputs the mouse does (aim, power, spin offset,
  ability target) through ShotController and the existing remotes. No new remote without the lead. No change to
  physics, rules, the shot's feel, cue alignment or any Config gameplay number (the Aim, Shot, Spin sections are the
  lead's: put proposals in the report).
- **ShotController** is protected (Daniel's uncommitted work sits on its `Cue.show` lines in the lead's folder).
  Follow PARALLEL_DEVELOPMENT.md rule 5 exactly: logic in your modules, and in ShotController only the smallest
  calls into them, inside its touch branches. Never edit Cue.luau or Intro.luau.
- PC must behave exactly as today. Every touch path is gated on `Device.isTouch()`.
- Never push to `dev-shubhan` or `main`, merge, rebase or force-push. Commit to `launch-mobile`; `git push origin
  launch-mobile` is fine as a backup.
- You may plan and build multi-file changes inside your own files without waiting: this brief is the approved plan.

## Your tasks, in order (PARALLEL_DEVELOPMENT.md checklist numbers)

1. **#5 `Client/Device.luau` first** (UI codes against it): `isTouch()`, `isPhone()`, `safeArea()`, `changed`. Commit
   it on its own, so the lead can merge it early.
2. **`Shared/TouchGesture.luau`:** the touch shot as a pure state machine with no Roblox services: given touch
   down/move/up in table space, the cue ball, the aim and the locked state, it says what happens: turn the aim, start
   a pull (near the cue ball or the cue while unlocked; anywhere while locked), update the power (the same
   `Shared/Pull` maths as the mouse, cancel zone included), release or cancel, pinch ignored. `tests/touch.spec.luau`
   covers every rule in GAME_SPEC "Taking a shot" for phones.
3. **#2 `Client/TouchControls.luau`:** wire TouchGesture to the screen: drag to aim, pull, the thumb-sized Lock
   button next to the meter, the F (view) button, the touch hints' words from GAME_SPEC, ball in hand by touch
   (drag the cue ball to an allowed spot, tap to put it down; pick it up again within the grab radius), and the
   called pocket for the 8 by tap. Hook it into ShotController per rule 5.
4. **#3 Touch for spin:** SpinSelector opens with a tap and its dot drags with a finger, clear of the pull and Lock.
5. **#4 Touch for items:** tap a slot to use it (ask UI through the report if ItemSlots needs a tap target), and tap a
   ball, a spot or a pocket to pick a target, the nearest one within a finger's reach (in AbilityInput and your
   modules).
6. **#7 Power Shot's 150% pull:** measure in Lune with the table geometry whether a 150% pull fits on a phone held
   sideways and at 1920 × 1080 with the cue ball against a long rail shooting straight across. Report the numbers;
   if it doesn't fit, propose a change for the lead (don't change Config's Aim).
7. **docs/MOBILE.md:** the touch controls as built, what's tested in Lune, and the Device Simulator checklist for the
   lead.

## Checks before every commit

`lune run tests/run`, `selene src`, the type check, and `lune run tools/NativeCheck` (six fingerprints unchanged:
PARALLEL_DEVELOPMENT.md "Testing"). Keep files' line endings; never run StyLua on the whole tree.

## Report

Append each finished task to `docs/agents/MOBILE-REPORT.md` (format in PARALLEL_DEVELOPMENT.md "Reporting").
