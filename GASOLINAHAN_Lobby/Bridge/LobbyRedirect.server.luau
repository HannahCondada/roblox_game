-- GASOLINAHAN Lobby bridge - OPTIONAL, goes in the GAS STATION place, only with the owner's approval.
-- (ServerScriptService.LobbyBridge.LobbyRedirect in place 128144342912033)
--
-- Why: Roblox always starts players in an experience's start place, which is the gas station place and
-- can't be changed. This new script sends players who land on a PUBLIC gas station server to the lobby place.
-- It is a new, separate script: no existing script or object is edited.
--
-- It does nothing:
--   * in Studio,
--   * on reserved servers (every group session runs on one, so gameplay is untouched),
--   * until LOBBY_PLACE_ID is filled in,
--   * for a player who still has a live run (the existing RoleService sends them back to it).
-- If the teleport fails three times, the player simply stays in the existing in-place lobby room.

local LOBBY_PLACE_ID = 71683160273380 -- GASOLINAHAN Lobby

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local MemoryStoreService = game:GetService("MemoryStoreService")

if RunService:IsStudio() or LOBBY_PLACE_ID == 0 or game.PrivateServerId ~= "" then
	return
end

local activeRuns = nil
pcall(function()
	activeRuns = MemoryStoreService:GetHashMap("J_ActiveRuns")
end)

local function hasLiveRun(p: Player): boolean
	if not activeRuns then
		return false
	end
	local ok, v = pcall(function()
		return activeRuns:GetAsync(tostring(p.UserId))
	end)
	return ok and type(v) == "table" and v.code ~= nil
end

local function send(p: Player)
	if hasLiveRun(p) then
		return
	end
	for attempt = 1, 3 do
		if p.Parent ~= Players then
			return
		end
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(LOBBY_PLACE_ID, { p })
		end)
		if ok then
			return
		end
		warn("[LobbyBridge] redirect failed for " .. p.Name .. " (try " .. attempt .. "): " .. tostring(err))
		task.wait(2 * attempt)
	end
end

Players.PlayerAdded:Connect(function(p)
	task.spawn(send, p)
end)
for _, p in Players:GetPlayers() do
	task.spawn(send, p)
end
