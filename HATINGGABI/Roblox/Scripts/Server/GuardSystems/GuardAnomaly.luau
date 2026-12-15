-- JATOT - decides when the Guard meets something, and what (ServerScriptService.GuardSystems.GuardAnomaly)
-- Encounters belong to the Guard's tasks. When a task is handed out, plan() decides whether something waits there and at which moment:
--   arrive  the Guard comes near the place       work  while they are busy there       done  right after they finish
--   cam     (camera_check) when they sit down at the monitor
-- It is staged at the place of the task (Ctx:anchor). One encounter at a time; some tasks stay quiet, never more than Pace.MAX_CALM in
-- a row. The stories are in Anomalies/, the tools in AnomalyKit, the numbers in AnomalyConfig.
--
-- remote "Anomaly"
--   server -> client: scare { style, kind, dur, part } | struggle { sec, need, text } | struggleEnd (won) | offer { text, sec } | offerEnd
--                     chase (on) | hurt { amount | down } | fx (kind, value) | clear
--   client -> server: press | act

local here = script.Parent
local Kit = require(here:WaitForChild("GuardKit"))
local K = require(here:WaitForChild("AnomalyKit"))
local Horror = require(here:WaitForChild("GuardHorror"))
local Tasks = require(here:WaitForChild("GuardTasks"))
local Activities = require(here:WaitForChild("GuardActivities"))
local Repairs = require(here:WaitForChild("GuardRepairs"))
local Emergencies = require(here:WaitForChild("GuardEmergencies"))
local S = require(game:GetService("ServerStorage"):WaitForChild("J_Lib"):WaitForChild("Survival"))

local C = K.C
local P = C.Pace
local rng = Kit.rng

local D = {}
D.current = nil :: any

local stories: { [string]: (any) -> boolean } = {}
for _, m in here:WaitForChild("Anomalies"):GetChildren() do
	if m:IsA("ModuleScript") then
		local ok, def = pcall(require, m)
		if not ok then
			warn("[J] anomaly " .. m.Name .. ": " .. tostring(def))
		elseif type(def) == "table" then
			def.use(Activities)
			stories[m.Name] = def.run
		else
			stories[m.Name] = def
		end
	end
end
K.viewing = Activities.viewing

local token = 0
local lastAttack, lastChase, lastEnd = -1e9, -1e9, -1e9
local chases = 0
local recent: { string } = {}
local calm = 0 -- quiet tasks in a row

-- ---------------------------------------------------------------- choosing
local function outdoors(p: Player): boolean
	local r = Kit.able(p)
	return r ~= nil and not K.inStore(r.Position)
end

local function tier(p: Player): string
	local k = math.clamp(S.progress(), 0, 1)
	local w = {}
	for name, a in C.Tiers.early do
		w[name] = a + (C.Tiers.late[name] - a) * k
	end
	local now = os.clock()
	local r = Kit.able(p)
	local h = r and (r.Parent :: Instance):FindFirstChildOfClass("Humanoid")
	if now - lastAttack < P.AFTER_ATTACK or K.protected(p) then
		w.attack = 0
	elseif h and h.Health < 35 then
		w.attack *= 0.25 -- someone who is nearly down gets a chance to find the medkit
	end
	local x = rng:NextNumber() * (w.sight + w.warn + w.attack)
	if x < w.attack then
		return "attack"
	elseif x < w.attack + w.warn then
		return "warn"
	end
	return "sight"
end

local function order(weights: { [string]: number }): { string }
	local pool = {}
	for kind, w in weights do
		if stories[kind] then
			local at = table.find(recent, kind)
			table.insert(pool, { kind, (at == 1 and w * 0.15 or at == 2 and w * 0.5 or w) * -math.log(1 - rng:NextNumber() * 0.999) ^ -1 })
		end
	end
	table.sort(pool, function(a, b) -- heavier ones tend to the front
		return a[2] > b[2]
	end)
	local out = {}
	for _, x in pool do
		table.insert(out, x[1])
	end
	return out
end

-- ---------------------------------------------------------------- running one
local function run(kind: string, p: Player, how: string, pos: Vector3, t: any): any
	local now = os.clock()
	local c = K.new(p, kind, how, pos, {
		task = t,
		canChase = how == "attack" and chases < P.MAX_CHASES and now - lastChase > P.AFTER_CHASE and rng:NextNumber() < 0.55,
	})
	local ok, res = pcall(stories[kind], c)
	c:clean()
	if ok and res == true then
		Kit.Run.log("anomaly " .. kind .. " (" .. how .. ") for " .. p.Name)
	end
	if not ok then
		warn("[J] anomaly " .. kind .. ": " .. tostring(res))
	end
	return c, ok and res == true
end

-- t = the task it belongs to
local function start(p: Player, weights: { [string]: number }, pos: Vector3, t: any, how: string?): boolean
	if D.current or not Kit.shiftOn() or not Kit.able(p) then
		return false
	end
	local my = token
	local level = how or tier(p)
	D.current = { p = p }
	task.spawn(function()
		local met = false
		for i, kind in order(weights) do -- a kind can be impossible right here (no tree, a roof, nobody at the monitor)
			if i > 5 or my ~= token then
				break
			end
			D.current = { p = p, kind = kind, tier = level }
			local c, done = run(kind, p, level, pos, t)
			if my ~= token then
				return
			end
			if done then
				met = c.seen or c.scared or false
				table.insert(recent, 1, kind)
				recent[3] = nil
				local now = os.clock()
				if c.harmed or (c.scared and level == "attack") then
					lastAttack = now
				end
				if c.chased then
					lastChase = now
					chases += 1
				end
				break
			end
		end
		if met then
			lastEnd = os.clock()
		else
			calm = P.MAX_CALM -- nothing fitted, or they never noticed it: the next task gets one
		end
		D.current = nil
	end)
	return true
end

-- ---------------------------------------------------------------- the tasks
local function weightsFor(t: any): { [string]: number }
	local w = table.clone(C.ByTask[t.kind] or C.ByTask.patrol)
	if t.haunt == "cam" then
		return w
	end
	for kind, x in C.ByTask.patrol do -- the others only when the fitting ones can't be there
		w[kind] = w[kind] or x * 0.06
	end
	if t.haunt == "done" then
		w.Kapre, w.LampWoman = nil, nil -- they belong to a tree and a lamp, and the Guard is walking away from those
	end
	return w
end

local function plan(t: any)
	if calm < P.MAX_CALM and rng:NextNumber() > P.HAUNT then
		calm += 1
		return
	end
	calm = 0
	t.ordinary = false
	if t.kind == "camera_check" then
		t.haunt = "cam"
		return
	end
	local x = rng:NextNumber()
	t.haunt = x < P.MOMENT.arrive and "arrive" or x < P.MOMENT.arrive + P.MOMENT.work and "work" or "done"
end

local function free(): boolean
	return not D.current and not Emergencies.current and not Tasks.paused and os.clock() - lastEnd > P.BREATHER
end

local function fire(p: Player, t: any)
	local moment = t.haunt
	local pos, owner = t.pos, t
	if moment == "done" then -- they have turned round: it waits on the way they are going
		local r = Kit.able(p) :: BasePart
		pos, owner = r.Position + (r.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit * 34, nil
	end
	if start(p, weightsFor(t), pos, owner) then
		t.haunt = nil
		Kit.Run.log("anomaly at task " .. t.kind .. " (" .. moment .. ")")
	end
end

-- looked at four times a second
local function watchTasks(dt: number)
	local g = Kit.guard()
	local r = g and Kit.able(g)
	if not g or not r then
		return
	end
	for _, t in Tasks.active do
		if t.haunt and t.pos and not t.ended then
			local d = ((t.pos - r.Position) * Vector3.new(1, 0, 1)).Magnitude
			local stepped = t.steps[1] ~= nil and t.steps[1].done
			t.hauntNear = d < 13 and (t.hauntNear or 0) + dt or 0
			t.hauntFar = t.hauntFar or d > P.ARRIVE
			local now = false
			if t.haunt == "cam" then
				local v = K.viewing[g]
				now = v ~= nil and os.clock() - v.since > 0.6 or stepped and d < P.ARRIVE
			elseif not K.viewing[g] and not Repairs.isOpen(g) then
				now = t.haunt == "arrive" and t.hauntFar and d <= P.ARRIVE or t.haunt ~= "done" and (t.hauntNear > 3 or stepped and d < P.ARRIVE)
			end
			if now and free() then
				fire(g, t)
				return
			end
		end
	end
end

Tasks.hook = function(what: string, t: any, p: Player?)
	if what == "start" then
		plan(t)
	elseif what == "done" and t.haunt then
		local my = token
		local g = Kit.guard()
		if not g or p ~= g then
			calm = P.MAX_CALM
			return
		end
		task.delay(rng:NextNumber(1.5, 3), function() -- the job is done, they turn round
			if my ~= token then
				return
			end
			if free() then
				fire(g, t)
			else
				calm = P.MAX_CALM -- something else is going on: the next task gets it
			end
		end)
	end
end

-- somebody else who walks alone outside, for what comes from the sky or the fence
local function others()
	local list = {}
	for _, q in Kit.Run.players do
		local r = q ~= Kit.guard() and Kit.able(q)
		if r and outdoors(q) and K.alone(q, r) and not K.roof(r.Position) then
			table.insert(list, q)
		end
	end
	if #list > 0 and free() and rng:NextNumber() < 0.5 then
		local q = Kit.pick(list)
		start(q, { Manananggal = 3, Watcher = 2 }, (Kit.able(q) :: BasePart).Position, nil)
	end
end

-- the small things in between: nothing to see, or almost
local AMBIENT = { "flicker", "otherlight", "rattle", "knock", "footsteps", "figure", "flash", "shadow", "hiss", "steps" }
local function ambient()
	local g = Kit.guard()
	local r = g and Kit.able(g)
	if g and r and not D.current and not Emergencies.current and Horror.quiet() > P.AFTER_SCARE and os.clock() - lastEnd > 18 then
		Horror.play(Kit.pick(AMBIENT), g, r.Position)
	end
end

-- ---------------------------------------------------------------- what the rest of the Guard systems call
-- a task reached one of its small scares; true = leave it out
Horror.hook = function(_p: Player, pos: Vector3): boolean
	if D.current then
		return true -- nothing on top of an encounter
	end
	for _, t in Tasks.active do
		if t.haunt and t.pos and (t.pos - pos).Magnitude < 60 then
			return true -- the real thing is about to happen here
		end
	end
	return false
end

function D.message(p: Player, kind: any)
	local c = D.active
	if c and c.p == p then
		if kind == "press" then
			c:press()
		elseif kind == "act" then
			c.acted = true
		end
	end
end
do -- keep hold of the running context for the messages above
	local new = K.new
	K.new = function(...)
		local c = new(...)
		D.active = c
		return c
	end
end
K.remote.OnServerEvent:Connect(function(p: Player, kind: any)
	if Kit.Run.inRun(p) then
		D.message(p, kind)
	end
end)

-- testing (J_GuardDebug = "anomaly:Kapre" or "anomaly:Kapre attack")
function D.test(arg: string)
	local kind, how = string.match(arg, "^(%a+)%s*(%a*)$")
	local g = Kit.guard()
	local r = g and Kit.able(g)
	if not kind or not stories[kind] or not g or not r then
		warn("[J] J_GuardDebug: no anomaly " .. arg .. " (Watcher, LampWoman, Manananggal, Kapre, Tikbalang, OtherGuard + sight/warn/attack), or no Guard")
		return
	end
	if D.current then
		warn("[J] J_GuardDebug: " .. tostring(D.current.kind) .. " is still running")
		return
	end
	lastChase, chases = -1e9, 0
	start(g, { [kind] = 1 }, r.Position, nil, how ~= "" and how or "attack")
end

function D.begin()
	D.stop()
	local my = token
	task.spawn(function()
		while my == token do
			local ok, err = pcall(watchTasks, task.wait(0.25))
			if not ok then
				warn("[J] anomaly director: " .. tostring(err))
				task.wait(5)
			end
		end
	end)
	task.spawn(function()
		while my == token do
			task.wait(rng:NextNumber(P.OTHERS[1], P.OTHERS[2]))
			if my == token then
				local ok, err = pcall(others)
				if not ok then
					warn("[J] anomaly others: " .. tostring(err))
				end
			end
		end
	end)
	task.spawn(function()
		task.wait(45)
		while my == token do
			task.wait(rng:NextNumber(P.AMBIENT[1], P.AMBIENT[2]))
			if my == token then
				local ok, err = pcall(ambient)
				if not ok then
					warn("[J] anomaly ambient: " .. tostring(err))
				end
			end
		end
	end)
end

function D.stop()
	token += 1
	if D.active then
		D.active:clean()
		D.active = nil
	end
	D.current = nil
	lastAttack, lastChase, lastEnd = -1e9, -1e9, -1e9
	chases = 0
	table.clear(recent)
	calm = P.MAX_CALM - 1 -- the first or the second task of the night has one
	K.reset()
end

return D
