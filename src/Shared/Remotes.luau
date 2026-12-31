--!strict
-- Creates (server) or finds (client) every remote. Remote names appear nowhere else.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local folder: Instance
if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes")
end

local function remote(name: string): RemoteEvent
	if RunService:IsServer() then
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = folder
		return event
	end
	return folder:WaitForChild(name) :: RemoteEvent
end

-- For updates that can be dropped, like live aim: the next one replaces any that's lost
local function unreliable(name: string): UnreliableRemoteEvent
	if RunService:IsServer() then
		local event = Instance.new("UnreliableRemoteEvent")
		event.Name = name
		event.Parent = folder
		return event
	end
	return folder:WaitForChild(name) :: UnreliableRemoteEvent
end

return {
	-- client → server: (dirX, dirY, power, cueX?, cueY?, calledPocket?, spinTop?, spinSide?), a direction in table space
	-- and power 0–1 (up to Config.Items.PowerShotMax while the shooter's Power Shot is on),
	-- with ball in hand where the shooter placed the cue ball (nil leaves it where it is, and is the only choice
	-- without it), on the 8 the pocket id called for it, and where the cue strikes the cue ball in ball radii (above +,
	-- right +; nil is the centre), inside Config.Spin.MaxOffset together (TableFlow.readSpin)
	RequestShot = remote("RequestShot"),
	-- server → clients: (table model, shooter, ball in hand, seats, call pocket, groups, balls down, clock ends at,
	-- waiting until), ball in hand being true when the shooter may place the cue ball anywhere, seats the game's players
	-- in turn order (A1, B1, A2, B2, so odd seats are side A; a 2v2 player who left shows as their teammate, and a seat
	-- nobody plays for as false), call pocket true when the shooter is on the 8, groups each side's group by "A" and
	-- "B" (empty while the table is open), balls down the ids of the balls pocketed, clock ends at when the shooter's
	-- shot clock runs out, and waiting until when the game stops waiting for someone to take a free seat, both in the
	-- server's time (workspace:GetServerTimeNow()). Seats with no shooter and no waiting: the game is over and its
	-- result is showing, so nobody shoots. No seats means no game is on the table: the game just ended, the player left
	-- it, or the physics test mode is saying whether testers have ball in hand.
	TurnStarted = remote("TurnStarted"),
	-- server → clients: (table model, text, seconds, tag?), a message for everyone at the table, like a foul, or who won
	-- for anyone near the table who wasn't playing. tag, for Client/GameEvents only: the foul (EightBall's Foul, like
	-- "scratch"), "timeout" or "parried"; nil for any other message
	Banner = remote("Banner"),
	-- server → each player still in a game that's just been decided: (table model, who won and why, winning side, rows,
	-- can rematch, closes at), rows being each seat's { player, side, shots, kept, sunk, bestRun, fouls } in turn order,
	-- can rematch false once someone pressed Leave, and closes at the end screen's close time in the server's time
	GameOver = remote("GameOver"),
	-- client → server: (rematch), true for Rematch and false for Back to lobby, once per game. server → each player still
	-- in the game: (table model, answers), the list of { player, rematch } answers so far
	Rematch = remote("Rematch"),
	-- client → server: (), once this player's scripts are listening. The server answers with TurnStarted for every game
	-- on, and the physics test mode's ball in hand, since what it fired before then may not have reached them.
	ClientReady = remote("ClientReady"),
	-- server → client: (settings, saving), this player's saved settings (SaveData.Settings) once their record is
	-- loaded, and whether changes will be saved: false when it couldn't be loaded, so they last this session only
	PlayerDataLoaded = remote("PlayerDataLoaded"),
	-- client → server: (settings), the whole settings page after a change. The server cleans every field
	-- (SaveData.cleanSettings) and takes one at most every Config.Data.SaveCooldown.
	SaveSettings = remote("SaveSettings"),
	-- server → client: (state), this player's progression after any change (Server/Progression.view): { coins,
	-- abilities owned, loadout, slots, saving, odds { id, chance }, roll cost, prices by ability id (false: not sold),
	-- roll allowed }
	ProgressState = remote("ProgressState"),
	-- client → server: (ids), the loadout to equip, a list of ability ids. Checked (Loadout.check) and refused during a
	-- game
	EquipLoadout = remote("EquipLoadout"),
	-- client → server: (id), a direct unlock of one ability with Coins
	UnlockAbility = remote("UnlockAbility"),
	-- client → server: (), a random ability unlock with Coins
	RollAbility = remote("RollAbility"),
	-- server → client: (result), what a request did: { kind = "unlock" | "roll" | "equip" | "refused", id?, duplicate?,
	-- refund?, why? }. The server decides it before the reveal plays, and the reveal only shows it.
	ProgressResult = remote("ProgressResult"),
	-- server → client: (coins, reasons), the Coins a finished game paid this player and why (Rewards.forGame's why),
	-- the XP it gave (Progress/Levels; 0 for the tutorial), and after a game a summary for the end screen: { levelFrom,
	-- xpTotal, achievements = { { name, coins } }, mastery = { { id, tier } }, boxes }, read back from the saved record
	CoinsEarned = remote("CoinsEarned"),
	-- server → client: (state), this player's cosmetics after any change (Server/Cosmetics.view): owned, equipped,
	-- fresh, boxes held, box odds and prices, today's daily offers and when they end, direct prices
	CosmeticState = remote("CosmeticState"),
	-- client → server: (kind, id?), equip cosmetic `id` in `kind`, or put the kind's default back with no id
	EquipCosmetic = remote("EquipCosmetic"),
	-- client → server: (id, where, requestId), buy cosmetic `id` from "daily" (today's offers) or "direct"; requestId
	-- is the client's own id for this request, so a repeated message buys nothing twice
	BuyCosmetic = remote("BuyCosmetic"),
	-- client → server: (boxId, requestId), buy one box with Coins
	BuyBox = remote("BuyBox"),
	-- client → server: (boxId, requestId), open one of the player's boxes; the server decides and saves the item before
	-- the opening plays
	OpenBox = remote("OpenBox"),
	-- client → server: (ids), the inventory showed these new cosmetics: their "new" marks go
	SeenCosmetics = remote("SeenCosmetics"),
	-- server → client: (result), what a cosmetic request did: { kind = "open" | "buy" | "box" | "equip" | "refused",
	-- id?, box?, duplicate?, refund?, why? }
	CosmeticResult = remote("CosmeticResult"),
	-- client → server: (), play the equipped emote; server → clients: (player, emote id), play it on their character
	PlayEmote = remote("PlayEmote"),
	-- client → server, Studio only: (action, value), the test panel's cosmetics tools (Server/Cosmetics)
	DevCosmetics = remote("DevCosmetics"),
	-- client → server: (), the Leave button. Off the table this player joined, calling off its start, or out of
	-- their game: the server decides which.
	LeaveTable = remote("LeaveTable"),
	-- server → one client: (step, of, tip, note?, ack?, touchTip?), the tutorial's current step number, how many there are, its tip, a
	-- note to show once (the 8's retry, the end), whether it needs an OK, and its tip naming the touch controls for
	-- phones; (nil) when the tutorial is over. client → server: (event), "spinSet",
	-- "viewToggled" or "skip" (display progress only: they can't earn anything), and "ready" once the opening's Play is
	-- pressed. "economySeen" closes the one-time economy pointer for good (it pays nothing). "replayPool" and "replayAbilities" (Training,
	-- in the Play panel) open that course again once the tutorial is done, paying and recording nothing, at most one per
	-- Config.Tutorial.ReplayCooldown. At most one per Config.Tutorial.EventCooldown
	Tutorial = remote("Tutorial"),
	-- client → server: (choice), Quick Play or the Play panel: "1v1" or "2v2" for any table of that mode, or a
	-- table's name. The server picks and checks the table itself (Rules/QuickPlay, TableService). At most one per
	-- Config.Join.PlayCooldown. server → that client: (why), the request was turned down, in words for the player
	PlayRequest = remote("PlayRequest"),
	-- client → server, unreliable: (aim, pull, held, placing, cueX?, cueY?, pocket?), the shooter's live aim at most
	-- Config.Aim.RelayRate times a second: the angle in table space, the pull 0–1, whether the aim is locked or
	-- pulling, whether the cue ball is following the mouse with ball in hand, where they've moved it, and on the 8 the
	-- pocket called. Display only: the shot is checked again when it's asked for.
	AimUpdate = unreliable("AimUpdate"),
	-- server → clients, unreliable: (table model, aim), that shooter's live aim as TableFlow.AimState, to everyone but
	-- the shooter, so anyone in the top-down view sees their cue and aim indicator move
	AimRelay = unreliable("AimRelay"),
	-- client → server: (slot, target?), the shooter uses the item in slot 1 or 2 before their shot, with for Freeze a
	-- ball id, for Oil Slick a spot { x, y } in table space, and for Pocket Block a pocket id
	UseItem = remote("UseItem"),
	-- server → clients: (table model, seat, item, target), an item was used, for the big name and its effect
	ItemUsed = remote("ItemUsed"),
	-- server → the shooter: (table model, slot, why), their item's target was turned down, with why in words, like
	-- "Can't freeze the 8"
	ItemRefused = remote("ItemRefused"),
	-- The storyboard's ability flow (development: Config.Abilities, Items.activate). client → server: (slot), the
	-- shooter activates the ability in slot 1 or 2 they had selected
	ActivateAbility = remote("ActivateAbility"),
	-- client → server: (target), the place for their activated ability: for a Spring Pad the mouse point { x, y } in
	-- table space, which the server snaps to a cushion and checks itself (Items.place)
	PlaceAbility = remote("PlaceAbility"),
	-- client → server: (), the shooter backs out of placing it (Config.Abilities.PlacementCancel)
	CancelAbility = remote("CancelAbility"),
	-- server → clients: (table model, seat, item, waits, clock ends at, animation ends at), an ability was activated:
	-- its use animation plays until `animation ends at` (server time) while the shot clock stops, so the clock now ends
	-- at `clock ends at`; `waits` when it then needs a place
	AbilityActivated = remote("AbilityActivated"),
	-- server → clients: (table model, seat, item, target), the activated ability got its place: for a Spring Pad the
	-- snapped Placement.CushionSpot. Its effect comes in ItemsChanged.
	AbilityPlaced = remote("AbilityPlaced"),
	-- server → clients: (table model, seat, item, refunded), the shooter backed out of placing it, or its shot ended
	AbilityCancelled = remote("AbilityCancelled"),
	-- server → clients: (table model, bars, pops, effects), each seat's item bar in turn order as Items.Bar (its points
	-- and its slots, each an item name or false when empty), pops the { seat, points } earned since the last message,
	-- for each bar's "+4", and the effects on the table now (Simulate.Effects: lists of frozen ball ids, blocked pocket
	-- ids and oil spots { x, y } in table space, and blast). No bars: no game is on, so no bars, slots or effects show.
	ItemsChanged = remote("ItemsChanged"),
	-- server → clients: (table model, winning side "A" or "B", seats, starts at, seconds), the coin flip before a game's
	-- break (GAME_SPEC: Starting a game): seats are the players (or Coach's models) in turn order, A1, B1, A2, B2, so odd
	-- seats are side A, which plays Red, and even ones side B, Blue. The server has already picked the winner, and the
	-- first turn starts `seconds` after `starts at` (server time)
	CoinFlip = remote("CoinFlip"),
	-- server → clients: (table model, starting balls, shot, physics params, effects, serial) to replay, the shot carrying
	-- the cue ball's starting speed the server worked out, effects being what items change about the shot
	-- (Simulate.Effects), and serial the table's next message number (Shared/BallSync.luau)
	ShotStarted = remote("ShotStarted"),
	-- server → clients: (table model, balls at rest, serial, spins?), a shot's result or a fresh rack, with the table's
	-- next message number; a rack adds each ball's spin round the vertical, by id + 1, so screens show its numbers the
	-- same way. Screens apply it only if its number is newer than the last they applied there.
	ShotResolved = remote("ShotResolved"),
	-- server → clients: (table model, pocket id), the shooter's pot off a rail or across the table, for "Nice shot!"
	-- over that pocket
	NiceShot = remote("NiceShot"),

	-- Physics test mode, Studio and the owner only (PhysicsTestAccess). client → server: ()
	TestRack = remote("TestRack"),
	-- client → server: (dirX, dirY, power, cueX?, cueY?, calledPocket?, spinTop?, spinSide?), like RequestShot; the called
	-- pocket is ignored
	TestShoot = remote("TestShoot"),
	-- client → server: (slider name, value). The server keeps each slider's current value as an attribute on
	-- this remote, so every screen shows the same numbers, including players who join later. server → client: ()
	-- when it turned that player's change down, like a pocket size during a game, so their panel shows the kept values.
	TestTune = remote("TestTune"),
	-- client → server: (item name), puts that item in the sender's first empty slot in their game
	GiveItem = remote("GiveItem"),
	-- client → server: (), gives the sender Config.Debug.TestCoins Coins, to test unlocks (Server/Progression)
	TestCoins = remote("TestCoins"),
	-- client → server: (). The server prints the sliders' values, so they show in Studio's Output in any playtest
	-- and under Server in a published server's console (F9)
	TestPrint = remote("TestPrint"),
}
