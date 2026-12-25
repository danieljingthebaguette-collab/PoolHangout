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

## Migration (not done; needs Daniel's OK)

1. `bash tools/Snapshot.sh`, commit or stash everything, and both computers `git pull`.
2. Add `rojo = "rojo-rbx/rojo@7.8.1"` to `rokit.toml` and the prototype's `default.project.json` at the repo root
   (paths `src/Server`, `src/Client`, `src/Shared`, with the sync rule). Each person: `rokit install`, then
   `rojo plugin install` (or the Rojo plugin from the Creator Store, the same version).
3. In Studio: right-click Server, Client and Shared → Script Sync → stop syncing. Leave their contents.
4. `bash tools/Preflight.sh && rojo serve`. In Studio: Rojo plugin → Connect, read the patch it shows, accept.
5. Run `tools/StudioPreflight.luau` (PASS, fingerprint equal to Preflight.sh's), playtest, save the place.
6. Update CLAUDE.md "Where code lives", ARCHITECTURE "Script Sync and the place" and the hooks
   (`tools/Sourcemap.luau` can become `rojo sourcemap`).

**Rollback:** disconnect Rojo and remove the plugin, delete `default.project.json`, then reconnect Script Sync
(right-click each folder → Sync with Directory → `src`, choose Keep Disk version). Nothing outside the three folders
ever changed, so the place needs nothing else.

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
