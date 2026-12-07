--!strict
-- HATINGGABI - shared configuration (ReplicatedStorage.Modules.Config)
local Config = {}

Config.STUDS_PER_M = 3.3 -- Blender metres -> studs. R15 (~5.2 studs) reads as ~1.6 m.

-- Player
Config.WALK_SPEED = 9
Config.SPRINT_SPEED = 14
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

return Config
