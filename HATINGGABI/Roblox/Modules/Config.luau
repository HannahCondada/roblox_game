--!strict
-- HATINGGABI - shared configuration (ReplicatedStorage.Modules.Config)
local Config = {}

Config.STUDS_PER_M = 3.3 -- Blender metres -> studs. R15 (~5.2 studs) reads as ~1.6 m.

-- Player
Config.WALK_SPEED = 9
Config.SPRINT_SPEED = 17
Config.LOBBY_WALK_SPEED = 16
Config.LOBBY_SPRINT_SPEED = 21 -- no stamina in the lobby
Config.STAMINA_SECONDS = 5
Config.FIELD_OF_VIEW = 70
Config.INTERACT_DISTANCE = 7

-- Time: the shift starts at 02:30. One in-game minute every REAL_SECONDS_PER_MINUTE.
Config.START_MINUTES = 2 * 60 + 30
Config.REAL_SECONDS_PER_MINUTE = 8

-- Horror pacing (seconds)
Config.MIN_GAP_BETWEEN_SCARES = 45
Config.AMBIENT_EVENT_GAP = { 35, 80 }

-- Uploaded asset ids. Filled in by the import step (see HATINGGABI/Roblox/README.md).
-- Empty string = not uploaded yet; every system checks before playing.
Config.Sounds = {
	crickets_loop = "rbxassetid://110682928415394",
	wind_trees_loop = "rbxassetid://87262034507169",
	fluorescent_hum_loop = "rbxassetid://116891230470000",
	fridge_hum_loop = "rbxassetid://83167457865404",
	highway_distant_loop = "rbxassetid://74756142715003",
	tv_static_loop = "rbxassetid://70563238686470",
	radio_static_loop = "rbxassetid://72146017833135",
	horror_drone_loop = "rbxassetid://78619803957041",
	electric_buzz_loop = "rbxassetid://133285100478825",
	door_creak = "rbxassetid://88239230903245",
	door_chime = "rbxassetid://134104747499289",
	door_glass_shut = "rbxassetid://127690082748603",
	cashier_bell = "rbxassetid://103636925581042",
	switch_click = "rbxassetid://130000272596870",
	dog_bark_distant = "rbxassetid://113088123888227",
	motorcycle_passby = "rbxassetid://70545305550766",
	whisper = "rbxassetid://113939742434684",
	radio_voice = "rbxassetid://135550411203785",
	stinger_soft = "rbxassetid://74207254964553",
	footstep_concrete = "rbxassetid://91790096969782",
	knock = "rbxassetid://121408217998959",
	knock_heavy = "rbxassetid://76138857257960",
	-- JATOT R7 (HATINGGABI/Roblox/Sounds/gen_audio_r7.py)
	transformer_hum_loop = "rbxassetid://92964815366120",
	fuel_pour_loop = "rbxassetid://119227721309554",
	tuko_call = "rbxassetid://77606194588621",
	dog_howl_distant = "rbxassetid://91251959256619",
	water_drip = "rbxassetid://74140923360591",
}

Config.Images = {
	grain_a = "rbxassetid://106132882300877",
	grain_b = "rbxassetid://134969727330611",
	grain_c = "rbxassetid://116252472670328",
	scanlines = "rbxassetid://91817228732984",
	vignette = "rbxassetid://81028993726355",
}

function Config.sound(name: string): string
	local id = Config.Sounds[name]
	if id and id ~= "" then
		return id
	end
	return ""
end

function Config.image(name: string): string
	local id = Config.Images[name]
	if id and id ~= "" then
		return id
	end
	return ""
end

-- ======================================================================================
-- JATOT
-- ======================================================================================

-- Which game runs in this place.
--   "JATOT"      : the new prologue (PrologueDirector). The HATINGGABI shift and horror loop stay off.
--   "HATINGGABI" : the original solo night shift (ShiftManager + HorrorDirector + the intro cinematic).
Config.GAME_MODE = "JATOT"

Config.J = {
	MAX_PLAYERS = 4,
	-- seconds per prologue scene (JATOT_Planning.md section 4). The run must fit in 10:00.
	SCENE_BUDGET = {
		[1] = 60, -- The text
		[2] = 90, -- The ride
		[3] = 150, -- Reunion
		[4] = 150, -- Orientation
		[5] = 120, -- The owner
	},
	SCENE_NAMES = { "The text", "The ride", "Reunion", "Orientation", "The owner" },
	SCENE_TIMEOUT_GRACE = 5, -- seconds after the budget before a scene is forced to end
	DEBUG = true, -- allows J_JumpToScene and other debug attributes. false for release.
	DEBUG_FAST = false, -- scales every scene budget by 0.1 for quick testing

	-- Lobby and parties. The place holds many players; each run is one party of 1..PARTY_SIZE.
	-- Live servers teleport a party to a reserved server; Studio runs the party in the same server.
	PARTY_SIZE = 4,
	ROLE_AUTO_ASSIGN = 60, -- seconds after the first pick before unpicked members get a random free role
	PARTY_ARRIVE_WAIT = 20, -- reserved server: seconds to wait for the whole party before starting
	RECONNECT_SECONDS = 180, -- a dropped player's role is held this long
	CHAPTER = 1, -- current chapter content

	-- Survival (all balance numbers live in Modules/SurvivalTuning)
	SURVIVAL_ENABLED = true,
	CHAPTER_ONE_ENABLED = true,
}

-- Game pass ids. 0 = not created yet (the purchase buttons stay hidden).
-- The user creates these on the Creator Dashboard; see docs/launch-checklist.md.
Config.Passes = {
	Supporter = 0, -- cosmetic bundle + name-tag badge
	ChapterPass = 0, -- unlocks Chapter 2+ (Chapter 1 is free)
	FriendPass = 0, -- the party leader owns it: the whole party can play paid chapters
}

function Config.isJatot(): boolean
	return Config.GAME_MODE == "JATOT"
end

function Config.sceneBudget(scene: number): number
	local b = Config.J.SCENE_BUDGET[scene] or 60
	if Config.J.DEBUG_FAST then
		b *= 0.1
	end
	return b
end

return Config
