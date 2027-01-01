# Getting scripts into Studio without stale overwrites

Written 2026-12-25 (Shubhan's sync recovery brief), after the third stale-copy incident (docs/ACCEPTANCE.md). Nothing
here is switched on yet: the Rojo migration needs Daniel's OK (CLAUDE.md: ask before adding third-party code or
changing how the place is built).

## Root cause

Roblox's Script Sync is **two-way**. Every cloud save, by anyone, stores the scripts that person's Studio holds. When a
collaborator's Studio has an old copy (its folder is behind git, or it isn't syncing at all) and the place is saved,
the old scripts go into the cloud place. The next Studio that opens it gets them, and if its Script Sync then resolves
towards Studio, it writes them over `src/`. All three incidents (12-21, 12-22, 12-25) brought in the same 72-script
set from before 12-21, so it's one old folder on one computer.

Detection (BuildCheck, StudioPreflight, the watcher) only notices; it can't stop a save or a sync. A stale copy can't
even warn about itself, since it's the old code: the 72-script set has no BuildCheck. **The fix is a one-way flow:
git → Studio, never Studio → disk.**

## The options

| | Direction | Stops Studio writing over `src/` | Install | Who runs it |
|---|---|---|---|---|
| Script Sync (today) | both ways | No | built in | everyone |
| **Rojo** (recommended) | disk → Studio only (two-way sync is off by default) | Yes | Rojo CLI + Studio plugin | each person who edits code |
| ServeSrc + StudioDeploy (built today) | disk → Studio only | Yes | nothing (Lune is already here) | Claude, through the MCP |

## Rojo: what the prototype showed

The prototype is in `../PoolHangout-Validation/rojo-proto/` (Rojo 7.8.1 through Rokit); the project isn't changed.

- **Our layout works as it is,** with one sync rule. Rojo calls a LocalScript `*.client.luau`; ours is
  `Main.local.luau`, which Rojo would otherwise make a ModuleScript called `Main.local`. The rule
  `{"pattern": "*.local.luau", "use": "clientScript", "suffix": ".local.luau"}` fixes it, so no file is renamed and
  Script Sync keeps working until the switch.
- **Same tree:** Rojo's sourcemap has the same 119 scripts, paths and classes as Studio after the recovery
  (`rojo-classes.txt` against SyncStudio's list: no difference).
- **Same source:** a place built by `rojo build` gives the same fingerprint as disk (118 scripts, 514399866 at the
  time), checked with Lune's place reader.
- **Client, Server, Shared:** the project maps `ServerScriptService.Server`, `StarterPlayer.StarterPlayerScripts.Client`
  and `ReplicatedStorage.Shared` to `src/Server`, `src/Client` and `src/Shared`, like Script Sync.
- **Models and assets:** Rojo only manages the three folders in the project file. The tables, the rooftop, Lighting
  and everything else stay in the place file, untouched. Inside the three folders it removes anything not on disk,
  which is what we want (a stray script someone added in Studio goes).
- **Team Create:** the plugin works in Team Create. What it writes replicates to everyone in the session like any edit.
  A cloud save still stores the scripts, but a stale save can no longer reach anyone's `src/`, and the next Rojo
  connect puts git's scripts back. Only connect from a checkout that's up to date (below).
- **Windows and macOS:** Rojo and Rokit run on both; `rokit.toml` pins the same version for Daniel and Shubhan, and
  the project file uses forward slashes.
- **Outdated local files:** Rojo pushes whatever is on that computer's disk. An old checkout connected to Rojo would
  push old scripts into Studio, the same failure from the other side. So connecting goes through `tools/Preflight.sh`,
  which fails when the branch is behind GitHub. This makes it much less likely; it doesn't make it impossible.
- **The MCP:** unchanged. execute_luau, playtests, screenshots and the preflights work the same.
- **Uncommitted work:** Rojo serves the working tree, so Daniel's uncommitted Cue/Intro/ShotController go into
  Studio from his disk, and mine from mine. Two people connected at once on different working trees would overwrite
  each other's Studio scripts (never their disks). Rule: one person connected at a time, or both on the same commit.

## Migration (prepared 2026-12-30; switching on needs Daniel's OK)

**Prepared and tested, not active in the shared place:**
- `default.project.json` at the repo root: the three folders, the `.local.luau` and `.server.luau` rules, and
  `$ignoreUnknownInstances` on every node, so Rojo leaves alone anything in Studio that isn't on disk. It must stay at
  the root: Rojo only applies sync rules to files under the project file's own folder, so a project file elsewhere
  turns `Main.local.luau` into a ModuleScript (found while testing).
  `rojo = "rojo-rbx/rojo@7.8.1"` is pinned in `rokit.toml`.
- `rojo build` gives exactly `src/`: 129 scripts on 2026-12-30 (165 on 2027-01-01), every path, class and source
  equal (`tools/StudioDiff`).
- `tools/StudioDiff.luau` takes what Studio holds (a `tools/SyncStudio.luau` printout, or a place file) and sorts each
  difference from disk. **Stale** means an older commit's or a backup's copy, safe to overwrite. **New work** means
  it's in no commit or backup, and the deploy is refused; `--export` writes such scripts out of a place file. It also
  refuses on anything inside a synced folder that isn't a script or a folder (SyncStudio prints those as `ODD`).
  Tested on the stale 72-script set (all stale, safe), the same set with one invented Studio edit (refused and
  exported), and the live place (no changes).
- `tools/Deploy.sh <studio list or place file> [--serve]` is the only sanctioned way to start Rojo. It refuses:
  - in a worker worktree, or when you aren't `tools/DEPLOY_OWNER`;
  - when tools/Preflight.sh fails (main, behind GitHub, a file rolled back to an older commit, BuildInfo stale);
  - on an unpushed commit, or anything uncommitted under `src/` besides Daniel's three files and BuildInfo;
  - on a missing Studio list, or one more than 15 minutes old;
  - on new work in Studio, or a `rojo build` that differs from `src/`.
  Then it snapshots `src/` and serves. On 2026-12-30 it refused as it should: the preflight's rollback check caught
  five stale files Script Sync had just written over disk.
- **Dry run** against the live place, 2026-12-30: Studio and disk 129 scripts each (the Dec 30 count; `src/` has 165
  on 2027-01-01, so the dry run must be re-run before the switch), create 0, update 0, nothing that
  isn't a script or a folder in the synced folders, so connecting would change nothing. That printout came after the
  20:45 overwrite: it shows Studio matched disk at that moment. The rollback check is what clears disk itself.
  Re-run both before switching.

**The switch (one person, with Daniel out of the session or with his Script Sync off):**
1. Both computers: Studio closed, `bash tools/Snapshot.sh`, commit or stash everything, `git switch dev-shubhan`,
   `git pull`, `rokit install`, `rojo plugin install`.
2. Open the place. Right-click Server, Client and Shared → Script Sync → stop syncing. Leave their contents.
3. Run `tools/SyncStudio.luau` (command bar or MCP), save its printout, then `bash tools/Deploy.sh <file> --serve`.
4. Studio: Plugins → Rojo → Connect. The patch must only add or update what Deploy.sh listed and remove nothing.
   Otherwise Abort.
5. `tools/StudioPreflight.luau` PASS with Deploy.sh's fingerprint, a playtest, then save to the cloud.
6. Update CLAUDE.md "Where code lives", ARCHITECTURE "Script Sync and the place" and the hooks.

**Rollback:** in Rojo, Disconnect (Studio keeps the scripts as they are, Rojo removes nothing on disconnect). If a
deploy went wrong, File → Version History → restore the last good version (v694 on 2026-12-30), or redeploy from git
with ServeSrc + StudioDeploy. Script Sync can be reconnected as before (right-click each folder → Sync with Directory
→ `src`), but only from a checkout that passes tools/Preflight.sh. Nothing outside the three folders is ever touched.

## Until then

- **Claude deploys** with `lune run tools/ServeSrc <abs path to src> 80`, then `tools/StudioDeploy.luau` in an Edit
  execute_luau (a dry run first). It only writes into Studio, checks every script after writing and never deletes. It
  needs `localhost` in the Studio assistant's HTTP allowlist (Start Page → Background agents → Permissions; approved
  2026-12-25).
- **Everyone, before a playtest that counts, a commit or a cloud save:** `bash tools/Preflight.sh`, then
  `tools/StudioPreflight.luau` in Studio. Both must PASS with the same fingerprint (docs/ARCHITECTURE.md "Deploy
  preflight").
- **The other computer:** close Studio, `git pull` the branch in the folder Script Sync points at (or stop Script Sync
  there), and only then reopen the place.
