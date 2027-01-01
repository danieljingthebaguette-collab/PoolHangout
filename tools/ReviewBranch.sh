#!/usr/bin/env bash
# The lead's first gate before merging a worker branch (docs/PARALLEL_DEVELOPMENT.md "Integration"): lists every file
# the branch changed since it left dev-shubhan and refuses any that its agent doesn't own, and any protected file.
#   bash tools/ReviewBranch.sh launch-ui ui
#   bash tools/ReviewBranch.sh launch-mobile mobile
#   bash tools/ReviewBranch.sh launch-production production
# Exit 0: every file is the agent's. Exit 1: the list of files to send back. Read-only.
set -uo pipefail
cd "$(dirname "$0")/.."
branch="${1:?branch}"
agent="${2:?ui, mobile or production}"
base=$(git merge-base dev-shubhan "$branch")

# Never from a worker (rule 4); ShotController is checked separately for Mobile (rule 5)
protected='^(src/Client/(Cue|Intro)\.luau|src/Shared/(Physics/|Rules/|Pull\.luau|Remotes\.luau|BuildInfo\.luau|BuildCheck\.luau)|tests/run\.luau|default\.project\.json|tools/|\.claude/|CLAUDE\.md|docs/(GAME_SPEC|BUILD_PLAN|ARCHITECTURE|COLLABORATION|SYNC_MIGRATION|PARALLEL_DEVELOPMENT)\.md|docs/agents/(queue\.json|DASHBOARD\.md|UI\.md|MOBILE\.md|PRODUCTION\.md))'
case "$agent" in
ui)
	owned='^(src/Shared/Theme\.luau|src/Client/(Ui|Panel|Hud|TopBar|ShotClock|Tray|PowerMeter|Banner|Card|Hints|ItemSlots|ItemIcons|ItemName|LeaveButton|LobbyButtons|LevelCard|AbilitiesPanel|AbilityShop|AbilityReveal|ShopPanel|CosmeticShop|CosmeticIcons|CosmeticLooks|CosmeticPreview|InventoryPanel|ProfilePanel|PlayPanel|EndScreen|EconomyTip|RewardReveal|BoxReveal|BoxModel|CoinFlip|NiceShot|OwnBalls|TurnArrow|FeetRings|TableSigns|Effects|ItemEffects|AimIndicator|SettingsPanel|UiScale|DeviceStub|Phone[A-Za-z]*|KitMaths|HudMaths|EndLines|Moments|BigMoment|Headshot|Shake|EffectMaths|FloorArrows|HandCues|OpenTable|Motion|MotionMaths|GameFeel|Feel[A-Za-z]*|GoalText|NextUp|RevealSlot|FloorChevrons|SeatedCue|[A-Z][A-Za-z]*Ui)\.luau|tests/(ui|layout|phone|hud|tray|chevron|endscreen|kitmaths|hudmaths|endlines|moments|effectmaths|opentable|motionmaths|feel|goaltext|revealslot)[a-z]*\.spec\.luau|docs/(STYLE|VISUAL_HANDOFF|MODELS)\.md|docs/agents/(UI-REPORT|REVIEW-[A-Z0-9-]*)\.md)$'
	;;
mobile)
	owned='^(src/Client/(Touch[A-Za-z]*|Device|SpinSelector|Slider|AbilityInput|ShotController|EffectLevel)\.luau|src/Shared/(Touch[A-Za-z]*|EffectBudget)\.luau|src/Shared/Config\.luau|tests/(touch|device|effectbudget)[a-z]*\.spec\.luau|docs/MOBILE\.md|docs/agents/(MOBILE-REPORT|REVIEW-[A-Z0-9-]*)\.md)$'
	;;
production)
	owned='^(src/Server/(PlayerData|Progression|Cosmetics|TestStore|Fixtures|Analytics[A-Za-z]*)\.luau|src/Shared/(SaveData|PhysicsTestAccess|Release[A-Za-z]*)\.luau|src/Shared/Progress/.*\.luau|src/Client/(Progress|CosmeticStore|Settings)\.luau|src/Shared/Config\.luau|tests/(server[a-z]*|savedata|savestore|progress|cosmetics|achievements|levels|mastery|loadoutitems|release|security|economy|analytics|balance|goals)[a-z]*\.spec\.luau|tests/serverharness\.luau|docs/(DECISIONS|PROGRESSION|ACCEPTANCE|RELEASE_BLOCKERS|RELEASE)\.md|docs/agents/(PRODUCTION-REPORT|REVIEW-[A-Z0-9-]*)\.md)$'
	;;
*)
	echo "agent must be ui, mobile or production"
	exit 2
	;;
esac

bad=0
echo "$branch ($agent) since $(git rev-parse --short "$base"): $(git rev-list --count "$base..$branch") commit(s)"
while IFS= read -r f; do
	[ -n "$f" ] || continue
	if echo "$f" | grep -Eq "$protected"; then
		echo "  REFUSE  $f (protected)"
		bad=$((bad + 1))
	elif echo "$f" | grep -Eq '^(src/Client/|tests/)' && ! git cat-file -e "$base:$f" 2>/dev/null; then
		echo "  ok      $f (new file)"
	elif echo "$f" | grep -Eq "$owned"; then
		echo "  ok      $f"
	else
		echo "  REFUSE  $f (not $agent's)"
		bad=$((bad + 1))
	fi
done < <(git diff --name-only "$base" "$branch")

# Config is shared by section (rule 6): show which top-level sections the branch touched, for the lead to check
if git diff --name-only "$base" "$branch" | grep -q '^src/Shared/Config\.luau$'; then
	echo "  Config sections touched (must be the agent's own):"
	git diff -U0 "$base" "$branch" -- src/Shared/Config.luau | grep -E '^@@' | sed -E 's/^@@[^@]*@@ ?/    near: /' | sort -u
fi
# Mobile's ShotController changes must stay off Daniel's lines (rule 5)
if [ "$agent" = mobile ] && git diff --name-only "$base" "$branch" | grep -q 'ShotController'; then
	if git diff "$base" "$branch" -- src/Client/ShotController.luau | grep -E '^[-+]' | grep -Eq 'cue\.part|Cue\.show'; then
		echo "  REFUSE  ShotController diff touches cue.part / Cue.show lines (Daniel's edit)"
		bad=$((bad + 1))
	else
		echo "  ok      ShotController diff stays off Daniel's lines; read every hunk before merging"
	fi
fi
[ $bad -eq 0 ] && echo "OWNERSHIP OK" || echo "OWNERSHIP REFUSED: $bad file(s)"
exit $((bad > 0))
