-- JATOT - CRITICAL POWER FAILURE (GuardSystems.Emergencies.PowerFailure)
-- The whole station goes dark. Two fuseboxes, A in the Main Electrical Room and B in the rear Generator Room, each with
-- its own random wiring. Any role may repair; one player per box; power returns only when both are done.
--
-- It can't get stuck: a box keeps its progress when its player leaves, and one player may do both boxes when there is
-- nobody else on their feet, or when the other box has had nobody at it for GuardConfig.Pace.SOLO_GRACE seconds.

local Guard = script.Parent.Parent
local Kit = require(Guard:WaitForChild("GuardKit"))
local Power = require(Guard:WaitForChild("GuardPower"))
local Repairs = require(Guard:WaitForChild("GuardRepairs"))
local Doors = require(Guard:WaitForChild("GuardDoors"))
local Horror = require(Guard:WaitForChild("GuardHorror"))
local Tasks = require(Guard:WaitForChild("GuardTasks"))
local Activities = require(Guard:WaitForChild("GuardActivities"))

local G = Kit.G
local rng = Kit.rng
local AREAS = { "perimeter", "canopy", "store", "cr", "rooms" }
local ROOM = { A = "Main Electrical Room", B = "Rear Generator Room" }

local P = { id = "power" }
local live: any = nil -- the running failure

local function status(b: any): string
	if b.done then
		return "done"
	end
	return Repairs.user(b.key) and "working" or "waiting"
end

local function view(): any
	local boxes = {}
	for id, b in live.boxes do
		local user = Repairs.user(b.key)
		local who = b.done and b.doneName or user and user.DisplayName
		local role = b.done and b.doneRole or user and Kit.roleLabel(user)
		boxes[id] = { status = status(b), who = who or nil, role = role or nil, room = ROOM[id], pos = b.at }
	end
	return { phase = live.phase, boxes = boxes, stage = live.stage }
end

local function push(p: Player?)
	if not live then
		return
	end
	if p then
		Kit.send(p, "power", view())
	else
		Kit.sendAll("power", view())
	end
end

local function ableCount(): number
	local n = 0
	for _, p in Kit.Run.players do
		if Kit.able(p) then
			n += 1
		end
	end
	return n
end

-- may this player work on this box?
local function mayRepair(p: Player, b: any): boolean
	local other = live.boxes[b.id == "A" and "B" or "A"]
	if not other.done or other.doneBy ~= p.UserId then
		return true
	end
	if ableCount() < 2 or os.clock() - math.max(other.doneAt, b.idleSince) >= G.Pace.SOLO_GRACE then
		return true
	end
	local left = math.ceil(G.Pace.SOLO_GRACE - (os.clock() - math.max(other.doneAt, b.idleSince)))
	Kit.notice(p, string.format("Dalawang tao ang kailangan. Tawagin ang kasama mo. (%d s) [This box needs a second person.]", left), 4)
	return false
end

-- ---------------------------------------------------------------- the power comes back, one circuit at a time
local function restore(my: any)
	my.phase = "restoring"
	for _, b in my.boxes do
		b.handle:show(false)
	end
	push()
	Activities.runGenerator(30)
	Kit.sound("breaker_reset", my.boxes.A.at, { Volume = 1, RollOffMaxDistance = 200 })
	local order = {
		{ "rooms", "Mga silid [Service rooms]" }, { "perimeter", "Mga ilaw sa paligid [Perimeter lights]" },
		{ "canopy", "Mga pompa [Fuel pumps]" }, { "store", "Tindahan at CCTV [Store and CCTV]" }, { "cr", "CR [Restroom]" },
	}
	for _, s in order do
		task.wait(1.3)
		if live ~= my then
			return
		end
		my.stage = s[2]
		Power.restore(s[1], "outage")
		if s[1] == "canopy" then
			Power.setPumps(true)
		elseif s[1] == "store" then
			Power.setCCTV(true)
		end
		for _, p in Kit.Run.players do
			local r = Kit.able(p)
			if r then
				Kit.sound("breaker_trip", r.Position + Vector3.new(0, 12, 0), { Volume = 0.35, PlaybackSpeed = 0.9 })
				break
			end
		end
		push()
	end
	task.wait(1)
	if live ~= my then
		return
	end
	Power.emergencyLights(false)
	Doors.everyone = false
	-- everyone who finished a box is paid once
	local names, paid = {}, {}
	for _, id in { "A", "B" } do
		local b = my.boxes[id]
		if b.doneBy and not paid[b.doneBy] then
			paid[b.doneBy] = true
			table.insert(names, string.format("%s (%s)", b.doneName, b.doneRole))
			local p = game:GetService("Players"):GetPlayerByUserId(b.doneBy)
			if p and Kit.Run.inRun(p) then
				Tasks.pay(p, G.Reward.CRITICAL)
				if Kit.isGuard(p) then
					Tasks.earned += G.Reward.CRITICAL
				end
			end
		end
	end
	my.phase = "done"
	Kit.sendAll("power", { phase = "done", names = names, pesos = G.Reward.CRITICAL })
	P.clean(my)
	my.finish()
end

-- ---------------------------------------------------------------- scares: at most three, never on the puzzle itself
local function scares(my: any)
	local left = rng:NextInteger(1, 3)
	task.wait(rng:NextNumber(14, 24))
	while live == my and my.phase == "fail" and left > 0 do
		local workers = {}
		for _, b in my.boxes do
			local u = Repairs.user(b.key)
			if u then
				table.insert(workers, { p = u, at = b.at })
			end
		end
		if #workers > 0 then
			left -= 1
			local w = Kit.pick(workers)
			local kind = Kit.pick({ "knock", "voice", "behind", "figure", "footsteps", "flash" })
			if kind == "flash" then
				-- the dead lamps catch for a moment; something stands under them
				Power.spark(w.at)
				local r = Kit.able(w.p)
				if r then
					Horror.figure(Vector3.new(r.Position.X, 0.2, r.Position.Z) - r.CFrame.LookVector * Vector3.new(16, 0, 16), r.Position, 5)
				end
				Power.restore("rooms", "outage")
				task.wait(0.5)
				if live == my and my.phase == "fail" then
					Power.cut("rooms", "outage")
				end
			else
				Horror.play(kind, w.p, w.at)
			end
			task.wait(rng:NextNumber(22, 40))
		else
			task.wait(2)
		end
	end
end

-- ---------------------------------------------------------------- start / stop
function P.canStart(): boolean
	return ableCount() >= 1
end

function P.start(finish: () -> ())
	local my: any = { phase = "fail", stage = nil, finish = finish, boxes = {}, conns = {} }
	live = my
	for _, a in AREAS do
		Power.cut(a, "outage")
	end
	Power.setPumps(false)
	Power.setCCTV(false)
	Power.emergencyLights(true)
	Doors.everyone = true

	for id, model in { A = Kit.root.Electrical.FuseboxA, B = Kit.root.Electrical.FuseboxB } do
		local at = (model:GetPivot() * CFrame.new(0, 0, -1.8)).Position
		local leaf: Model? = nil
		for _, d in model:GetChildren() do
			if d:IsA("Model") and d:GetAttribute("ClosedCF") then
				leaf = d
			end
		end
		local b: any = { id = id, key = "outage:" .. id, at = at, leaf = leaf, model = model, done = false, idleSince = os.clock(), puzzle = Repairs.make("wires", rng:NextInteger(4, 6)) }
		my.boxes[id] = b
		Power.lamps(model, "fault")
		b.handle = Kit.prompt({
			at = at, action = "Ayusin ang Fusebox " .. id .. " [Repair]", object = ROOM[id], who = "Any", dist = 8,
			fn = function(p: Player)
				if live ~= my or b.done or not mayRepair(p, b) then
					return
				end
				Power.swing(leaf, true)
				if Kit.isGuard(p) then
					Kit.useToolbox(p)
				end
				Repairs.open(p, {
					puzzle = b.puzzle, key = b.key, at = at, title = "FUSEBOX " .. id, place = ROOM[id],
					onStrike = function()
						Power.spark(at)
					end,
					onClose = function()
						b.idleSince = os.clock()
						if live == my then
							task.defer(push)
						end
					end,
					onDone = function(q: Player)
						if live ~= my or b.done then
							return
						end
						b.done = true
						b.doneAt = os.clock()
						b.doneBy = q.UserId
						b.doneName = q.DisplayName
						b.doneRole = Kit.roleLabel(q)
						b.handle:show(false)
						Power.lamps(model, "ok")
						Power.swing(leaf, false)
						Kit.sound("breaker_reset", at, { Volume = 1, RollOffMaxDistance = 90 })
						push()
						if my.boxes.A.done and my.boxes.B.done then
							task.spawn(restore, my)
						end
					end,
				})
				push()
			end,
		})
	end

	for _, p in Kit.Run.players do
		local r = Kit.able(p)
		if r then
			Kit.sound("breaker_trip", r.Position + Vector3.new(0, 10, 0), { Volume = 0.9, PlaybackSpeed = 0.7 })
		end
	end
	push()
	local guard = Kit.guard()
	for _, p in Kit.Run.players do
		Kit.send(p, "outage", { main = guard == nil or p == guard })
	end
	task.delay(5, function()
		if live == my and guard and guard.Parent then
			Kit.radio(nil, "GUARD " .. guard.DisplayName, "Brownout! Isa sa Electrical Room, isa sa Generator Room sa likod. [One to the Electrical Room, one to the Generator Room.]")
		end
	end)
	task.spawn(scares, my)
end

function P.clean(my: any)
	for _, b in my.boxes do
		Repairs.closeKey(b.key)
		b.handle:Destroy()
		Power.swing(b.leaf, false)
		Power.lamps(b.model, "ok")
	end
	if live == my then
		live = nil
	end
end

-- the shift ended in the middle of it
function P.stop()
	local my = live
	if my then
		P.clean(my)
		for _, a in AREAS do
			Power.restore(a, "outage")
		end
		Power.setPumps(true)
		Power.setCCTV(true)
		Power.emergencyLights(false)
		Doors.everyone = false
		Kit.sendAll("power", { phase = "off" })
	end
end

function P.sync(p: Player)
	push(p)
end

return P
