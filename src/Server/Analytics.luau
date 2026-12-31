--!strict
-- Where new players stop (BUILD_PLAN Phase 4): counts for the Creator Dashboard's funnels through AnalyticsService.
-- Off until Daniel agrees (Config.Data.Analytics), and never from Studio. It only reports: nothing in the game waits
-- on it or reads it, and a failed call is dropped.
--
-- Two kinds of funnel, because Roblox counts every step before a logged one as done: with the tutorial's steps in the
-- same funnel, a player who skipped it and then played a game would show as having finished every step.
-- * The onboarding funnel (Analytics.ONBOARDING), once per player: joined, tutorial over (finished or skipped), first
--   game started, first game finished, second game started.
-- * One funnel per tutorial course (Analytics.COURSES), each step logged as it's finished; and the custom event
--   TutorialEnded, valued with how many steps were done, saying which course and whether it was finished or skipped.
--
-- "First" and "second" come from the real games in the player's saved record (stats.realGames: finished, not short, left
-- or idle). Not stats.games, which counts the tutorial's game against Coach too. A player who leaves halfway through
-- their first game starts their first again; Roblox keeps only the first time a player reaches a step. No personal
-- data is sent: only the Player, step numbers and these names.

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local AbilityTutorial = require(ReplicatedStorage.Shared.Rules.AbilityTutorial)
local Tutorial = require(ReplicatedStorage.Shared.Rules.Tutorial)
local Match = require(script.Parent.Match)
local PlayerData = require(script.Parent.PlayerData)

local Analytics = {}

export type Course = "pool" | "abilities"

-- The onboarding funnel's steps, in order. Never renumber one that's live: the dashboard would mix the two meanings.
Analytics.ONBOARDING = { "Joined", "Tutorial over", "First game started", "First game finished", "Second game started" }
local JOINED, TUTORIAL_OVER, FIRST_STARTED, FIRST_FINISHED, SECOND_STARTED = 1, 2, 3, 4, 5

-- Each course's funnel and its steps' names, from the first-join courses themselves, so they can't drift apart
local function ids(steps: { any }): { string }
	local list = {}
	for _, step in steps do
		table.insert(list, step.id)
	end
	return list
end
Analytics.COURSES = {
	pool = {
		funnel = "Tutorial",
		steps = ids(if Config.Tutorial.FirstPoolCourse == "essential" then Tutorial.ESSENTIAL_STEPS else Tutorial.STEPS),
	},
	abilities = {
		funnel = "AbilityTutorial",
		steps = ids(
			if Config.Tutorial.FirstAbilityCourse == "basic" then AbilityTutorial.BASIC_STEPS else AbilityTutorial.STEPS
		),
	},
} :: { [string]: { funnel: string, steps: { string } } }

Analytics.ENDED = "TutorialEnded"

-- Each player's course under way: its funnel session, and the steps finished so far
type Session = { course: Course, id: string, done: number }
local sessions: { [Player]: Session } = {}

local function on(): boolean
	return Config.Data.Analytics and not RunService:IsStudio()
end

-- Sends one event on its own thread, so nothing waits for it and a failure stops nothing
local function log(send: () -> ...any)
	task.spawn(function()
		local ok, problem = pcall(send)
		if not ok then
			warn(`[Analytics] dropped an event: {problem}`)
		end
	end)
end

local function onboarding(player: Player, step: number)
	log(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, Analytics.ONBOARDING[step])
	end)
end

-- Real games this player has finished; nil while their record isn't loaded, or is a stand-in for one that couldn't
-- be, since a returning player would then look new
local function gamesFinished(player: Player): number?
	local record, saving = PlayerData.get(player)
	return if record and saving then record.stats.realGames else nil
end

-- A first-join course has finished `done` of its steps (Server/TutorialService, never for a replay). Steps passed
-- together are each logged.
function Analytics.tutorialStep(player: Player, course: Course, done: number)
	if not on() then
		return
	end
	local info = Analytics.COURSES[course]
	local session = sessions[player]
	local current: Session = if session and session.course == course
		then session
		else { course = course, id = HttpService:GenerateGUID(false), done = 0 }
	sessions[player] = current
	for step = current.done + 1, math.min(done, #info.steps) do
		current.done = step
		log(function()
			AnalyticsService:LogFunnelStepEvent(player, info.funnel, current.id, step, info.steps[step])
		end)
	end
end

-- A first-join course ended: `finished`, or skipped. Not called when the player left or timed out of it.
function Analytics.tutorialEnded(player: Player, course: Course, finished: boolean)
	if not on() then
		return
	end
	if finished then
		Analytics.tutorialStep(player, course, #Analytics.COURSES[course].steps)
	end
	local session = sessions[player]
	local done = if session and session.course == course then session.done else 0
	local how: string = if finished then "finished" else "skipped"
	sessions[player] = nil
	log(function()
		AnalyticsService:LogCustomEvent(player, Analytics.ENDED, done, {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = course :: string,
			[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = how,
		})
	end)
	-- The pool course is the tutorial a new player must get past; the ability course follows it
	if course == "pool" then
		onboarding(player, TUTORIAL_OVER)
	end
end

-- A real game started, not the tutorial's: its players, with no Coach among them
function Analytics.gameStarted(players: { Player })
	if not on() then
		return
	end
	for _, player in players do
		local games = gamesFinished(player)
		if games == 0 then
			onboarding(player, FIRST_STARTED)
		elseif games == 1 then
			onboarding(player, SECOND_STARTED)
		end
	end
end

local function finished(result: Match.Finished)
	if not on() or result.bot then
		return
	end
	-- After Server/Progression has counted this game (if it was a real one), whichever of the two hears of it first
	task.defer(function()
		for _, seat in result.seats do
			if seat.present and gamesFinished(seat.player) == 1 then
				onboarding(seat.player, FIRST_FINISHED)
			end
		end
	end)
end

function Analytics.start()
	PlayerData.onLoaded(function(player: Player)
		-- Someone who has finished a real game isn't new, so players from before analytics was turned on don't count
		if on() and gamesFinished(player) == 0 then
			onboarding(player, JOINED)
		end
	end)
	Match.onFinished(finished)
	Players.PlayerRemoving:Connect(function(player: Player)
		sessions[player] = nil
	end)
end

return Analytics
