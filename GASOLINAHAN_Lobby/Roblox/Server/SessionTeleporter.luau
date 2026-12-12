--!strict
-- GASOLINAHAN Lobby - sends one group to its own isolated gas station session
-- (ServerScriptService.LobbySystems.SessionTeleporter)
--
-- Each group gets a fresh RESERVED server of the gameplay place (TeleportService:ReserveServer), so groups
-- never share a session even when they start at the same moment. The teleport data uses the format the
-- gameplay place's RoleService already reads on reserved servers:
--   { jatot = 1, accessCode, leader = userId, roles = { [userIdString] = role }, cosmetics, partyStartedAt }
-- With it, the gas station waits for the whole group, then starts its normal run. Nothing in the
-- gameplay place has to change.

local TeleportService = game:GetService("TeleportService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local RunService = game:GetService("RunService")

local LobbyConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("LobbyShared"):WaitForChild("LobbyConfig"))

local Teleporter = {}

local IS_STUDIO = RunService:IsStudio()

local activeRuns: MemoryStoreHashMap? = nil
if not IS_STUDIO then
	pcall(function()
		activeRuns = MemoryStoreService:GetHashMap(LobbyConfig.ACTIVE_RUNS_MAP)
	end)
end

export type Session = {
	code: string,
	placeId: number,
	data: { [string]: any },
	options: TeleportOptions,
	tries: { [number]: number }, -- userId -> teleport attempts
	startedAt: number,
}

-- Roles are handed out in member order: leader first. The gameplay place rejects unknown roles.
function Teleporter.assignRoles(members: { Player }): { [string]: string }
	local roles = {}
	for i, p in members do
		local r = LobbyConfig.ROLES[i]
		if r then
			roles[tostring(p.UserId)] = r
		end
	end
	return roles
end

function Teleporter.buildData(code: string, leader: Player, members: { Player }): { [string]: any }
	local cosmetics = {}
	for _, p in members do
		cosmetics[tostring(p.UserId)] = p:GetAttribute("J_Cosmetics")
	end
	return {
		jatot = 1,
		accessCode = code,
		leader = leader.UserId,
		roles = Teleporter.assignRoles(members),
		cosmetics = cosmetics,
		partyStartedAt = os.time(),
		fromLobby = true,
	}
end

local function reserve(): (boolean, string)
	local lastErr = "?"
	for attempt = 1, LobbyConfig.RESERVE_RETRIES do
		local ok, res = pcall(function()
			return TeleportService:ReserveServer(LobbyConfig.GAMEPLAY_PLACE_ID)
		end)
		if ok and type(res) == "string" then
			return true, res
		end
		lastErr = tostring(res)
		warn(string.format("[Lobby] ReserveServer try %d failed: %s", attempt, lastErr))
		task.wait(attempt)
	end
	return false, lastErr
end

-- Reserves a server and teleports every member. Returns ok, session-or-error.
-- In Studio, teleports can't run: returns false, "studio" after printing what would be sent.
function Teleporter.send(leader: Player, members: { Player }): (boolean, any)
	if IS_STUDIO then
		local fake = Teleporter.buildData("STUDIO-NO-CODE", leader, members)
		local names = {}
		for _, p in members do
			table.insert(names, p.Name .. "=" .. tostring(fake.roles[tostring(p.UserId)]))
		end
		print(string.format("[Lobby] Studio: would reserve a server of place %d and send %d player(s): %s",
			LobbyConfig.GAMEPLAY_PLACE_ID, #members, table.concat(names, ", ")))
		return false, "studio"
	end

	local ok, code = reserve()
	if not ok then
		return false, "reserve: " .. code
	end
	local data = Teleporter.buildData(code, leader, members)
	local opts = Instance.new("TeleportOptions")
	opts.ReservedServerAccessCode = code
	opts:SetTeleportData(data)
	local session: Session = { code = code, placeId = LobbyConfig.GAMEPLAY_PLACE_ID, data = data, options = opts, tries = {}, startedAt = os.clock() }

	-- reconnect entries, same format the gameplay place writes (it clears them when the run ends)
	if activeRuns then
		for _, p in members do
			task.spawn(pcall, function()
				(activeRuns :: any):SetAsync(tostring(p.UserId), { code = code, placeId = session.placeId }, LobbyConfig.ACTIVE_RUN_TTL)
			end)
		end
	end

	for _, p in members do
		session.tries[p.UserId] = 1
	end
	local tok, err = pcall(function()
		TeleportService:TeleportAsync(session.placeId, members, opts)
	end)
	if not tok then
		Teleporter.clearActive(members)
		return false, "teleport: " .. tostring(err)
	end
	return true, session
end

-- One more try for a single member whose teleport failed (same reserved server, same data).
function Teleporter.retry(session: Session, p: Player): boolean
	local n = (session.tries[p.UserId] or 0) + 1
	if n > 1 + LobbyConfig.TELEPORT_RETRIES then
		return false
	end
	session.tries[p.UserId] = n
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(session.placeId, { p }, session.options)
	end)
	if not ok then
		warn("[Lobby] retry teleport failed for " .. p.Name .. ": " .. tostring(err))
	end
	return ok
end

function Teleporter.clearActive(members: { Player })
	if not activeRuns then
		return
	end
	for _, p in members do
		task.spawn(pcall, function()
			(activeRuns :: any):RemoveAsync(tostring(p.UserId))
		end)
	end
end

-- A lobby joiner who still has a live run (they dropped mid-run). Returns the entry or nil.
-- The lobby offers a Rejoin button instead of teleporting on its own, because a run that crashed leaves a
-- stale entry and an automatic teleport would drop the player into an empty session.
function Teleporter.findActive(p: Player): { [string]: any }?
	if not activeRuns then
		return nil
	end
	local ok, v = pcall(function()
		return (activeRuns :: any):GetAsync(tostring(p.UserId))
	end)
	if ok and type(v) == "table" and type(v.code) == "string" then
		return v
	end
	return nil
end

function Teleporter.rejoin(p: Player, entry: { [string]: any }): boolean
	local opts = Instance.new("TeleportOptions")
	opts.ReservedServerAccessCode = entry.code
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(entry.placeId or LobbyConfig.GAMEPLAY_PLACE_ID, { p }, opts)
	end)
	if not ok then
		warn("[Lobby] rejoin failed for " .. p.Name .. ": " .. tostring(err))
	end
	return ok
end

return Teleporter
