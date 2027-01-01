# Stale scripts in the place: prevention and recovery

One page for both collaborators (P26, 2027-01-01). It consolidates ACCEPTANCE.md's incident history, COLLABORATION.md,
SYNC_MIGRATION.md, ARCHITECTURE's "Script Sync and the place" and "Deploy preflight", and the BUILD_PLAN Status
entries from Dec 12-30. Those stay as the detailed record; this is the procedure.

## What happens

Between Dec 12 and Dec 30 the shared place's scripts became an old copy seven times: Dec 12, 13, 21, 22, 25, 26-27
and 30. From Dec 21 on it was the same 72-script set from Dec 12/13 each time. More than once it arrived within
seconds or minutes of a collaborator's Studio joining Team Create. (Dec 14's damage was an interrupted subagent, not
a stale copy.)
Script Sync is **two-way**:
- a Studio whose Script Sync points at an old folder makes the place match that folder;
- Team Create shows it to everyone in the session, and any save or autosave stores it;
- the next Studio with Script Sync connected can then write it over its own `src/`.

Each time, `src/` was restored from git and the snapshots with nobody's work lost. Proven so far: the stale copy is one frozen folder (every file matches an old commit or snapshot).
Not yet proven: which computer it comes from. Daniel's "Check your build" in COLLABORATION.md answers that.

## The safeguards (checked against the code on 2027-01-01)

| Safeguard | What it does | Checked |
|---|---|---|
| `Shared/BuildInfo` + `Shared/BuildCheck` | Every build carries its id, script count and fingerprint. At startup Output prints `[Build] … all N scripts present` or names the missing ones; testers also see the id bottom left | Yes. It's 165 scripts now. COLLABORATION.md's "128" and "753958263" are the Dec 30 build's and are out of date |
| `tools/Preflight.sh` | Fails on: main; behind GitHub; a deleted file under `src/`; a nested `src/X/X`; BuildInfo stale; and **any changed file that is exactly an older commit's version** (the signature of every stale copy). Read-only except `git fetch` | Yes, all six checks are in the script |
| `tools/StudioPreflight.luau` | In Studio: the scripts match the BuildInfo they carry, and the same fingerprint as Preflight.sh; nothing disabled, duplicated or stray; 12 tables with Felt, Seats and Mode; the rooftop and a spawn | Yes |
| `tools/Snapshot.sh` | Copies `src/`, `tests/`, the uncommitted diff and HEAD to `../PoolHangout-Validation/snapshots/`, and keeps the newest 20 | Yes |
| `tools/Deploy.sh` + `tools/DEPLOY_OWNER` | The only sanctioned deploy. It refuses: in any worker worktree; anyone but the owner (Shubhan Poojari); on a Preflight FAIL; on unpushed commits; uncommitted `src/` files other than Daniel's three and BuildInfo; a Studio list over 15 minutes old; new work in Studio (`tools/StudioDiff`); a `rojo build` different from `src/` | Yes, every refusal is in the script |
| Rojo (`default.project.json`, `rokit.toml` rojo 7.8.1) | One-way, disk to Studio. It keeps the `.local.luau`/`.server.luau` rules and ignores Studio-only instances | Prepared, **not switched on** (waits on Daniel, DECISIONS row 13) |
| `tools/ServeSrc.luau` + `tools/StudioDeploy.luau` | Claude's one-way deploy through the MCP until Rojo: dry run first, never deletes | Yes |

What none of these can do is stop a save or a two-way sync. They detect. Only one-way (Rojo) prevents.

## Opening the same latest build, both of us, without Script Sync overwriting it

Until Rojo is switched on:
1. **Close Studio.** In the repo folder: `git fetch`, `git status` (commit or stash anything listed, never discard
   it), `git switch dev-shubhan`, `git pull`.
2. **Run `bash tools/Preflight.sh`.** Don't go on after a FAIL.
3. **Open the place with Script Sync disconnected** (right-click Server, Client and Shared → Script Sync → stop
   syncing, if it's connected). Script Sync stays off for both of us. Nobody edits scripts in Studio: code is edited on
   disk and goes in through the deploy.
4. **Only the deployment owner deploys** (`tools/Deploy.sh`, or ServeSrc + StudioDeploy), then runs
   `tools/StudioPreflight.luau`, plays once and saves.
5. **Everyone else checks, never deploys.** Press Play, open Output and read the `[Build]` line: the same id as the
   owner's and "all N scripts present". For the exact match, run `tools/StudioPreflight.luau` from the command bar:
   PASS, with the fingerprint Preflight.sh printed.
6. **To be sure a saved version is good,** everyone leaves the Team Create session. Then one person opens it fresh
   and checks step 5. Team Create keeps a live session while anyone is in it, so a reopen rejoins it rather than the
   saved version.

After the Rojo switch (SYNC_MIGRATION.md "The switch"), steps 3-4 become: the owner connects Rojo through
`tools/Deploy.sh --serve`, and nobody else connects anything.

## Recovery: the place holds a stale copy

Signs: no `[Build]` line, an older id, "scripts MISSING", StudioPreflight FAIL, Preflight's rollback FAIL, or
features that were there yesterday are gone (no intro, no shop).

1. **Don't save the place.** Disconnect Script Sync on every computer.
2. **`bash tools/Snapshot.sh`** to keep `src/` as it is now, damaged or not.
3. **Check disk:** `bash tools/Preflight.sh`. A rollback FAIL names each file that became an old commit's version.
4. **Sort every changed file.** If it's exactly an old commit's or a snapshot's copy, it's stale and safe to restore.
   If it's in no commit or snapshot, it's someone's new work: keep it aside and ask them. `tools/StudioDiff` does this
   for a place file or a SyncStudio printout, and `--export` writes new work out.
5. **Restore disk:** `git checkout HEAD -- <each stale file>` (or `-- src` when everything is stale). Then put back any
   uncommitted work from the newest good snapshot, Daniel's Cue, Intro and ShotController included.
6. **Put git's scripts back into Studio** with the one-way deploy (the deployment owner only): ServeSrc + StudioDeploy
   or Deploy.sh. Never "Keep Disk version" from a folder that hasn't passed Preflight today, and never "Sync to…" from
   a Studio folder.
7. **Check:** `bash tools/Preflight.sh` and `tools/StudioPreflight.luau`, both PASS with the same fingerprint, and a
   Play check of the `[Build]` line on the server and the client.
8. **Save the place,** write the cloud version number down, and tell whoever's computer brought the old copy to run
   steps 1-2 of "Opening the same latest build" before they open Studio again.

## Out of date elsewhere (for the doc owners)

- COLLABORATION.md "What's true today" and "The rules" 7: the script count (128) and fingerprint (753958263) are the
  Dec 30 build's. Read the current ones from `src/Shared/BuildInfo.luau` (165 scripts at 3ac4c9b) or Preflight.sh's
  output, rather than a number in a doc.
- COLLABORATION.md "Where the id shows" says top left, and ACCEPTANCE.md says the same. BuildCheck now puts the label
  bottom left, over the gear (moved 2026-12-31).
- SYNC_MIGRATION.md's "129 scripts" in the dry run is also the Dec 30 count. Re-run the dry run before the switch, as
  it says.
