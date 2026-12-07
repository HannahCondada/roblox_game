-- HATINGGABI - player settings persistence (ServerScriptService.SettingsStore)
-- Loads saved settings into player attributes on join; saves them when the client
-- reports a change (debounced) and when the player leaves.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DEFAULTS = {
	HG_Brightness = 0.5,
	HG_CameraShake = true,
	HG_HeadBob = true,
}

local remote = ReplicatedStorage:FindFirstChild("HG_SettingsSave") or Instance.new("RemoteEvent")
remote.Name = "HG_SettingsSave"
remote.Parent = ReplicatedStorage

local okStore, store = pcall(function()
	return DataStoreService:GetDataStore("HG_PlayerSettings_v1")
end)
if not okStore then
	store = nil
	warn("[HG] Settings DataStore unavailable (enable Studio API access to save settings).")
end

local cache: { [Player]: { [string]: any } } = {}
local dirty: { [Player]: boolean } = {}

local function sanitize(data: any): { [string]: any }
	local out = table.clone(DEFAULTS)
	if type(data) ~= "table" then
		return out
	end
	for k, def in DEFAULTS do
		local v = data[k]
		if typeof(v) == typeof(def) then
			if type(v) == "number" then
				v = math.clamp(v, 0, 1)
			end
			out[k] = v
		end
	end
	return out
end

local function apply(player: Player, data: { [string]: any })
	for k, v in data do
		player:SetAttribute(k, v)
	end
end

local function save(player: Player)
	local data = cache[player]
	if not (store and data and dirty[player]) then
		return
	end
	dirty[player] = false
	local ok, err = pcall(function()
		store:SetAsync("u_" .. player.UserId, data)
	end)
	if not ok then
		warn("[HG] Settings save failed:", err)
	end
end

Players.PlayerAdded:Connect(function(player)
	local data = table.clone(DEFAULTS)
	if store then
		local ok, saved = pcall(function()
			return store:GetAsync("u_" .. player.UserId)
		end)
		if ok then
			data = sanitize(saved)
		end
	end
	cache[player] = data
	apply(player, data)
	player:SetAttribute("HG_SettingsLoaded", true)
end)

remote.OnServerEvent:Connect(function(player, data)
	if not cache[player] then
		return
	end
	cache[player] = sanitize(data)
	apply(player, cache[player])
	dirty[player] = true
end)

-- debounce: write at most every 20 s while playing
task.spawn(function()
	while true do
		task.wait(20)
		for p in cache do
			if p.Parent then
				task.spawn(save, p)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	save(player)
	cache[player] = nil
	dirty[player] = nil
end)

game:BindToClose(function()
	for p in cache do
		save(p)
	end
end)
