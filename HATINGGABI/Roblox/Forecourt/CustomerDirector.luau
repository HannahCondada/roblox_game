-- JATOT - customers arriving for fuel (ServerScriptService.ForecourtSystems.CustomerDirector)
-- Sends customers from the highway through the south gate (Gate_S) to a free pump, queues them when every
-- pump is taken, waits for the Pumper, and sends them out again. All state lives on the server.
--
--   Director.start(auto)   auto = true: spawns on a timer (ForecourtService does this during the shift)
--   Director.stop()        removes every customer, lowers the gate again if it lifted it
--   Director.spawn(profileId?)   one customer now (debug / scripted events)
--
-- Flow per customer: arrive -> (queue) -> reserve pump -> drive to the pump -> park -> request
--   -> Pumper serves (PumpStation) -> thanks -> leave through the gate -> pump frees itself.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local FuelTypes = require(Modules.FuelTypes)
local Lib = ServerStorage:WaitForChild("J_Lib")
local Run = require(Lib.Run)
local Station = require(Lib.Station)

local PumpStation = require(script.Parent.PumpStation)
local Rider = require(script.Parent.RiderCustomer)
local Profiles = require(script.Parent.CustomerProfiles)

local S = FuelTypes.State

local CFG = {
	FIRST_DELAY = 8, -- seconds after the shift starts
	GAP = { 40, 75 }, -- seconds between arrivals
	MAX_ACTIVE = 3, -- customers on the lot at once (queue included)
	MAX_QUEUE = 2,
	SPEED = 16, -- forecourt speed (studs/s); the highway is faster
	HIGHWAY_SPEED = 30,
	THANKS_LEAVE_DELAY = 7, -- after the nozzle comes out, leave even if it is never hung up
}

local Director = {}
Director.CFG = CFG
Director.active = false
Director.auto = false

local rng = Random.new()
local token = 0
local nextId = 0
local customers: { any } = {}
local queue: { any } = {}
local QUEUE_SPOTS = { Vector3.new(-5, 0, -68), Vector3.new(5, 0, -68) }
local spotTaken: { [number]: any } = {}

local function V(x: number, z: number): Vector3
	return Vector3.new(x, 0, z)
end

-- ---------------------------------------------------------------- routes (forecourt coordinates, see ForecourtBuilder)
local ARRIVE = { V(-260, -115), V(-70, -115), V(-20, -114), V(-5, -106), V(-1, -94), V(-1, -84), V(-1, -76) }

local function sideOf(pump: any): number
	return pump.model:GetAttribute("Side") == "W" and -1 or 1
end

local function toPump(pump: any, from: Vector3): { Vector3 }
	local sx = sideOf(pump)
	local park = (pump.parkCF :: CFrame).Position
	local pz = park.Z
	return {
		from,
		V(sx * 6, -65),
		V(sx * 12.5, -57),
		V(sx * 12.5, pz - 9),
		V(sx * 9.4, pz - 4.2),
		V(sx * 7.2, pz - 1.6),
		V(park.X, pz),
	}
end

-- back out to the passing line, round the north end, south along the outside, out through the gate
local function exitRoute(sx: number, from: Vector3, fromPark: boolean): { Vector3 }
	local pts = { from }
	if fromPark then
		table.insert(pts, V(sx * 8.2, from.Z + 1.8))
		table.insert(pts, V(sx * 11.5, from.Z + 4.5))
		table.insert(pts, V(sx * 12.5, from.Z + 8))
	else
		table.insert(pts, V(sx * 9, from.Z + 4))
		table.insert(pts, V(sx * 12.5, from.Z + 10))
	end
	for _, p in {
		V(sx * 12.5, -20), V(sx * 16.5, -16.5), V(sx * 21.5, -21), V(sx * 21.5, -64), V(sx * 14, -75),
		V(sx * 6, -81), V(sx * 6, -92), V(sx * 3, -104), V(12, -113), V(45, -115), V(260, -115),
	} do
		if p.Z > pts[#pts].Z + 1 or p.Z < -19 then
			table.insert(pts, p)
		end
	end
	return pts
end

-- ---------------------------------------------------------------- the south gate (it is down during the shift)
local Gate = { holders = {} :: { [any]: boolean }, ours = false, openedAt = 0, closeToken = 0 }

local function gateModel(): Model?
	local j = workspace:FindFirstChild("JATOT")
	local s = j and j:FindFirstChild("Station")
	local sh = s and s:FindFirstChild("Shutters")
	return sh and sh:FindFirstChild("Gate_S") :: Model?
end

function Gate.isDown(): boolean
	local g = gateModel()
	return g ~= nil and g:GetAttribute("J_Down") == true
end

function Gate.request(who: any)
	Gate.holders[who] = true
	Gate.closeToken += 1
	if Gate.isDown() then
		local g = gateModel() :: Model
		Station.shutter(g, false, 0.8)
		Gate.ours = true
		Gate.openedAt = os.clock()
	end
end

function Gate.passable(): boolean
	return not Gate.isDown() and os.clock() - Gate.openedAt > 1.0
end

local function someoneUnderGate(): boolean
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and math.abs(r.Position.X) < 14 and math.abs(r.Position.Z + 84) < 3.5 then
			return true
		end
	end
	return false
end

function Gate.release(who: any)
	if not Gate.holders[who] then
		return
	end
	Gate.holders[who] = nil
	if next(Gate.holders) ~= nil or not Gate.ours then
		return
	end
	Gate.closeToken += 1
	local my = Gate.closeToken
	task.spawn(function()
		task.wait(2.5)
		while my == Gate.closeToken and someoneUnderGate() do
			task.wait(0.5)
		end
		if my ~= Gate.closeToken or next(Gate.holders) ~= nil or not Gate.ours then
			return
		end
		Gate.ours = false
		-- only drop it again while the station is locked down
		local g = gateModel()
		if g and workspace:GetAttribute("J_Survival") == true then
			Station.shutter(g, true, 0.5)
		end
	end)
end

function Gate.reset()
	Gate.holders = {}
	Gate.closeToken += 1
	if Gate.ours then
		Gate.ours = false
		local g = gateModel()
		if g and workspace:GetAttribute("J_Survival") == true then
			Station.shutter(g, true, 0.3)
		end
	end
end

-- drive() asks this every frame: stop before a closed gate, open it, let go once through
local function gateHold(c: any, pos: Vector3): boolean
	local near = math.abs(pos.X) < 16
	local southSide = near and pos.Z < -86 and pos.Z > -102
	local northSide = near and pos.Z > -82 and pos.Z < -70
	local inGate = near and pos.Z >= -86 and pos.Z <= -82
	if southSide or northSide or inGate then
		Gate.request(c)
		if inGate then
			return false -- never stop inside the shutter
		end
		return not Gate.passable()
	end
	Gate.release(c)
	return false
end

local function othersFor(me: any): { Vector3 }
	local out = {}
	for _, c in customers do
		if c ~= me and c.rider and not c.rider.dead then
			table.insert(out, c.rider:position())
		end
	end
	return out
end

-- ---------------------------------------------------------------- customer lifecycle
local function removeFrom(list: { any }, item: any)
	local i = table.find(list, item)
	if i then
		table.remove(list, i)
	end
end

local function pickPump(): any
	local free = {}
	for _, pump in PumpStation.all do
		if pump:isAvailable() then
			table.insert(free, pump)
		end
	end
	if #free == 0 then
		return nil
	end
	return free[rng:NextInteger(1, #free)]
end

local function hook(c: any, name: string, ...)
	local f = c.profile[name]
	if f then
		local ok, err = pcall(f, c, ...)
		if not ok then
			warn("[J] forecourt profile hook " .. name .. ": " .. tostring(err))
		end
	end
end

local function patienceFor(c: any): number
	if Run.active and not Run.playerFor(FuelTypes.PUMPER_ROLE) then
		return c.profile.patienceNoPumper or 45
	end
	return c.profile.patience or 150
end

local function say(c: any, kind: string, ...)
	local line = Profiles.line(c.profile, kind, rng)
	local text = line and string.format(line, ...)
	if text and c.rider and c.rider.rig then
		c.rider:say(text, 4)
	end
	-- R3: the Pumper's HUD shows the rider's mood and last line from the pump they are at
	local pump = c.pump
	if pump and pump.customer == c then
		pump.model:SetAttribute("CustomerMood", c.mood or "calm")
		if text then
			pump.model:SetAttribute("CustomerLine", text)
			pump.model:SetAttribute("CustomerLineAt", workspace:GetServerTimeNow())
		end
	end
end

local function drive(c: any, pts: { Vector3 }, speed: number?, endSpeed: number?): boolean
	return c.rider:drive(pts, { speed = speed or CFG.SPEED, endSpeed = endSpeed, hold = gateHold, others = othersFor })
end

local function leave(c: any, reason: string)
	if c.leaving then
		return
	end
	c.leaving = true
	c.leaveReason = reason
	hook(c, "onLeave", reason)
	PumpStation.events:Fire("CustomerLeaving", { customerId = c.id, reason = reason, pump = c.pump and c.pump.index })
end

local function runCustomer(c: any, my: number)
	local r = c.rider
	r.onService = function(kind: string, data: any)
		hook(c, "onService", kind, data)
		if kind == "wrongFuel" then
			say(c, "wrongFuel", FuelTypes.label(c.request.fuel), FuelTypes.label(c.request.fuel))
		elseif kind == "fueling" then
			r:setRequestNote("<font size=\"14\">nagkakarga… [fueling]</font>")
		elseif kind == "overfill" then
			-- past the amount asked: annoyed, says so once
			c.mood = c.mood == "angry" and "angry" or "annoyed"
			say(c, "overfill", c.request.amount or 0, c.request.amount or 0)
			r:angry(data and data.player, true)
		elseif kind == "overflow" then
			-- fuel coming out of the tank: angry
			c.mood = "angry"
			say(c, "overflow")
			r:angry(data and data.player, false)
			r:setRequestNote('<font size="14" color="#d8584a">UMAAPAW! [OVERFLOWING!]</font>')
		elseif kind == "spill" then
			r:spill(data.on, data.litres)
		elseif kind == "graded" then
			c.result = data
			if data.grade == "under" then
				c.mood = c.mood == "angry" and "angry" or "annoyed"
				say(c, "underfill")
			elseif data.grade == "perfect" then
				r:setRequestNote('<font size="14">sakto [spot on]</font>')
			end
		elseif kind == "full" then
			r:setRequestNote("<font size=\"14\">puno na [full]</font>")
		elseif kind == "removed" then
			if not c.thanked then
				c.thanked = true
				r:hideRequest()
				if c.mood == "angry" then
					-- no wave, no thanks: a glare and straight out
					say(c, "angryLeave")
					task.delay(2, function()
						leave(c, "angry")
					end)
				else
					r:wave()
					say(c, "thanks")
					task.delay(CFG.THANKS_LEAVE_DELAY, function()
						leave(c, "served")
					end)
				end
			end
		elseif kind == "hungUp" then
			task.delay(1.0, function()
				leave(c, "served")
			end)
		end
	end
	hook(c, "onSpawn")
	r:engine(0.7)
	local alive = drive(c, ARRIVE, CFG.HIGHWAY_SPEED * 0.6, 6)
	if not alive or my ~= token then
		return
	end

	-- a pump, or the queue
	if not c.pump then
		local pump = #queue == 0 and pickPump() or nil
		if pump and pump:reserve(c) then
			c.pump = pump
		end
	end
	if not c.pump then
		local slot = nil
		for i = 1, #QUEUE_SPOTS do
			if not spotTaken[i] then
				slot = i
				break
			end
		end
		slot = slot or 1
		spotTaken[slot] = c
		c.queueSlot = slot
		table.insert(queue, c)
		local spot = QUEUE_SPOTS[slot]
		if not drive(c, { r:position(), V(spot.X * 0.6, -73), V(spot.X, -70.5), spot }) or my ~= token then
			return
		end
		r:setParked(true)
		local waited = 0
		while not c.pump and not c.leaving and my == token do
			task.wait(0.5)
			waited += workspace:GetAttribute("J_PumpsOff") and 0 or 0.5 -- Guard: patience waits during a power failure
			if waited > patienceFor(c) then
				say(c, "impatient")
				leave(c, "impatient")
			end
		end
		removeFrom(queue, c)
		spotTaken[slot] = nil
		c.queueSlot = nil
		r:setParked(false)
		if my ~= token then
			return
		end
		if c.leaving then
			local sx = spot.X < 0 and -1 or 1
			drive(c, exitRoute(sx, r:position(), false))
			return
		end
	end

	-- to the pump
	local pump = c.pump
	if not drive(c, toPump(pump, r:position())) or my ~= token then
		return
	end
	r:setParked(true)
	pump:customerParked(c)
	r:showRequest(c.request.fuel, c.request.amount)
	if c.request.full then
		say(c, "requestFull", FuelTypes.label(c.request.fuel), FuelTypes.label(c.request.fuel))
	else
		say(c, "request", FuelTypes.label(c.request.fuel), c.request.amount, FuelTypes.label(c.request.fuel), c.request.amount)
	end
	hook(c, "onParked")

	-- wait for service (patience only runs while nobody is serving). The pump shows it as CustomerPatience 0..1.
	local waited = 0
	local warned = 0 -- R3: 1 = said "hurry" (patience under half), 2 = said "annoyed" (under a fifth)
	pump.model:SetAttribute("CustomerPatience", 1)
	while not c.leaving and my == token do
		task.wait(0.5)
		local idle = pump.state == S.Awaiting and pump.stage == "none" and not workspace:GetAttribute("J_PumpsOff")
		local limit = patienceFor(c) + (c.stayExtra or 0)
		if idle then
			waited += 0.5
			hook(c, "onWaiting", waited)
			local left = 1 - waited / math.max(1, limit)
			if warned < 1 and left <= 0.5 then
				warned = 1
				say(c, "hurry")
			elseif warned < 2 and left <= 0.2 then
				warned = 2
				c.mood = c.mood == "angry" and "angry" or "annoyed"
				say(c, "annoyed")
			end
			if waited > limit then
				c.mood = "angry"
				say(c, "impatient")
				pump:customerLeftImpatient(c)
				leave(c, "impatient")
			end
		end
		if pump.customer == c then
			pump.model:SetAttribute("CustomerPatience", math.clamp(1 - waited / math.max(1, limit), 0, 1))
		end
	end
	if my ~= token then
		return
	end
	if c.stayExtra and c.stayExtra > 0 then
		task.wait(c.stayExtra) -- profiles can keep a customer around after service
	end
	r:hideRequest()
	r:setParked(false)
	pump:customerGone(c)
	r:engine(0.6)
	drive(c, exitRoute(sideOf(pump), r:position(), true))
end

local function spawnCustomer(profile: any?)
	nextId += 1
	local p = profile or Profiles.pick(rng)
	local tank = Profiles.tank(p, rng)
	local fuel, amount, full = Profiles.request(p, rng, tank)
	local c = { id = nextId, profile = p, tank = tank, mood = "calm", request = { fuel = fuel, amount = amount, full = full } }
	local ok, rider = pcall(Rider.new, nextId, p, rng)
	if not ok then
		warn("[J] forecourt: could not build customer: " .. tostring(rider))
		return nil
	end
	c.rider = rider
	c.cap = rider.cap
	rider.request = c.request
	-- PumpStation talks to the customer object
	c.serviceEvent = function(self, kind, data)
		rider:serviceEvent(kind, data)
	end
	table.insert(customers, c)
	PumpStation.events:Fire("CustomerArrived", { customerId = c.id, profile = p.id, request = c.request, tank = tank })
	local my = token
	task.spawn(function()
		local ok2, err = pcall(runCustomer, c, my)
		if not ok2 then
			warn("[J] forecourt customer error: " .. tostring(err))
		end
		-- whatever happened, clean up
		if c.pump then
			c.pump:customerGone(c)
		end
		removeFrom(queue, c)
		if c.queueSlot then
			spotTaken[c.queueSlot] = nil
		end
		Gate.release(c)
		removeFrom(customers, c)
		rider:destroy()
	end)
	return c
end

-- ---------------------------------------------------------------- director loop
function Director.start(auto: boolean)
	if Director.active then
		Director.auto = Director.auto or auto
		return
	end
	Director.active = true
	Director.auto = auto
	token += 1
	local my = token
	local nextSpawn = os.clock() + CFG.FIRST_DELAY
	Run.log("[forecourt] customers " .. (auto and "on" or "manual"))
	task.spawn(function()
		while my == token do
			task.wait(0.5)
			-- queued customers take pumps in arrival order
			while #queue > 0 do
				local head = queue[1]
				if head.pump or head.leaving then
					table.remove(queue, 1)
					continue
				end
				local pump = pickPump()
				if not pump or not pump:reserve(head) then
					break
				end
				head.pump = pump
				table.remove(queue, 1)
			end
			if Director.auto and os.clock() >= nextSpawn then
				if #customers < CFG.MAX_ACTIVE and #queue < CFG.MAX_QUEUE and not workspace:GetAttribute("J_PumpsOff") then
					spawnCustomer(nil)
				end
				nextSpawn = os.clock() + rng:NextNumber(CFG.GAP[1], CFG.GAP[2])
			end
		end
	end)
end

function Director.stop()
	token += 1
	Director.active = false
	Director.auto = false
	for _, c in table.clone(customers) do
		if c.rider then
			c.rider:destroy()
		end
	end
	customers = {}
	queue = {}
	spotTaken = {}
	Gate.reset()
end

function Director.spawn(profileId: string?): any
	if not Director.active then
		Director.start(false)
	end
	return spawnCustomer(profileId and Profiles.get(profileId) or nil)
end

function Director.customers(): { any }
	return customers
end

return Director
