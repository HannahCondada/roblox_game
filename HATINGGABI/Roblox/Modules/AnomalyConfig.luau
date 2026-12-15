-- JATOT - the Guard's anomalies: tuning, texts and sounds (ReplicatedStorage.Modules.AnomalyConfig)
-- Read by the server (GuardSystems.GuardAnomaly and GuardSystems.Anomalies.*) and by AnomalyClient.
-- House rule: no blood and no gore, anywhere. What runs off these things is krudo (black crude oil), soot, ash and mud.

local Config = require(script.Parent:WaitForChild("Config"))

local C = {}

C.REMOTE = "Anomaly" -- one RemoteEvent, see GuardAnomaly for the message list
C.TAG = "J_Anomaly" -- the server's hitbox of every entity; AnomalyClient draws the creature on it
C.ASSETS = "AnomalyAssets" -- ReplicatedStorage folder with the rigged models

-- ---------------------------------------------------------------- pacing (seconds)
C.Pace = {
	-- Encounters belong to the Guard's tasks: when a task is handed out, it is decided whether something waits there
	HAUNT = 0.3, -- share of tasks with an encounter
	MAX_CALM = 3, -- after this many quiet tasks in a row the next one always has one
	MOMENT = { arrive = 0.6, work = 0.22, done = 0.18 }, -- coming near the place | while working there | right after finishing
	ARRIVE = 42, -- studs from the task
	BREATHER = 20, -- between the end of one encounter and the next
	AFTER_ATTACK = 90, -- no second real attack before this
	AFTER_CHASE = 200,
	MAX_CHASES = 3, -- in one night
	OTHERS = { 120, 210 }, -- now and then something looks at another player who walks alone outside
	AFTER_SCARE = 35, -- distance to GuardHorror's small scares
	PROTECT = 9, -- no anomaly can hurt a player this long after a hit
	AMBIENT = { 50, 110 }, -- small disturbances while no encounter runs
}
-- how an encounter is meant: "sight" never touches anyone, "warn" frightens, "attack" can hurt. Start and end of the night.
C.Tiers = {
	early = { sight = 0.38, warn = 0.44, attack = 0.18 },
	late = { sight = 0.18, warn = 0.40, attack = 0.42 },
}
-- said when it is there, so nobody walks past it. Cue = the sound it makes until it has been seen
C.Hint = {
	Watcher = "May nakatingin sa'yo. [Something is watching you.]",
	LampWoman = "May humuhuni sa dilim. [Someone is humming in the dark.]",
	Kapre = "Amoy tabako. Puno niya ang malapit sa'yo. [Tobacco smoke. Its tree is close to you.]",
	Tikbalang = "May mga yabag ng kabayo sa malapit. [Hooves, close by.]",
	OtherGuard = "May ibang nagsasalita sa radyo mo. [Someone else is on your radio.]",
}
C.Cue = { Watcher = "metal_rattle", LampWoman = "ent_hum_woman", Kapre = "ent_growl_kapre", Tikbalang = "ent_hoof", OtherGuard = "ent_radio_other" }

-- ---------------------------------------------------------------- damage (of 100 health)
C.DOWN_AT = 8 -- a hit that would leave less than this knocks the player down (the normal downed state, teammates can revive)
C.REVIVE_HEALTH = 45 -- health they have when they are picked up again

-- speeds in studs/s. The player walks at 9 and sprints at 13.5 (about 5 s of stamina)
C.Kinds = {
	Watcher = { size = Vector3.new(3, 7.7, 3), eye = 7, walk = 6, damage = 28 },
	LampWoman = { size = Vector3.new(3, 5.6, 3), eye = 5, walk = 4, damage = 30 },
	Manananggal = { size = Vector3.new(5, 5, 5), eye = 3.6, walk = 24, damage = 36, dive = 62 },
	Kapre = { size = Vector3.new(5, 10.7, 5), eye = 9.4, walk = 7, run = 10.6, damage = 38 },
	Tikbalang = { size = Vector3.new(4, 8.3, 4), eye = 7.2, walk = 8, run = 11.6, damage = 30 },
	OtherGuard = { size = Vector3.new(3, 5.6, 3), eye = 4.6, walk = 8, run = 11, damage = 30 },
}

-- which entity suits which assignment (weights). "patrol" is used when the Guard is simply outside
C.ByTask = {
	light = { LampWoman = 8, Watcher = 2 },
	fence_mesh = { Watcher = 5, Kapre = 4, Tikbalang = 1 },
	fence_sheet = { Watcher = 5, Kapre = 4, Tikbalang = 1 },
	gate = { Watcher = 3, Kapre = 4, Tikbalang = 3 },
	rooms = { OtherGuard = 5, Watcher = 2 },
	breaker = { OtherGuard = 4, Watcher = 2 },
	generator = { Kapre = 3, OtherGuard = 3, Manananggal = 2 },
	vehicle = { Tikbalang = 5, LampWoman = 2, Watcher = 2 },
	camera_fix = { OtherGuard = 6, Watcher = 2 },
	camera_check = { OtherGuard = 8 },
	footprints = { Tikbalang = 6, Kapre = 2 },
	scratches = { Manananggal = 6, Kapre = 2 },
	sound = { Tikbalang = 4, Manananggal = 4, Kapre = 2 },
	lost = { Watcher = 3, Tikbalang = 3, OtherGuard = 2 },
	patrol = { Watcher = 4, Manananggal = 3, Kapre = 3, Tikbalang = 3, LampWoman = 2, OtherGuard = 2 },
}

-- ---------------------------------------------------------------- what the player is told (subtitles and prompts)
C.Text = {
	watcher_seen = "May nakatayo sa labas ng bakod. Huwag mong alisin ang tingin. [Someone is past the fence. Don't look away.]",
	watcher_closer = "Mas malapit na siya. [It's closer now.]",
	behind = "... nasa likod mo. [... behind you.]",
	woman_seen = "May babae sa ilalim ng ilaw. Huwag kang lalapit. [A woman under the light. Don't go near her.]",
	woman_turns = "Umiikot siya. Paandarin mo ang ilaw. [She's turning round. Get the light working.]",
	woman_gone = "Bumalik ang ilaw. Wala na siya. [The light is back. She's gone.]",
	mana_hear = "Tik-tik-tik... Kapag mahina, malapit na. [Tik-tik-tik... The quieter it is, the closer she is.]",
	mana_warn = "SUMILONG KA! Sa ilalim ng bubong! [TAKE COVER! Get under a roof!]",
	mana_safe = "Dumapo siya sa bubong... at lumipad palayo. [She landed on the roof... and flew off.]",
	kapre_smell = "Amoy tabako. May baga sa dilim. [Tobacco smoke. An ember in the dark.]",
	kapre_back = "UMATRAS KA. Teritoryo niya 'yan. [BACK AWAY. That is its tree.]",
	kapre_calm = "Tumigil ang mga yabag. [The footsteps stopped.]",
	tik_lost = "Parang paikot-ikot ka lang. Baligtarin mo ang damit mo. [You keep going in circles. Turn your shirt inside out.]",
	tik_free = "Nawala ang tawa. Alam mo na ang daan. [The laughter stopped. You know the way again.]",
	other_cam = "Ikaw 'yun ah... pero nandito ka. [That's you... but you are here.]",
	other_near = "May guard sa unahan. Wala ka namang kasama. [A guard up ahead. You don't have a partner.]",
	other_gone = "Wala namang tao. [Nobody there.]",
	chase = "TAKBO! Sa maliwanag na tindahan! [RUN! Get to the lit store!]",
	escaped = "Nakatakas ka. Huminga ka muna. [You got away. Catch your breath.]",
	struggle = "KUMAWALA! [BREAK FREE!]",
	shirt = "Baligtarin ang damit [Turn your shirt inside out]",
}

-- ---------------------------------------------------------------- sounds (made by Sounds/gen_audio_entities.py)
C.Sounds = {
	ent_hit = "97006973366531",
	ent_scream_woman = "96529740527912",
	ent_scream_watcher = "130979607242307",
	ent_shriek_manananggal = "131536197163673",
	ent_roar_kapre = "139416030439435",
	ent_growl_kapre = "132310859246613",
	ent_laugh_tikbalang = "129250361833450",
	ent_scream_other = "111766093856920",
	ent_hum_woman = "132086182179486",
	ent_tiktik = "104144223320214",
	ent_wings = "109666759911868",
	ent_step_kapre = "72145787521915",
	ent_hoof = "71840030395523",
	ent_breath = "124186135521630",
	ent_watcher_loop = "71596019078747",
	ent_chase_loop = "91331441080863",
	ent_radio_other = "116496907001650",
}
for name, id in C.Sounds do
	if Config.Sounds[name] == nil then
		Config.Sounds[name] = "rbxassetid://" .. id
	end
end

-- the voice each one screams with, and the sound it stands around with
C.Voice = {
	Watcher = { scream = "ent_scream_watcher", loop = "ent_watcher_loop", loopVolume = 0.5 },
	LampWoman = { scream = "ent_scream_woman", loop = "ent_hum_woman", loopVolume = 0.55 },
	Manananggal = { scream = "ent_shriek_manananggal" },
	Kapre = { scream = "ent_roar_kapre" },
	Tikbalang = { scream = "ent_laugh_tikbalang" },
	OtherGuard = { scream = "ent_scream_other" },
}

return C
