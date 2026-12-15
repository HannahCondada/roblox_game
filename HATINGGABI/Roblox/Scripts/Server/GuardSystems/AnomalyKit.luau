-- JATOT - what every anomaly needs on the server (ServerScriptService.GuardSystems.AnomalyKit)
-- An encounter is a context `c`: one player, one entity kind, one tier ("sight" | "warn" | "attack"). The modules in Anomalies/ only
-- tell the story; where things may stand, who sees whom, chases, struggles and damage are decided here.
-- The server moves an invisible hitbox (tag AnomalyConfig.TAG). AnomalyClient draws the creature on it and plays the jumpscares.

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local here = script.Parent
local Kit = require(here:WaitForChild("GuardKit"))
local Power = require(here:WaitForChild("GuardPower"))
local Repairs = require(here:WaitForChild("GuardRepairs"))
local Modules = ReplicatedStorage:WaitForChild("Modules")
local C = require(Modules:WaitForChild("AnomalyConfig"))
local Remotes = require(Modules:WaitForChild("Remotes"))
local S = require(ServerStorage:WaitForChild("J_Lib"):WaitForChild("Survival"))

local rng = Kit.rng
local remote = Remotes.get(C.REMOTE)

local K = {}
K.C = C
K.Kit = Kit
K.Power = Power
K.rng = rng
K.remote = remote
K.viewing = {} :: { [Player]: any } -- GuardAnomaly puts GuardActivities.viewing here: who is at the CCTV monitor

local folder = workspace:FindFirstChild("J_Anomalies") or Instance.new("Folder")
folder.Name = "J_Anomalies"
folder.Parent = workspace

local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis

-- ---------------------------------------------------------------- looking at the world
local function params(): RaycastParams
	local skip: { Instance } = { folder, Kit.runtime }
	for _, p in Kit.Run.players do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	local r = RaycastParams.new()
	r.FilterType = Enum.RaycastFilterType.Exclude
	r.FilterDescendantsInstances = skip
	r.RespectCanCollide = true -- leaves and grass neither hide nor carry anything
	return r
end

-- the floor under a point, near the height y
function K.ground(pos: Vector3, y: number?): Vector3?
	local from = Vector3.new(pos.X, (y or 0) + 7, pos.Z)
	local hit = workspace:Raycast(from, Vector3.new(0, -24, 0), params())
	return hit and hit.Normal.Y > 0.75 and hit.Position or nil
end

function K.clear(a: Vector3, b: Vector3): boolean
	return workspace:Raycast(a, b - a, params()) == nil
end

-- like clear, for a camera: anything you can see blocks, also the awning and the leaves that nobody bumps into
function K.visible(a: Vector3, b: Vector3): boolean
	local r = params()
	r.RespectCanCollide = false
	for _ = 1, 8 do
		local hit = workspace:Raycast(a, b - a, r)
		if not hit then
			return true
		elseif hit.Instance.Transparency < 0.8 then
			return false
		end
		r:AddToFilter(hit.Instance)
	end
	return false
end

local function isTree(d: Instance): boolean
	local x: Instance? = d
	for _ = 1, 5 do
		if not x then
			return false
		end
		if string.find(x.Name, "Tree") then
			return true
		end
		x = x.Parent
	end
	return false
end

-- a roof overhead: the store, the canopy, the rooms, the restroom...
function K.roof(pos: Vector3): Vector3?
	local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, 46, 0), params())
	if hit and not isTree(hit.Instance) then
		return hit.Position
	end
	return nil
end

function K.outsideLot(pos: Vector3): boolean
	return math.abs(pos.X) > 111 or pos.Z > 76 or pos.Z < -92
end

function K.inStore(pos: Vector3): boolean
	return math.abs(pos.X) < 25 and pos.Z > -2 and pos.Z < 33
end

local function roomFor(at: Vector3, size: Vector3): boolean
	local o = OverlapParams.new()
	o.FilterType = Enum.RaycastFilterType.Exclude
	o.FilterDescendantsInstances = { folder, Kit.runtime }
	o.RespectCanCollide = true
	o.MaxParts = 1
	return #workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, size.Y / 2 + 0.8, 0)), Vector3.new(size.X * 0.8, size.Y - 0.8, size.Z * 0.8), o) == 0
end

-- nobody else on the shift is near
function K.alone(p: Player, r: BasePart): boolean
	for _, q in Kit.Run.players do
		local o = q ~= p and Kit.able(q)
		if o and (o.Position - r.Position).Magnitude < 30 then
			return false
		end
	end
	return true
end

local trees: { Vector3 }? = nil
function K.trees(): { Vector3 }
	if not trees then
		local list = {}
		local env = workspace:FindFirstChild("Environment")
		for _, d in (env or workspace):GetDescendants() do
			if d:IsA("Model") and (string.find(d.Name, "^CoconutTree") or d.Name == "ForestTree") then
				local q = d:GetPivot().Position
				if math.abs(q.X) < 190 and math.abs(q.Z) < 190 then
					table.insert(list, q)
				end
			end
		end
		trees = list
	end
	return trees :: { Vector3 }
end

-- ---------------------------------------------------------------- health
local safeUntil: { [Player]: number } = {}
function K.protected(p: Player): boolean
	return os.clock() < (safeUntil[p] or 0) or p:GetAttribute("J_Hidden") ~= nil
end
function K.protect(p: Player, sec: number)
	safeUntil[p] = math.max(safeUntil[p] or 0, os.clock() + sec)
end

-- the only way an anomaly takes health. Returns true when it landed
function K.hurt(p: Player, amount: number): boolean
	local r = Kit.able(p)
	local h = r and (r.Parent :: Instance):FindFirstChildOfClass("Humanoid")
	if not r or not h or K.protected(p) then
		return false
	end
	K.protect(p, C.Pace.PROTECT)
	if h.Health - amount < C.DOWN_AT then
		h.Health = math.max(h.Health, C.REVIVE_HEALTH) -- they get this back with the revive; the knock-down itself is the cost
		S.down(p)
		remote:FireClient(p, "hurt", { down = true })
	else
		h.Health -= amount
		remote:FireClient(p, "hurt", { amount = amount })
	end
	return true
end

-- ---------------------------------------------------------------- entities
local Entity = {}
Entity.__index = Entity

function Entity:anim(name: string)
	if self.part:GetAttribute("Anim") ~= name then
		self.part:SetAttribute("Anim", name)
	end
end
function Entity:again(name: string) -- plays it from the start even if it is already on
	self.part:SetAttribute("AnimN", (self.part:GetAttribute("AnimN") or 0) + 1)
	self.part:SetAttribute("Anim", name)
end
function Entity:pos(): Vector3
	return self.cf.Position
end
function Entity:set(cf: CFrame)
	self.cf = cf
	self.part.CFrame = cf * CFrame.new(0, self.part.Size.Y / 2, 0)
end
-- turn toward a point, at most deg per second. Returns the angle that is left
function Entity:face(at: Vector3, deg: number, dt: number): number
	local to = (at - self.cf.Position) * FLAT
	if to.Magnitude < 0.2 then
		return 0
	end
	local look = self.cf.LookVector
	local left = math.deg(math.atan2(look:Cross(to.Unit).Y, look:Dot(to.Unit)))
	local turn = math.clamp(left, -deg * dt, deg * dt)
	self:set(self.cf * CFrame.Angles(0, math.rad(turn), 0))
	return math.abs(left - turn)
end
-- one step over the ground
function Entity:walk(to: Vector3, speed: number, dt: number)
	local here_ = self.cf.Position
	local d = (to - here_) * FLAT
	if d.Magnitude < 0.3 then
		return
	end
	local next_ = here_ + d.Unit * math.min(speed * dt, d.Magnitude)
	local g = K.ground(next_, here_.Y)
	if g and math.abs(g.Y - here_.Y) < 4 then
		next_ = Vector3.new(next_.X, here_.Y + (g.Y - here_.Y) * math.min(1, dt * 10), next_.Z)
	end
	self:set(CFrame.lookAt(next_, next_ + self.cf.LookVector * FLAT))
	self:face(to, 420, dt)
end
function Entity:vanish(fast: boolean?)
	if self.gone then
		return
	end
	self.gone = true
	self:anim("vanish")
	self.part:SetAttribute("Fade", fast and 0.12 or 0.7)
	task.delay(fast and 0.4 or 1.1, function()
		self.model:Destroy()
	end)
end
function Entity:Destroy()
	self.gone = true
	self.model:Destroy()
end

-- ---------------------------------------------------------------- the context of one encounter
local Ctx = {}
Ctx.__index = Ctx

function K.new(p: Player, kind: string, tier: string, pos: Vector3, opts: any?): any
	return setmetatable({
		p = p, kind = kind, tier = tier, pos = pos, def = C.Kinds[kind], K = K, Kit = Kit, rng = rng, T = C.Text,
		char = p.Character, list = {}, undo = {}, live = true, harmed = false, chased = false, canChase = opts and opts.canChase or false,
		task = opts and opts.task or nil, presses = 0, acted = false,
	}, Ctx)
end

-- the player can still be part of it
function Ctx:ok(): boolean
	return self.live and Kit.shiftOn() and self.p.Character == self.char and Kit.able(self.p) ~= nil
end
function Ctx:root(): BasePart
	return Kit.able(self.p) :: BasePart
end
-- what the encounter is about: the task's place, or the player when that is far away
function Ctx:anchor(): Vector3
	local t = self.task
	local at = t and t.pos or self.pos
	return ((at - self:at()) * FLAT).Magnitude < 60 and at or self:at()
end
function Ctx:at(): Vector3
	return self:root().Position
end
function Ctx:attack(): boolean
	return self.tier == "attack"
end
function Ctx:busy(): boolean -- the repair panel or the monitor is on their screen
	return K.viewing[self.p] ~= nil or Repairs.isOpen(self.p)
end

function Ctx:wait(sec: number): boolean
	local t0 = os.clock()
	while self:ok() and os.clock() - t0 < sec do
		task.wait(0.1)
	end
	return self:ok()
end
-- calls fn(dt) twenty times a second until it returns something; "time" after sec, "over" when the player is out of it
function Ctx:watch(sec: number, fn: (number) -> any): any
	local t0, last = os.clock(), os.clock()
	while true do
		task.wait(0.05)
		if not self:ok() then
			return "over"
		end
		local now = os.clock()
		local r = fn(now - last)
		last = now
		if r ~= nil then
			return r
		end
		if now - t0 > sec then
			return "time"
		end
	end
end

function Ctx:say(text: string, dur: number?)
	Kit.say(self.p, text, dur or 5)
end
function Ctx:fx(kind: string, v: any?)
	remote:FireClient(self.p, "fx", kind, v)
end
function Ctx:later(fn: () -> ()) -- always runs when the encounter ends
	table.insert(self.undo, fn)
end

-- does the player have this point in view? (their body turns with the camera). deg = half of the cone
function Ctx:sees(at: Vector3, deg: number): boolean
	if K.viewing[self.p] then
		return false -- they are looking at the monitor
	end
	local r = self:root()
	local to = (at - r.Position) * FLAT
	if to.Magnitude > 1 and math.deg(math.acos(math.clamp((r.CFrame.LookVector * FLAT).Unit:Dot(to.Unit), -1, 1))) > deg then
		return false
	end
	return K.clear(r.Position + Vector3.new(0, 1.6, 0), at)
end
function Ctx:seesE(e: any, deg: number): boolean
	local yes = self:sees(e:pos() + Vector3.new(0, self.def.eye, 0), deg)
	if yes and deg <= 50 and self:dist(e) < 65 then
		self.seen = true -- GuardAnomaly: an encounter nobody noticed does not count
	end
	return yes
end
function Ctx:dist(e: any): number
	return ((e:pos() - self:at()) * FLAT).Magnitude
end

-- a spot for it: o = { min, max, lot = "in"|"out"?, hidden?, open? (no roof over it), behind? (degrees each side of their back),
--   by? (measured from this point instead of the player), away? (least distance to the player) }
-- With `by`, a spot in front of the player comes first, then one they could see by turning round. (Spawn those with an omen.)
function Ctx:place(o: any): Vector3?
	local r = self:root()
	local here_ = r.Position
	local feet = here_.Y - 3
	local back = math.atan2(-r.CFrame.LookVector.Z, -r.CFrame.LookVector.X)
	local spare: Vector3?, better: Vector3? = nil, nil
	for _ = 1, o.by and 70 or 40 do
		local a = o.behind and back + math.rad(rng:NextNumber(-o.behind, o.behind)) or rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(o.min, o.max)
		local q = (o.by or here_) + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		if o.away and ((q - here_) * FLAT).Magnitude < o.away then
			continue
		end
		local out = K.outsideLot(q)
		if (o.lot == "in" and out) or (o.lot == "out" and not out) then
			continue
		end
		local g = K.ground(q, feet)
		if not g or math.abs(g.Y - feet) > 5 or not roomFor(g, self.def.size) then
			continue
		end
		if o.open and K.roof(g) then
			continue
		end
		if o.hidden and self:sees(g + Vector3.new(0, self.def.eye, 0), 62) then
			continue -- never pops up in front of the camera
		end
		if o.by then
			local eye = g + Vector3.new(0, self.def.eye, 0)
			if not self:sees(eye, 180) then
				spare = spare or g
				continue
			elseif not self:sees(eye, 30) then
				better = better or g
				continue
			end
		end
		return g
	end
	return better or o.lot ~= "out" and spare or nil -- nobody sees it behind a sheet metal fence
end

-- o: { look = Vector3?, anim?, cctv?, clone?, omen? }
-- omen: the flashlight stutters first, then it is there; the player gets a hint, and it makes itself heard until it has been seen
function Ctx:spawn(at: Vector3, o: any?): any
	o = o or {}
	if o.omen then
		self:fx("flashlight", 1.3)
		self:fx("static", 1)
		self:wait(0.7)
	end
	local part = Instance.new("Part")
	part.Name = self.kind
	part.Size = self.def.size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part:SetAttribute("Kind", self.kind)
	part:SetAttribute("Anim", o.anim or "idle")
	part:SetAttribute("Target", self.p.UserId)
	part:SetAttribute("Look", o.follow ~= false)
	if o.cctv then -- exists only on this player's monitor
		part:SetAttribute("CCTV", true)
		part:SetAttribute("Only", self.p.UserId)
	end
	if o.clone then
		part:SetAttribute("Clone", o.clone)
	end
	local m = Instance.new("Model")
	m.Name = self.kind
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local e = setmetatable({ part = part, model = m, cf = CFrame.new(at), gone = false }, Entity)
	local look = o.look or self:at()
	local flat = Vector3.new(look.X, at.Y, look.Z)
	e:set((flat - at).Magnitude > 0.1 and CFrame.lookAt(at, flat) or CFrame.new(at))
	part.Parent = m
	CollectionService:AddTag(part, C.TAG)
	m.Parent = folder
	table.insert(self.list, e)
	if o.omen then
		self:say(C.Hint[self.kind], 5)
		task.spawn(function()
			local n = 0
			while self:ok() and not e.gone and n < 5 do
				if self:seesE(e, 32) and self:dist(e) < 60 then
					return
				end
				n += 1
				Kit.sound(C.Cue[self.kind], e:pos() + Vector3.new(0, self.def.eye, 0), { Volume = 1, RollOffMinDistance = 20, RollOffMaxDistance = 130 })
				task.wait(5.5)
			end
		end)
	end
	return e
end

-- ---------------------------------------------------------------- jumpscares
-- style: "face" | "lunge" | "behind" | "cctv" | "ambush". The client plays it; everyone else sees the thing standing over the player
function Ctx:scare(style: string, e: any?, dur: number?): boolean
	if not self:ok() then
		return false
	end
	local d = dur or (style == "behind" and 1.5 or style == "ambush" and 1.2 or 1.35)
	if style ~= "cctv" then
		Repairs.close(self.p) -- the panel must not sit between them
	end
	remote:FireClient(self.p, "scare", { style = style, kind = self.kind, dur = d, part = e and e.part or nil })
	if e and style ~= "cctv" then
		local r = self:root()
		local to = r.CFrame.LookVector * FLAT
		local at = r.Position + to.Unit * (self.def.size.Z / 2 + 2.6)
		local y = self.kind == "Manananggal" and r.Position.Y - 2 or r.Position.Y - 3
		e:set(CFrame.lookAt(Vector3.new(at.X, y, at.Z), Vector3.new(r.Position.X, y, r.Position.Z)))
		e:again("scare")
	end
	self.scared = true
	return self:wait(d)
end

-- they have to break free: n presses in sec seconds. The server counts
function Ctx:struggle(sec: number, n: number): boolean
	self.presses = 0
	remote:FireClient(self.p, "struggle", { sec = sec, need = n, text = C.Text.struggle })
	local won = self:watch(sec + 0.15, function()
		return self.presses >= n and "free" or nil
	end) == "free"
	remote:FireClient(self.p, "struggleEnd", won)
	return won
end
function Ctx:press() -- from the client, through GuardAnomaly
	local now = os.clock()
	if now - (self.lastPress or 0) > 0.07 then
		self.lastPress = now
		self.presses += 1
	end
end

function Ctx:hurt(): boolean
	if K.hurt(self.p, self.def.damage) then
		self.harmed = true
		return true
	end
	return false
end

-- it has them: the scare, then a moment to break free, then the claws
function Ctx:maul(e: any, style: string)
	if not self:scare(style, e) then
		return
	end
	if self:struggle(2.6, 8) then
		K.protect(self.p, C.Pace.PROTECT)
		self:say(C.Text.escaped, 4)
	elseif self:ok() then
		e:again("attack")
		self:wait(0.45)
		if self:ok() then
			self:hurt()
		end
		self:wait(0.5)
	end
	e:vanish()
end

-- it was not looked at, or it lost its patience: now it stands right behind them. Turning round in time means a fright and no more
function Ctx:stalk()
	while self:busy() do
		if not self:wait(1) then
			return
		end
	end
	local clone = self.kind == "OtherGuard" and self.p.UserId or nil
	local at = self:ok() and self:place({ min = 6, max = 9, hidden = true, behind = 50 })
	if not at then
		return
	end
	local e = self:spawn(at, { clone = clone })
	Kit.sound("ent_breath", e:pos() + Vector3.new(0, 5, 0), { Volume = 1, RollOffMaxDistance = 40 })
	self:say(C.Text.behind, 3)
	local r = self:watch(6, function(dt)
		if self:seesE(e, 50) then
			return "turned"
		end
		if self:dist(e) > 34 then
			return "left"
		end
		if self:dist(e) > 6.5 then
			e:anim("walk")
			e:walk(self:at(), 12, dt)
		else
			e:anim("idle")
			e:face(self:at(), 400, dt)
		end
		return nil
	end)
	if r == "turned" then
		self:scare("behind", e)
		e:vanish(true)
	elseif r == "time" then
		if self:attack() then
			self:maul(e, "behind")
		else
			self:scare("behind", e)
			e:vanish(true)
		end
	elseif r ~= "over" then
		e:vanish()
	end
end

-- ---------------------------------------------------------------- chases
local function beamOn(p: Player): boolean
	local t = p.Character and p.Character:FindFirstChild("Flashlight")
	local h = t and t:FindFirstChild("Handle")
	local b = h and h:FindFirstChild("Beam")
	return b ~= nil and b:IsA("SpotLight") and b.Enabled
end

-- ends when it catches them, when they reach the lit store or a hiding place, when they outrun it or it loses them
function Ctx:chase(e: any, sec: number): string
	self.chased = true
	local speed = self.def.run or 10.5
	self:say(C.Text.chase, 4)
	remote:FireClient(self.p, "chase", true)
	self:later(function()
		remote:FireClient(self.p, "chase", false)
	end)
	e:anim("run")
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = false, AgentCanClimb = false })
	local way: { PathWaypoint } = {}
	local idx, running = 2, true
	task.spawn(function()
		while running and not e.gone do
			local ok = self:ok() and pcall(path.ComputeAsync, path, e:pos() + Vector3.new(0, 1, 0), self:at())
			if ok and path.Status == Enum.PathStatus.Success then
				way, idx = path:GetWaypoints(), 2
			else
				way = {}
			end
			task.wait(0.6)
		end
	end)
	local t, blind, stunned, stunLeft, stepT = 0, 0, false, 0, 0
	local result = self:watch(sec, function(dt)
		t += dt
		local me = self:at()
		local d = self:dist(e)
		if t > 1.2 and d < 4.4 + (self.def.size.X - 3) * 0.5 and math.abs(me.Y - 3 - e:pos().Y) < 7 then
			return "caught"
		end
		if K.inStore(me) and not Power.isCut("store") then
			return "safe"
		end
		if self.p:GetAttribute("J_Hidden") then
			return "safe"
		end
		blind = K.clear(me + UP, e:pos() + Vector3.new(0, self.def.eye * 0.7, 0)) and 0 or blind + dt
		if d > 62 or (blind > 4 and d > 22) then
			return "lost"
		end
		-- the flashlight in its eyes stops it for a moment, once
		if not stunned and d < 28 and beamOn(self.p) and self:seesE(e, 13) then
			stunned, stunLeft = true, 1.7
			e:again("notice")
		end
		if stunLeft > 0 then
			stunLeft -= dt
			if stunLeft <= 0 then
				e:anim("run")
			end
			return nil
		end
		local to = me
		while way[idx] and ((way[idx].Position - e:pos()) * FLAT).Magnitude < 2 do
			idx += 1
		end
		if way[idx] and d > 8 then
			to = way[idx].Position
		end
		e:walk(to, speed * math.min(1, 0.55 + t * 0.4), dt)
		stepT -= dt
		if stepT <= 0 then
			stepT = self.kind == "Kapre" and 0.62 or 0.4
			Kit.sound(self.kind == "Kapre" and "ent_step_kapre" or self.kind == "Tikbalang" and "ent_hoof" or "footstep_concrete", e:pos(), { Volume = 0.8, RollOffMaxDistance = 80 })
		end
		return nil
	end)
	running = false
	remote:FireClient(self.p, "chase", false)
	if result == "caught" then
		if self:scare("lunge", e, 1.1) then
			e:again("attack")
			self:wait(0.4)
			if self:ok() then
				self:hurt()
			end
			self:wait(0.5)
		end
		e:vanish()
	else
		e:vanish()
		if self:ok() then
			K.protect(self.p, C.Pace.PROTECT)
			self:say(C.Text.escaped, 4)
		end
	end
	return result
end

-- the end of a real attack: either it runs them down or it grabs them
function Ctx:finish(e: any, style: string)
	if self.canChase and not K.inStore(self:at()) then
		if self:scare("ambush", e) then
			-- it lets go and gives them a start
			local r = self:root()
			local ahead = r.Position + (r.CFrame.LookVector * FLAT).Unit * 13
			local g = K.ground(ahead, r.Position.Y - 3)
			if g and K.clear(r.Position, g + Vector3.new(0, 3, 0)) then
				e:set(CFrame.lookAt(g, Vector3.new(r.Position.X, g.Y, r.Position.Z)))
			end
			e:again("notice")
			self:wait(1.1)
			if self:ok() then
				self:chase(e, 16)
			end
		end
	else
		self:maul(e, style)
	end
end

-- everything it put into the world goes away
function Ctx:clean()
	if not self.live then
		return
	end
	self.live = false
	for _, fn in self.undo do
		task.spawn(fn)
	end
	for _, e in self.list do
		if not e.gone then
			e:vanish(true)
		end
	end
	if self.p.Parent then
		remote:FireClient(self.p, "clear")
	end
end

function K.reset()
	table.clear(safeUntil)
	for _, m in folder:GetChildren() do
		m:Destroy()
	end
end
game:GetService("Players").PlayerRemoving:Connect(function(p)
	safeUntil[p] = nil
end)

return K
