# Working on Pool! together (Daniel and Shubhan)

Written 2026-12-30, after Daniel reported that our changes weren't in his Studio. That was the sixth time the same old
72-script copy of the game was in the shared place (docs/ACCEPTANCE.md has the history). This page is the one
workflow for both of us. It doesn't need Rojo, though the Rojo switch (docs/SYNC_MIGRATION.md) would make it safer.

## What's true today

| | |
|---|---|
| The place | "Place1", place 86651447194692, experience (universe) 10770532762, a Team Create place owned by user 865213204 |
| Current development | git branch **`dev-shubhan`** on GitHub. `main` stopped on 2026-11-18 and is 149 commits behind: it has 59 scripts, the game has 165 (2027-01-01) |
| How to check a build | the build id (like `2027-01-01 f5ee5bd 261a5793`, a clean stamp by tools/RC.sh), the script count and the fingerprint. On 2027-01-01 a clean dev-shubhan (3ac4c9b) has 165 scripts and fingerprint 286578123 (`perl tools/fingerprint.pl`, as Stamp.sh and Preflight.sh count it). A tree holding Daniel's three uncommitted files gives a different fingerprint. These change with every commit: read the current ones from `bash tools/Preflight.sh`, not from this page |
| Where the id shows | Output's `[Build] client build … all 165 scripts present` line, and a small label in the bottom-left corner in Play, over the gear, for testers only (`Shared/BuildCheck`; players never see it) |

## Why Daniel didn't see the changes (2026-12-30)

- At 20:35 Shubhan's Studio joined the Team Create session. TheWinningDJ was already in it, and it held 72 scripts:
  no BuildInfo, no PremiumLook, no shop or progression.
- Each of the 72 is byte for byte a file from Dec 1–13, and the whole set matches the snapshots from Dec 16, 21 and 22
  exactly. So it's one frozen folder, not new work.
- Shubhan had saved v692 with all 128 scripts, and the session still reported version 692. So the scripts changed
  inside the live session, while TheWinningDJ was in it, and v693 was saved by something other than Shubhan's Studio
  before his v694.
- Every incident so far fits one mechanism: a Studio with Script Sync connected to a local folder stuck at the Dec 13
  state joins the place, and Script Sync makes the place match that folder. Resolving a Script Sync conflict with
  "Keep Disk version" (ARCHITECTURE's rule, which is only right when the disk is current) does exactly that. Team
  Create then shows it to everyone, and a save or an autosave stores it.
- **Not yet proven from Daniel's side:** the folder his Script Sync points at, its branch and its date, and who saved
  v693 (File → Version History names who saved each version). "Check your build" below collects that.
- **Edit mode versus Play:** the premium look, the city, the snow and every screen are built by client code when
  Play starts. Edit mode shows only the plain place: the deck, the 12 tables and the rooftop, with no premium
  materials, sunset light, city or Christmas dressing. `Config.Environment.Look` is `"Premium"` on dev-shubhan (a
  development variant waiting on Daniel's OK), and Workspace's `Environment` attribute ("Standard" or "Premium")
  overrides it. It's unset in the place.

## Caught live (2026-12-30, 20:45)

- 20:45:18: Output logged "TheWinningDJ joined live editing session".
- 20:45:21: five files on Shubhan's disk (Hud, Main.local, ShotController, TableView, Config) became exactly the
  stale 72-script set's versions. This PC's Script Sync had reconnected when the place was reopened at 20:40, and it
  wrote the session's scripts over disk. Saved in `PoolHangout-Validation/sync-20261230/damaged-2045`, then
  restored from git and the session's first snapshot.
- 20:52:03: Shubhan's Studio was kicked from the live scripting session ("Server received illegal atomic
  operation").

So the stale scripts arrive from TheWinningDJ's Studio within seconds of it joining. Still unknown: whether they come
from his Script Sync folder or from old script drafts in his Studio. "Check your build" below answers that. Until
then, the shared place is not deployed to or saved, and nobody keeps Script Sync connected.

## One deployment owner

`tools/DEPLOY_OWNER` names the only person who puts scripts into the shared place, and `tools/Deploy.sh` refuses
anyone else, and any worker worktree. To hand over: the owner disconnects Rojo or Script Sync, edits the file,
commits and pushes, and the new owner pulls. Everyone else works on disk and in git only, with Script Sync off.

## Studio edits (getting Daniel's Studio-made code into git)

A deploy overwrites Studio's scripts with git's, so code written in Studio must reach git first:
1. File → Save to File As… → a `.rbxl` anywhere outside the repo. This only saves a copy: the cloud place is
   untouched.
2. `lune run tools/StudioDiff <that file> --search ../PoolHangout-Validation --export ../studio-capture`. It lists
   every script that's new work (in no commit or backup) and writes each one to `../studio-capture/`.
3. Copy the ones you mean into `src/`, check them with `git diff`, and commit them on your own branch
   (`git switch -c daniel-<topic>`). Push it, and the deployment owner merges it.
4. Only then deploy. Deploy.sh refuses while Studio holds new work, so nothing can be lost by accident.

Better still: edit code on disk (VS Code or any editor) and let the deploy carry it in.

Daniel's uncommitted Cue, Intro and ShotController edits exist only in Shubhan's working tree, with a copy, a diff and
checksums in `PoolHangout-Validation/daniel-wip-20261230`. They're deployed with every build from that tree, so on
any other computer Deploy.sh sees Studio's copies as new work and refuses until Daniel decides what to commit.

## The rules

1. **Code lives in git on `dev-shubhan`.** Studio's copy of the scripts is a copy, and so is every cloud version.
2. **Before opening the place, bring your folder up to date.** In the folder Script Sync uses:
   `git fetch`, `git status`, then `git switch dev-shubhan` and `git pull`. If `git status` lists your own changes,
   commit them or `git stash` first. Never discard them, and never pull with uncommitted changes you haven't looked at.
3. **Run `bash tools/Preflight.sh` before connecting Script Sync** (it needs Git Bash on Windows). It fails if you're
   on main, behind GitHub, missing files, or holding an older commit's version of a file. Don't connect on a FAIL.
4. **Not sure your folder is current? Leave Script Sync off.** You can still play, build and test. Script edits made
   in Studio with sync off are lost at the next deploy, so make code changes on disk.
5. **On a Script Sync conflict (the red mark), choose "Keep Disk version" only after step 3 passed on your computer
   today.** Otherwise disconnect and ask the other person. Never "Keep Studio version" unless Studio holds work that
   isn't on any disk.
6. **One person syncs at a time.** Two Script Syncs on different working trees overwrite each other's Studio scripts
   (and two-way sync then writes over a disk). Whoever isn't syncing keeps Script Sync disconnected.
7. **Before saving the place to the cloud:** play once and read the `[Build]` line. It must say "all 165 scripts
   present" (or whatever count the latest stamp has) with the same id the other person sees. Don't save a session
   showing no `[Build]` line, an older id, or "scripts MISSING".
8. **Claude's side:** only the lead session in the main checkout deploys, through `tools/Deploy.sh` (or ServeSrc and
   StudioDeploy until Rojo is switched on), then `tools/StudioPreflight.luau`, a Play check and the save. The version
   number and fingerprint go in the report. Never reopen the place while TheWinningDJ is in the session with
   Script Sync connected here.

## Checking that we run the same build

- Both open the place, press Play and read Output's `[Build]` line, or the label bottom left. The same id and "all N
  scripts present" on both means the same scripts.
- For the exact fingerprint, run `tools/StudioPreflight.luau` in the command bar (View → Command Bar, paste, Enter).
  It must PASS with the fingerprint that `bash tools/Preflight.sh` prints from the committed branch.
- Team Create keeps one live session while anyone is in it: reopening the place rejoins that session, not the saved
  version. To be sure a saved version is good, everyone leaves, and one person opens the place fresh and checks the
  `[Build]` line.

## Check your build (Daniel, about 5 minutes)

1. In Studio, with the place open: View → Output, then press Play. Find the line starting `[Build] client`. Copy it,
   or write "no [Build] line". Stop Play.
2. Right-click ServerScriptService's `Server` folder → is there a Script Sync entry, and which folder on your computer
   does it point to? Write down the path, and whether it shows a red mark.
3. File → Version History (or the Creator Dashboard → the place → Version History): who saved versions 693 and 694,
   and when?
4. In a terminal in that folder: `git branch --show-current`, `git log -1 --format="%h %ci"` and `git status --short`.
   Send all three outputs. Don't change anything yet.
5. Then, with Studio closed: commit or stash anything `git status` showed, `git switch dev-shubhan`, `git pull`,
   and `bash tools/Preflight.sh`. On PASS reopen the place, and step 1 should show the id Shubhan sees.

## A local test place (the lead's, while the shared place is unsafe)

Found 2026-12-30: a test place that never touches the shared session or the cloud. Studio's start page, the
Baseplate template, opens as a new unpublished place (`game.PlaceId` 0, no Team Create, no Script Sync), so nothing
can overwrite it and nothing in it reaches anyone. It isn't saved: rebuild it each time, about 5 minutes.

1. Close the shared place (`close_place`), then `open_place` the Baseplate template (place 95206881). Check
   `game.PlaceId == 0` before anything else.
2. `lune run tools/ServeSrc <abs path to src> 80`, and a copy of `tools/BuildTable.luau` and
   `tools/BuildRooftop.luau` in a scratch folder's `Server/` served on port 81 (ServeSrc serves only
   Server/Client/Shared).
3. In Edit: make the three synced folders and `Workspace.Tables`; run BuildTable then BuildRooftop by loadstring
   from port 81; deploy src with tools/StudioDeploy's body (create, update, remove).
4. Play: both [Build] lines say "all N scripts present". Differences from the real place: R15 avatars (the avatar
   setting is a game setting), a plain cylinder cue (no CueTemplate), Lighting.Technology as the template has it.
   Fine for rules, UI and flow; not for a look review.

First run (2026-12-30, build ad95770+3, 148 scripts): the opening, the tutorial room and Skip, Table1 against Coach,
the coin flip, a break by real mouse input with the cinematic camera, the next turn: 0 errors, 0 warnings on the
server and the client.
