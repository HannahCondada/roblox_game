--!strict
-- GASOLINAHAN Lobby - server-authoritative groups and session starts
-- (ServerScriptService.LobbySystems.MatchmakingService, lobby place only)
--
-- Clients only ask; the server decides. Remotes (ReplicatedStorage.LobbyRemotes, made here):
--   GroupRequest  RemoteFunction  client -> server  (action, arg) -> { ok, msg }
--                 actions: "create" [slot], "join" groupId, "leave", "start", "cancel", "rejoin", "sync"
--   GroupState    RemoteEvent     server -> all     snapshot (see GroupRegistry:snapshot)
--   LobbyNotice   RemoteEvent     server -> one     text
--   SessionStatus RemoteEvent     server -> members ("countdown", n) | ("loading") | ("cancelled", text)
--                                                   | ("failed", text) | ("rejoinOffer") | ("openBoard", slot)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")

local Shared = ReplicatedStorage:WaitForChild("LobbyShared")
local LobbyConfig = require(Shared:WaitForChild("LobbyConfig"))

-- Safety: never run inside the gas station place.
if game.PlaceId == LobbyConfig.GAMEPLAY_PLACE_ID or workspace:FindFirstChild("ConvenienceStore") then
	warn("[Lobby] MatchmakingService is in the gameplay place; it does nothing there.")
	return
end

local Registry = require(script.Parent:WaitForChild("GroupRegistry"))
local Teleporter = require(script.Parent:WaitForChild("SessionTeleporter"))
local Display = require(script.Parent:WaitForChild("TerminalDisplay"))
local T = LobbyConfig.Text

-- ---------------------------------------------------------------- remotes
local remotes = ReplicatedStorage:FindFirstChild("LobbyRemotes") or Instance.new("Folder")
remotes.Name = "LobbyRemotes"
local function remote(class: string, name: string): any
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = remotes
	end
	return r
end
local GroupRequest: RemoteFunction = remote("RemoteFunction", "GroupRequest")
local GroupState: RemoteEvent = remote("RemoteEvent", "GroupState")
local LobbyNotice: RemoteEvent = remote("RemoteEvent", "LobbyNotice")
local SessionStatus: RemoteEvent = remote("RemoteEvent", "SessionStatus")
remotes.Parent = ReplicatedStorage

local reg = Registry.new(LobbyConfig.MAX_GROUP_SIZE, LobbyConfig.TERMINAL_COUNT)
local rejoinEntries: { [Player]: any } = {}

local function log(msg: string)
	print("[Lobby] " .. msg)
end

local function nameOf(p: any): { [string]: any }
	if typeof(p) == "Instance" and p:IsA("Player") then
		return { name = p.Name, display = p.DisplayName, userId = p.UserId }
	end
	return { name = tostring(p), display = tostring(p), userId = 0 }
end

local function snapshot()
	local s = reg:snapshot(nameOf)
	for _, g in s.groups do
		for _, m in g.members do
			m.role = LobbyConfig.ROLES[m.order]
		end
	end
	return s
end

-- one broadcast per frame at most, however many changes happen
local pending = false
local function broadcast()
	if pending then
		return
	end
	pending = true
	task.defer(function()
		pending = false
		local s = snapshot()
		GroupState:FireAllClients(s)
		Display.update(s)
	end)
end

local function notice(p: Player, text: string)
	LobbyNotice:FireClient(p, text)
end

local function toMembers(g: Registry.Group, ...: any)
	for _, m in g.members do
		SessionStatus:FireClient(m, ...)
	end
end

-- ---------------------------------------------------------------- removing players
-- Common handling after a member leaves or disconnects.
local function afterRemove(res: Registry.Result)
	if not res.ok or not res.group then
		return
	end
	local g = res.group
	if res.disbanded then
		log(string.format("group %d disbanded (terminal %d)", g.id, g.slot))
		return
	end
	if res.newLeader then
		notice(res.newLeader, T.newLeader)
		log(string.format("group %d: new leader %s", g.id, res.newLeader.Name))
	end
	-- the leader leaving during the countdown cancels the start
	if res.wasLeader and res.statusBefore == "countdown" then
		reg:setStatus(g, "open")
		toMembers(g, "cancelled", T.leaderLeft)
	end
end

-- ---------------------------------------------------------------- starting a session
local function present(list: { Player }): { Player }
	local out = {}
	for _, p in list do
		if p.Parent == Players then
			table.insert(out, p)
		end
	end
	return out
end

local function failGroup(g: Registry.Group, text: string)
	if not reg:alive(g) then
		return
	end
	reg:setStatus(g, "open")
	toMembers(g, "failed", text)
	broadcast()
end

local function launch(g: Registry.Group)
	reg:setStatus(g, "teleporting")
	broadcast()
	toMembers(g, "loading")
	task.wait(LobbyConfig.LOADING_MIN_SECONDS)
	if not reg:alive(g) or g.status ~= "teleporting" then
		return
	end
	local members = present(g.members)
	if #members == 0 then
		return
	end
	log(string.format("group %d (terminal %d) leaving with %d player(s)", g.id, g.slot, #members))
	local ok, res = Teleporter.send(g.leader, members)
	if not ok then
		if res == "studio" then
			failGroup(g, T.studioTeleport)
		else
			warn("[Lobby] group " .. g.id .. " teleport failed: " .. tostring(res))
			failGroup(g, T.teleportFailed)
		end
		return
	end
	g.session = res
	-- watchdog: anyone still here after the timeout gets their group back
	task.delay(LobbyConfig.TELEPORT_TIMEOUT, function()
		if reg:alive(g) and g.session == res and g.status == "teleporting" then
			warn("[Lobby] group " .. g.id .. " teleport timed out for " .. #g.members .. " player(s)")
			Teleporter.clearActive(g.members)
			failGroup(g, T.teleportFailed)
		end
	end)
end

local function startCountdown(g: Registry.Group)
	reg:setStatus(g, "countdown")
	broadcast()
	task.spawn(function()
		for n = LobbyConfig.COUNTDOWN_SECONDS, 1, -1 do
			if not reg:alive(g) or g.status ~= "countdown" then
				return
			end
			toMembers(g, "countdown", n)
			task.wait(1)
		end
		if reg:alive(g) and g.status == "countdown" then
			launch(g)
		end
	end)
end

-- A member whose teleport failed: retry transient failures, otherwise take them out of the group.
TeleportService.TeleportInitFailed:Connect(function(p: Player, result: Enum.TeleportResult, msg: string)
	local g = reg:groupOf(p)
	if not g or g.status ~= "teleporting" or not g.session then
		return
	end
	warn(string.format("[Lobby] TeleportInitFailed %s: %s %s", p.Name, tostring(result), msg))
	local transient = result == Enum.TeleportResult.Flooded or result == Enum.TeleportResult.Failure
		or result == Enum.TeleportResult.Unknown
	if transient then
		task.wait(2)
		if Teleporter.retry(g.session, p) then
			return
		end
	end
	Teleporter.clearActive({ p })
	SessionStatus:FireClient(p, "failed", T.teleportFailed)
	afterRemove(reg:remove(p))
	broadcast()
end)

-- ---------------------------------------------------------------- actions
local function doCreate(p: Player, slot: number?): (boolean, string?)
	local res = reg:create(p, slot, os.clock())
	if not res.ok then
		return false, T[res.err :: string]
	end
	log(string.format("%s created group %d at terminal %d", p.Name, res.group.id, res.group.slot))
	broadcast()
	return true, nil
end

local function doJoin(p: Player, id: number): (boolean, string?)
	local res = reg:join(p, id)
	if not res.ok then
		return false, T[res.err :: string]
	end
	log(string.format("%s joined group %d (%d/%d)", p.Name, id, #res.group.members, LobbyConfig.MAX_GROUP_SIZE))
	broadcast()
	return true, nil
end

local lastAction: { [Player]: number } = {}

local function handle(p: Player, action: any, arg: any): (boolean, string?)
	if type(action) ~= "string" then
		return false, nil
	end
	local now = os.clock()
	if action ~= "sync" then
		if lastAction[p] and now - lastAction[p] < LobbyConfig.ACTION_COOLDOWN then
			return false, T.tooFast
		end
		lastAction[p] = now
	end

	if action == "sync" then
		SessionStatus:FireClient(p, "sync")
		GroupState:FireClient(p, snapshot())
		return true, nil
	elseif action == "create" then
		local slot = nil
		if type(arg) == "number" then
			slot = arg
		end
		return doCreate(p, slot)
	elseif action == "join" then
		if type(arg) ~= "number" then
			return false, T.groupGone
		end
		return doJoin(p, arg)
	elseif action == "leave" then
		local res = reg:leave(p)
		if not res.ok then
			return false, T[res.err :: string]
		end
		log(p.Name .. " left their group")
		afterRemove(res)
		broadcast()
		return true, nil
	elseif action == "start" then
		local res = reg:canStart(p)
		if not res.ok then
			return false, T[res.err :: string]
		end
		startCountdown(res.group :: Registry.Group)
		return true, nil
	elseif action == "cancel" then
		local g = reg:groupOf(p)
		if not g or g.leader ~= p then
			return false, T.notLeader
		end
		if g.status ~= "countdown" then
			return false, T.groupBusy
		end
		reg:setStatus(g, "open")
		toMembers(g, "cancelled", T.cancelled)
		broadcast()
		return true, nil
	elseif action == "rejoin" then
		local entry = rejoinEntries[p]
		if not entry or reg:groupOf(p) then
			return false, nil
		end
		rejoinEntries[p] = nil
		SessionStatus:FireClient(p, "loading")
		if not Teleporter.rejoin(p, entry) then
			SessionStatus:FireClient(p, "failed", T.teleportFailed)
			return false, T.teleportFailed
		end
		return true, nil
	end
	return false, nil
end

GroupRequest.OnServerInvoke = function(p: Player, action: any, arg: any)
	local ok, a, b = pcall(handle, p, action, arg)
	if not ok then
		warn("[Lobby] request error: " .. tostring(a))
		return { ok = false }
	end
	return { ok = a, msg = b }
end

-- Terminals in the world: use = create here, join the group here, or open the board.
Display.find()
Display.connect(function(p: Player, slot: number)
	local mine = reg:groupOf(p)
	local here = reg:atSlot(slot)
	local ok, msg = true, nil
	if mine then
		if mine ~= here then
			msg = T.alreadyInGroup
		end
	elseif not here then
		ok, msg = doCreate(p, slot)
	else
		ok, msg = doJoin(p, here.id)
	end
	if msg then
		notice(p, msg)
	end
	SessionStatus:FireClient(p, "openBoard", slot)
end)

-- ---------------------------------------------------------------- players
Players.PlayerAdded:Connect(function(p: Player)
	task.defer(function()
		GroupState:FireClient(p, snapshot())
	end)
	task.spawn(function()
		local entry = Teleporter.findActive(p)
		if entry and p.Parent == Players then
			rejoinEntries[p] = entry
			SessionStatus:FireClient(p, "rejoinOffer")
		end
	end)
end)

Players.PlayerRemoving:Connect(function(p: Player)
	lastAction[p] = nil
	rejoinEntries[p] = nil
	if reg:groupOf(p) then
		afterRemove(reg:remove(p))
		broadcast()
	end
end)

broadcast()
log(string.format("MatchmakingService ready: %d terminals, groups of up to %d, gameplay place %d",
	LobbyConfig.TERMINAL_COUNT, LobbyConfig.MAX_GROUP_SIZE, LobbyConfig.GAMEPLAY_PLACE_ID))
