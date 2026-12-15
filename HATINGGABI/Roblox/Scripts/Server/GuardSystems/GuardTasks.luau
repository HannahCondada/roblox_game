-- JATOT - the Guard's task list (ServerScriptService.GuardSystems.GuardTasks)
-- Keeps two or three tasks going, chosen at random by weight, and pays for each one exactly once.
-- What a task does in the world lives in GuardActivities (one function per kind).
--
-- A task: { id, kind, title, desc, place, pos, prio, cat, status, steps = {{ text, done }}, ordinary }
--   task:step(i, text?)       marks a requirement done (or changes its text)
--   task:note(i, text)        changes a requirement's text
--   task:own(thing)           Instance, prompt handle or function, cleaned up when the task ends
--   task:claim(key)           reserves a light / fence panel / camera until the task ends
--   task:finish(player, k?)   completes it and pays (k scales the reward)
--   task:cancel(text?)        ends it without pay

local Kit = require(script.Parent:WaitForChild("GuardKit"))
local G = Kit.G
local rng = Kit.rng

local Tasks = {}
Tasks.active = {} :: { any }
Tasks.paused = false -- during an emergency
Tasks.done = 0
Tasks.earned = 0

Tasks.hook = nil :: ((string, any, Player?) -> ())? -- GuardAnomaly: "start" and "done"

local activities: { [string]: (any) -> boolean } = {}
local nextId = 0
local recent: { string } = {}

local Task = {}
Task.__index = Task

-- ---------------------------------------------------------------- what the client sees
local function public(t: any): any
	local steps = {}
	for i, s in t.steps do
		steps[i] = { text = s.text, done = s.done }
	end
	return {
		id = t.id, kind = t.kind, title = t.title, desc = t.desc, place = t.place, pos = t.pos,
		prio = t.prio, cat = t.cat, status = t.status, steps = steps, reward = G.Reward[t.prio],
	}
end

function Tasks.push(p: Player?)
	local list = {}
	for _, t in Tasks.active do
		table.insert(list, public(t))
	end
	Kit.send(p or Kit.guard(), "tasks", { list = list, done = Tasks.done, earned = Tasks.earned, paused = Tasks.paused })
end

-- ---------------------------------------------------------------- task methods
function Task:own(thing: any): any
	table.insert(self.janitor, thing)
	return thing
end

function Task:claim(key: string): boolean
	if not Kit.claim(key) then
		return false
	end
	table.insert(self.janitor, function()
		Kit.free(key)
	end)
	return true
end

function Task:prompt(o: any): any
	return self:own(Kit.prompt(o))
end

function Task:step(i: number, text: string?)
	local s = self.steps[i]
	if not s or self.ended then
		return
	end
	s.done = true
	s.text = text or s.text
	self.touched = os.clock()
	self.status = "GINAGAWA [IN PROGRESS]"
	Tasks.push()
end

function Task:note(i: number, text: string)
	if self.steps[i] and not self.ended then
		self.steps[i].text = text
		self.touched = os.clock()
		self.status = "GINAGAWA [IN PROGRESS]"
		Tasks.push()
	end
end

function Task:move(pos: Vector3, place: string?)
	self.pos = pos
	self.place = place or self.place
	Tasks.push()
end

local function clean(t: any)
	for i = #t.janitor, 1, -1 do
		local x = t.janitor[i]
		local ok, err = pcall(function()
			if type(x) == "function" then
				x()
			else
				x:Destroy()
			end
		end)
		if not ok then
			warn("[J] guard task cleanup: " .. tostring(err))
		end
	end
	table.clear(t.janitor)
	local at = table.find(Tasks.active, t)
	if at then
		table.remove(Tasks.active, at)
	end
end

function Tasks.pay(p: Player, pesos: number)
	p:SetAttribute("J_ShiftPesos", (p:GetAttribute("J_ShiftPesos") or 0) + pesos)
end

function Task:finish(p: Player?, k: number?)
	if self.ended then
		return -- paid once, whatever happens
	end
	self.ended = true
	for _, s in self.steps do
		s.done = true
	end
	clean(self)
	local pesos = math.floor(G.Reward[self.prio] * (k or 1) + 0.5)
	Tasks.done += 1
	local guard = Kit.guard()
	if p and Kit.isGuard(p) then
		Tasks.earned += pesos
		Tasks.pay(p, pesos)
		Kit.send(p, "taskDone", { title = self.title, pesos = pesos, good = (k or 1) >= 1 })
	elseif guard then
		Kit.alert("good", "TAPOS NA [DONE]", string.format("%s — inayos ni %s. [Handled by %s.]", self.title, p and p.DisplayName or "?", p and p.DisplayName or "?"))
	end
	Kit.Run.log("guard task done: " .. self.kind)
	Tasks.push()
	if Tasks.hook then
		Tasks.hook("done", self, p)
	end
end

function Task:cancel(text: string?)
	if self.ended then
		return
	end
	self.ended = true
	clean(self)
	if text then
		Kit.alert("info", self.title, text)
	end
	Tasks.push()
end

-- ---------------------------------------------------------------- starting
function Tasks.start(kind: string): any
	local def = G.Tasks[kind]
	local fn = activities[kind]
	if not def or not fn then
		return nil
	end
	nextId += 1
	local t = setmetatable({
		id = nextId, kind = kind, title = def.title, cat = G.CategoryText[def.cat], prio = def.prio, desc = "", place = "", pos = nil,
		steps = {}, status = "BAGO [ASSIGNED]", janitor = {}, ended = false, touched = os.clock(),
		ordinary = rng:NextNumber() < G.Pace.ORDINARY, investigation = def.cat == "Investigation",
	}, Task)
	local ok, good = pcall(fn, t)
	if not ok or good ~= true then
		if not ok then
			warn("[J] guard task " .. kind .. ": " .. tostring(good))
		end
		t.ended = true
		clean(t)
		return nil
	end
	table.insert(Tasks.active, t)
	table.insert(recent, 1, kind)
	recent[G.Pace.RECENT + 1] = nil
	if t.place == "" and t.pos then
		t.place = Kit.placeName(t.pos)
	end
	local level = (kind == "camera_fix" or kind == "camera_check") and "cctv" or def.prio == "HIGH" and "warn" or "info"
	Kit.alert(level, def.title, t.alert or t.desc, 8)
	Tasks.push()
	Kit.Run.log("guard task: " .. kind .. " (" .. t.place .. ")")
	if Tasks.hook then
		Tasks.hook("start", t)
	end
	return t
end

local function choose(): string?
	local running = {}
	for _, t in Tasks.active do
		running[t.kind] = true
	end
	for pass = 1, 2 do
		local pool, total = {}, 0
		for kind, def in G.Tasks do
			if activities[kind] and not running[kind] and (pass == 2 or not table.find(recent, kind)) then
				total += def.weight
				table.insert(pool, { kind = kind, w = def.weight })
			end
		end
		if total > 0 then
			local roll = rng:NextNumber() * total
			for _, c in pool do
				roll -= c.w
				if roll <= 0 then
					return c.kind
				end
			end
			return pool[#pool].kind
		end
	end
	return nil
end

-- ---------------------------------------------------------------- the running shift
local running = false
local runToken = 0
function Tasks.begin()
	Tasks.stop()
	running = true
	runToken += 1
	local my = runToken
	Tasks.done = 0
	Tasks.earned = 0
	Tasks.paused = false
	table.clear(recent)
	local function loop()
		local target = G.Pace.MIN_ACTIVE
		local nextAt = os.clock() + G.Pace.FIRST_TASK
		while running and my == runToken do
			task.wait(1)
			if not running or my ~= runToken then
				break
			end
			local now = os.clock()
			-- an investigation nobody looks into goes cold
			for _, t in table.clone(Tasks.active) do
				if t.investigation and not Tasks.paused and now - t.touched > 300 then
					t:cancel("Lumipas na, wala nang makita. [It went cold.]")
				end
			end
			if not Tasks.paused and Kit.guard() and #Tasks.active < target and now >= nextAt then
				for _ = 1, 4 do -- a kind can be impossible right now (every light is fine, the panel is claimed...)
					local kind = choose()
					if not kind or Tasks.start(kind) then
						break
					end
				end
				target = rng:NextInteger(G.Pace.MIN_ACTIVE, G.Pace.MAX_ACTIVE)
				nextAt = os.clock() + rng:NextNumber(G.Pace.GAP[1], G.Pace.GAP[2])
			end
		end
	end
	task.spawn(loop)
end

function Tasks.stop()
	running = false
	for _, t in table.clone(Tasks.active) do
		t.ended = true
		clean(t)
	end
	table.clear(Tasks.active)
	Tasks.push()
end

function Tasks.pause(on: boolean)
	Tasks.paused = on
	for _, t in Tasks.active do
		t.touched = os.clock()
	end
	Tasks.push()
end

function Tasks.find(id: any): any
	for _, t in Tasks.active do
		if t.id == id then
			return t
		end
	end
	return nil
end

function Tasks.register(kind: string, fn: (any) -> boolean)
	activities[kind] = fn
end

return Tasks
