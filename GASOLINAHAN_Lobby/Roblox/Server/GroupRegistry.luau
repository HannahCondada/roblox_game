--!strict
-- GASOLINAHAN Lobby - group bookkeeping (ServerScriptService.LobbySystems.GroupRegistry)
--
-- Pure logic, no Roblox services, so it can be unit-tested with fake players (any table works as a member).
-- Each group sits at one registration terminal (slot 1..slotCount).
-- Status: "open" (forming) -> "countdown" -> "teleporting". Joining needs "open"; leaving is refused while
-- "teleporting" (a disconnect always removes the player, see remove()).
-- Every change bumps Registry.version so callers know when to broadcast.

local Registry = {}
Registry.__index = Registry

export type Group = {
	id: number,
	slot: number,
	leader: any,
	members: { any },
	status: string,
	createdAt: number,
	session: any?, -- set by the teleporter while the group is leaving
}

export type Result = {
	ok: boolean,
	err: string?, -- key into LobbyConfig.Text
	group: Group?,
	disbanded: boolean?,
	newLeader: any?,
	wasLeader: boolean?,
	statusBefore: string?,
}

function Registry.new(maxSize: number, slotCount: number)
	local self = setmetatable({}, Registry)
	self.maxSize = maxSize
	self.slotCount = slotCount
	self.groups = {} :: { [number]: Group }
	self.bySlot = {} :: { [number]: Group }
	self.byPlayer = {} :: { [any]: Group }
	self.nextId = 1
	self.version = 0
	return self
end

function Registry:_bump()
	self.version += 1
end

function Registry:groupOf(player: any): Group?
	return self.byPlayer[player]
end

function Registry:get(id: number): Group?
	return self.groups[id]
end

function Registry:atSlot(slot: number): Group?
	return self.bySlot[slot]
end

function Registry:freeSlot(): number?
	for s = 1, self.slotCount do
		if not self.bySlot[s] then
			return s
		end
	end
	return nil
end

-- slot is optional: nil takes the first free terminal
function Registry:create(player: any, slot: number?, now: number?): Result
	if self.byPlayer[player] then
		return { ok = false, err = "alreadyInGroup" }
	end
	local s = slot
	if s ~= nil then
		if type(s) ~= "number" or s < 1 or s > self.slotCount or s % 1 ~= 0 then
			return { ok = false, err = "noTerminal" }
		end
		if self.bySlot[s] then
			return { ok = false, err = "noTerminal" }
		end
	else
		s = self:freeSlot()
		if not s then
			return { ok = false, err = "noTerminal" }
		end
	end
	local g: Group = {
		id = self.nextId,
		slot = s :: number,
		leader = player,
		members = { player },
		status = "open",
		createdAt = now or 0,
		session = nil,
	}
	self.nextId += 1
	self.groups[g.id] = g
	self.bySlot[g.slot] = g
	self.byPlayer[player] = g
	self:_bump()
	return { ok = true, group = g }
end

function Registry:join(player: any, id: number): Result
	if self.byPlayer[player] then
		return { ok = false, err = "alreadyInGroup" }
	end
	local g = self.groups[id]
	if not g then
		return { ok = false, err = "groupGone" }
	end
	if g.status ~= "open" then
		return { ok = false, err = "groupBusy" }
	end
	if #g.members >= self.maxSize then
		return { ok = false, err = "groupFull" }
	end
	table.insert(g.members, player)
	self.byPlayer[player] = g
	self:_bump()
	return { ok = true, group = g }
end

-- Takes the player out of their group no matter the status. Hands leadership to the longest-standing member
-- and deletes the group when it is empty.
function Registry:remove(player: any): Result
	local g = self.byPlayer[player]
	if not g then
		return { ok = false, err = "notInGroup" }
	end
	self.byPlayer[player] = nil
	local idx = table.find(g.members, player)
	if idx then
		table.remove(g.members, idx)
	end
	local res: Result = { ok = true, group = g, wasLeader = g.leader == player, statusBefore = g.status }
	if #g.members == 0 then
		self.groups[g.id] = nil
		if self.bySlot[g.slot] == g then
			self.bySlot[g.slot] = nil
		end
		res.disbanded = true
	elseif g.leader == player then
		g.leader = g.members[1]
		res.newLeader = g.leader
	end
	self:_bump()
	return res
end

-- A player choosing to leave (not a disconnect): refused while the group is teleporting.
function Registry:leave(player: any): Result
	local g = self.byPlayer[player]
	if not g then
		return { ok = false, err = "notInGroup" }
	end
	if g.status == "teleporting" then
		return { ok = false, err = "groupBusy" }
	end
	return self:remove(player)
end

function Registry:canStart(player: any): Result
	local g = self.byPlayer[player]
	if not g then
		return { ok = false, err = "notInGroup" }
	end
	if g.leader ~= player then
		return { ok = false, err = "notLeader" }
	end
	if g.status ~= "open" then
		return { ok = false, err = "groupBusy" }
	end
	return { ok = true, group = g }
end

function Registry:setStatus(g: Group, status: string)
	if self.groups[g.id] ~= g or g.status == status then
		return
	end
	g.status = status
	if status == "open" then
		g.session = nil
	end
	self:_bump()
end

function Registry:alive(g: Group): boolean
	return self.groups[g.id] == g
end

-- Serializable view for clients and terminal screens. nameOf(player) -> {name, display, userId}
function Registry:snapshot(nameOf: (any) -> { [string]: any }): { [string]: any }
	local list = {}
	for s = 1, self.slotCount do
		local g = self.bySlot[s]
		if g then
			local members = {}
			for i, m in g.members do
				local info = nameOf(m)
				info.leader = m == g.leader
				info.order = i
				table.insert(members, info)
			end
			table.insert(list, {
				id = g.id,
				slot = g.slot,
				status = g.status,
				count = #g.members,
				max = self.maxSize,
				leaderUserId = nameOf(g.leader).userId,
				members = members,
			})
		end
	end
	return { version = self.version, slots = self.slotCount, max = self.maxSize, groups = list }
end

return Registry
