-- JATOT - a customer on a motorcycle (ServerScriptService.ForecourtSystems.RiderCustomer)
-- Builds the bike (ReplicatedStorage.Assets.Vehicles.Motorcycle) and an R15 rider, and drives them along
-- scripted waypoint routes (Catmull-Rom smoothed). Everything is anchored to the bike body and moved by the
-- server, so it replicates the same way to every player. Players and other bikes in front make it brake.
--
--   local c = Rider.new(id, profile, rng)      c.model, c.body, c.cap (tank cap attachment)
--   c:drive({Vector3...}, opts) -> bool         yields; false when the customer was removed
--        opts.speed, opts.endSpeed, opts.hold(pos) -> bool (stop here), opts.others() -> {Vector3 pivots}
--   c:setParked(bool)  c:showRequest(fuel, amount|nil)  c:hideRequest()  c:wave()  c:say(text)
--   c:angry(player?, mild?)   head snaps to the Pumper, fist shakes (not when mild), "!!" over the head
--   c:spill(on, litres)       fuel pours down from the tank cap; a puddle spreads under the bike and stays a while
--   c:serviceEvent(kind, data) -> forwards to c.onService (set by CustomerDirector)
--   c:destroy()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local FuelTypes = require(Modules.FuelTypes)
local Util = require(Modules.Util)
local Run = require(ServerStorage:WaitForChild("J_Lib"):WaitForChild("Run"))

local Rider = {}
Rider.__index = Rider

-- bike-local points (pivot at the ground, the bike faces -Z)
local BIKE = {
	cap = CFrame.new(0, 2.45, -0.35),
	seat = CFrame.new(0, 3.95, 0.35), -- rider HumanoidRootPart while seated
	barL = Vector3.new(-0.78, 3.5, -2.05),
	barR = Vector3.new(0.78, 3.5, -2.05),
	headlight = CFrame.new(0, 2.7, -2.9),
}
local SIT_ANIM = "rbxassetid://2506281703" -- R15 sit
local WAVE_ANIM = "rbxassetid://507770239" -- R15 wave

local folder: Folder? = nil
local function customersFolder(): Folder
	if not folder or not folder.Parent then
		local f = workspace:FindFirstChild("J_Customers") :: Folder?
		if not f then
			f = Instance.new("Folder")
			f.Name = "J_Customers"
			f.Parent = workspace
		end
		folder = f
	end
	return folder :: Folder
end

local function pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function quiet(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
end

-- ---------------------------------------------------------------- rider rig
local function buildRider(profile: any, rng: Random): Model?
	local look = profile.look or {}
	local desc = Instance.new("HumanoidDescription")
	local skin = look.skin and pick(rng, look.skin) or Color3.fromRGB(170, 120, 86)
	local jacket = look.jacket and pick(rng, look.jacket) or Color3.fromRGB(40, 44, 52)
	local pants = look.pants and pick(rng, look.pants) or Color3.fromRGB(40, 52, 80)
	desc.HeadColor = skin
	desc.TorsoColor = jacket
	desc.LeftArmColor = jacket
	desc.RightArmColor = jacket
	desc.LeftLegColor = pants
	desc.RightLegColor = pants
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not rig then
		warn("[J] forecourt: rider rig failed (" .. tostring(rig) .. "), the bike comes alone")
		return nil
	end
	rig.Name = "Rider"
	local hum = rig:FindFirstChildOfClass("Humanoid") :: Humanoid
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.BreakJointsOnDeath = false
	hum.EvaluateStateMachine = false
	hum.RequiresNeck = false
	if not hum:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = hum
	end
	local animate = rig:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	for _, d in rig:GetDescendants() do
		if d:IsA("BasePart") then
			quiet(d)
			d.Anchored = false
		end
	end
	-- helmet + visor
	local head = rig:FindFirstChild("Head") :: BasePart?
	if head then
		local helmet = Instance.new("Part")
		helmet.Name = "Helmet"
		helmet.Shape = Enum.PartType.Ball
		helmet.Size = Vector3.new(1.5, 1.5, 1.5)
		helmet.Color = look.helmet and pick(rng, look.helmet) or Color3.fromRGB(20, 20, 22)
		helmet.Material = Enum.Material.SmoothPlastic
		helmet.CFrame = head.CFrame * CFrame.new(0, 0.18, 0.06)
		quiet(helmet)
		helmet.Parent = rig
		local visor = Instance.new("Part")
		visor.Name = "Visor"
		visor.Size = Vector3.new(1.05, 0.42, 0.12)
		visor.Color = Color3.fromRGB(14, 16, 18)
		visor.Material = Enum.Material.Glass
		visor.Transparency = 0.25
		visor.CFrame = head.CFrame * CFrame.new(0, 0.08, -0.7)
		quiet(visor)
		visor.Parent = rig
		for _, p in { helmet, visor } do
			local w = Instance.new("WeldConstraint")
			w.Part0 = head
			w.Part1 = p
			w.Parent = p
		end
	end
	return rig
end

local function ik(rig: Model, name: string, kind: Enum.IKControlType, root: string, effector: Instance?, target: Instance, weight: number, smooth: number): IKControl?
	local hum = rig:FindFirstChildOfClass("Humanoid")
	local chainRoot = rig:FindFirstChild(root)
	if not hum or not chainRoot or not effector then
		return nil
	end
	local c = Instance.new("IKControl")
	c.Name = name
	c.Type = kind
	c.ChainRoot = chainRoot
	c.EndEffector = effector
	c.Target = target
	c.Weight = weight
	c.SmoothTime = smooth
	c.Parent = hum
	return c
end

-- ---------------------------------------------------------------- construction
function Rider.new(id: number, profile: any, rng: Random)
	local self = setmetatable({}, Rider)
	self.id = id
	self.profile = profile
	self.rng = rng
	self.dead = false
	self.speed = 0
	self.lean = 0

	local container = Instance.new("Model")
	container.Name = "Customer_" .. id
	container.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	container:SetAttribute("J_Customer", profile.id)
	self.model = container

	local src = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Vehicles"):WaitForChild("Motorcycle") :: Model
	local bike = src:Clone()
	bike.Name = "Bike"
	local pivot = CFrame.new(0, -500, 0)
	bike:PivotTo(pivot)
	local body = (bike:FindFirstChild("Motorcycle") or bike:FindFirstChildWhichIsA("BasePart", true)) :: BasePart
	self.body = body
	self.bodyOffset = pivot:ToObjectSpace(body.CFrame)
	body.Anchored = true
	body.CanCollide = false
	body.CanTouch = false
	body.CanQuery = true
	for _, d in bike:GetDescendants() do
		if d:IsA("BasePart") and d ~= body then
			quiet(d)
			d.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = body
			w.Part1 = d
			w.Parent = d
		end
	end
	local function att(name: string, cf: CFrame): Attachment
		local a = Instance.new("Attachment")
		a.Name = name
		a.Parent = body
		a.WorldCFrame = pivot * cf
		return a
	end
	self.cap = att("TankCap", BIKE.cap)
	self.barL = att("BarL", CFrame.new(BIKE.barL))
	self.barR = att("BarR", CFrame.new(BIKE.barR))
	self.lookAt = att("LookTarget", CFrame.new(0, 4.6, -8))
	local hl = att("Headlight", BIKE.headlight)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Angle = 50
	spot.Range = 28
	spot.Brightness = 2.2
	spot.Color = Color3.fromRGB(255, 230, 190)
	spot.Shadows = false
	spot.Parent = hl
	-- a small cap marker so the Pumper can see where the tank is
	local capMark = Instance.new("Part")
	capMark.Name = "TankCapMark"
	capMark.Shape = Enum.PartType.Cylinder
	capMark.Size = Vector3.new(0.08, 0.32, 0.32)
	capMark.Color = Color3.fromRGB(60, 60, 62)
	capMark.Material = Enum.Material.Metal
	capMark.CFrame = pivot * BIKE.cap * CFrame.Angles(0, 0, math.rad(90))
	quiet(capMark)
	capMark.Anchored = false
	local cw = Instance.new("WeldConstraint")
	cw.Part0 = body
	cw.Part1 = capMark
	cw.Parent = capMark
	capMark.Parent = bike
	bike.Parent = container

	if profile.rider ~= false then
		local rig = buildRider(profile, rng)
		if rig then
			rig:PivotTo(pivot * BIKE.seat)
			local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local w = Instance.new("Weld")
				w.Name = "SeatWeld"
				w.Part0 = body
				w.Part1 = root
				w.C0 = body.CFrame:ToObjectSpace(root.CFrame)
				w.Parent = root
			end
			rig.Parent = container
			self.rig = rig
			local lh = rig:FindFirstChild("LeftHand")
			local rh = rig:FindFirstChild("RightHand")
			self.ikL = ik(rig, "J_BarL", Enum.IKControlType.Position, "LeftUpperArm", lh and lh:FindFirstChild("LeftGripAttachment") or lh, self.barL, 1, 0.1)
			self.ikR = ik(rig, "J_BarR", Enum.IKControlType.Position, "RightUpperArm", rh and rh:FindFirstChild("RightGripAttachment") or rh, self.barR, 1, 0.1)
			self.ikLook = ik(rig, "J_Look", Enum.IKControlType.LookAt, "UpperTorso", rig:FindFirstChild("Head"), self.lookAt, 0, 0.35)
		end
	end

	self:place(CFrame.new(0, -500, 0))
	container.WorldPivot = bike:GetPivot()
	container.Parent = customersFolder()

	-- poses need the rig in the DataModel
	if self.rig then
		local animator = self.rig:FindFirstChildOfClass("Humanoid"):FindFirstChildOfClass("Animator") :: Animator
		local function load(idStr: string): AnimationTrack?
			local a = Instance.new("Animation")
			a.AnimationId = idStr
			local ok, tr = pcall(animator.LoadAnimation, animator, a)
			return ok and tr or nil
		end
		self.sitTrack = load(SIT_ANIM)
		self.waveTrack = load(WAVE_ANIM)
		if self.sitTrack then
			self.sitTrack.Looped = true
			self.sitTrack.Priority = Enum.AnimationPriority.Core
			self.sitTrack:Play(0)
		end
		if self.waveTrack then
			self.waveTrack.Priority = Enum.AnimationPriority.Action
		end
		task.spawn(self.watch, self)
	end
	return self
end

-- ---------------------------------------------------------------- placement + driving
function Rider:place(cf: CFrame)
	self.cf = cf
	self.body.CFrame = cf * self.bodyOffset
end

function Rider:position(): Vector3
	return (self.cf :: CFrame).Position
end

function Rider:setParked(on: boolean)
	self.body.CanCollide = on -- players can't walk through a parked bike; a moving one never shoves them
	self.parked = on
end

local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
end

local function buildPath(raw: { Vector3 })
	-- flatten and drop points that are too close together
	local pts: { Vector3 } = {}
	for _, p in raw do
		local q = Vector3.new(p.X, 0, p.Z)
		if #pts == 0 or (q - pts[#pts]).Magnitude > 1.2 then
			table.insert(pts, q)
		end
	end
	if #pts < 2 then
		table.insert(pts, pts[1] + Vector3.new(0, 0, 0.5))
	end
	local samples: { Vector3 } = {}
	local n = #pts
	for i = 1, n - 1 do
		local p0, p1, p2, p3 = pts[math.max(1, i - 1)], pts[i], pts[i + 1], pts[math.min(n, i + 2)]
		local steps = math.max(2, math.ceil((p2 - p1).Magnitude / 0.6))
		for k = 0, steps - 1 do
			table.insert(samples, catmull(p0, p1, p2, p3, k / steps))
		end
	end
	table.insert(samples, pts[n])
	local cum = { 0 }
	for i = 2, #samples do
		cum[i] = cum[i - 1] + (samples[i] - samples[i - 1]).Magnitude
	end
	return { pts = samples, cum = cum, total = cum[#cum], cursor = 1 }
end

local function sample(path: any, s: number): (Vector3, Vector3)
	local pts, cum = path.pts, path.cum
	local n = #pts
	s = math.clamp(s, 0, path.total)
	local i = path.cursor
	if cum[i] > s then
		i = 1
	end
	while i < n - 1 and cum[i + 1] < s do
		i += 1
	end
	path.cursor = i
	local a, b = pts[i], pts[math.min(n, i + 1)]
	local seg = cum[math.min(n, i + 1)] - cum[i]
	local k = seg > 0 and (s - cum[i]) / seg or 0
	local dir = b - a
	if dir.Magnitude < 1e-4 then
		dir = n > 1 and (pts[n] - pts[n - 1]) or Vector3.new(0, 0, 1)
	end
	return a:Lerp(b, k), dir.Unit
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true

local function groundY(pos: Vector3, exclude: { Instance }): number
	groundParams.FilterDescendantsInstances = exclude
	local r = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), groundParams)
	return r and r.Position.Y or 0.2
end

-- is something in the way within the next few studs?
function Rider:blocked(pos: Vector3, fwd: Vector3, v: number, others: { Vector3 }?): string?
	local look = 3.4 + v * 0.38
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			local rel = Vector3.new(r.Position.X - pos.X, 0, r.Position.Z - pos.Z)
			local along = rel:Dot(fwd)
			if along > 0.6 and along < look and (rel - fwd * along).Magnitude < 2.1 then
				return "player"
			end
		end
	end
	if others then
		for _, o in others do
			local rel = Vector3.new(o.X - pos.X, 0, o.Z - pos.Z)
			local along = rel:Dot(fwd)
			if along > 0.6 and along < look + 3.2 and (rel - fwd * along).Magnitude < 1.9 then
				return "bike"
			end
		end
	end
	return nil
end

-- Drives along the points. Yields. Returns false if the customer was removed on the way.
function Rider:drive(points: { Vector3 }, opts: any?): boolean
	local o = opts or {}
	local path = buildPath(points)
	local total = path.total
	local maxV = o.speed or 16
	local endV = o.endSpeed or 0
	local accel, decel = 7, 11
	local v = self.speed or 0
	local s = 0
	local _, lastDir = sample(path, 0)
	local bikeBlockedFor = 0
	local exclude: { Instance } = { customersFolder() }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	local npcs = workspace:FindFirstChild("J_NPCs")
	if npcs then
		table.insert(exclude, npcs)
	end
	local y = self.cf.Position.Y
	local startGround = groundY(path.pts[1], exclude)
	if math.abs(y - startGround) > 5 then
		y = startGround -- first drive after spawning
	end
	while s < total - 0.05 do
		if self.dead then
			return false
		end
		local dt = RunService.Heartbeat:Wait()
		local pos, dir = sample(path, s)
		-- slow down for bends and for the end of the route
		local _, ahead = sample(path, math.min(total, s + 5))
		local turn = math.acos(math.clamp(dir:Dot(ahead), -1, 1))
		local target = math.min(maxV, turn > 0.12 and math.max(5, maxV * (1 - turn / 1.3)) or maxV, math.sqrt(endV * endV + 2 * decel * (total - s)))
		local why = self:blocked(pos, dir, v, o.others and o.others(self) or nil)
		if why == "bike" then
			bikeBlockedFor += dt
			if bikeBlockedFor > 8 then
				why = nil -- never deadlock: after 8 s a waiting bike squeezes past
			end
		else
			bikeBlockedFor = 0
		end
		if why or (o.hold and o.hold(self, pos)) then
			target = 0
		end
		if v < target then
			v = math.min(target, v + accel * dt)
		else
			v = math.max(target, v - decel * dt)
		end
		s += v * dt
		local p2, d2 = sample(path, s)
		-- lean into bends
		local yawRate = 0
		if dt > 0 then
			local cross = lastDir:Cross(d2).Y
			yawRate = math.asin(math.clamp(cross, -1, 1)) / dt
		end
		lastDir = d2
		local leanTarget = math.clamp(yawRate * v * 0.035, -0.38, 0.38) -- lean into the bend
		self.lean += (leanTarget - self.lean) * math.min(1, dt * 6)
		y += (groundY(p2, exclude) - y) * math.min(1, dt * 12)
		local at = Vector3.new(p2.X, y, p2.Z)
		self:place(CFrame.lookAt(at, at + d2) * CFrame.Angles(0, 0, self.lean))
		self.speed = v
	end
	local endPos, endDir = sample(path, total)
	local at = Vector3.new(endPos.X, y, endPos.Z)
	self.lean = 0
	self:place(CFrame.lookAt(at, at + endDir))
	self.speed = endV > 0 and v or 0
	return not self.dead
end

-- ---------------------------------------------------------------- behaviour
function Rider:serviceEvent(kind: string, data: any)
	if self.onService then
		self.onService(kind, data)
	end
end

-- the rider glances at the nearest player standing close by
function Rider:watch()
	while not self.dead and self.rig and self.rig.Parent do
		task.wait(0.25)
		local best, bestD = nil, 11
		for _, p in Players:GetPlayers() do
			local c = p.Character
			local h = c and c:FindFirstChild("Head") :: BasePart?
			if h then
				local d = (h.Position - self:position()).Magnitude
				if d < bestD then
					best, bestD = h, d
				end
			end
		end
		if self.ikLook then
			if best and self.parked then
				self.lookAt.WorldPosition = best.Position
				self.ikLook.Weight = 0.8
			else
				self.ikLook.Weight = 0
			end
		end
	end
end

function Rider:wave()
	if not self.waveTrack then
		return
	end
	if self.ikR then
		self.ikR.Weight = 0
	end
	self.waveTrack:Play(0.15)
	task.delay(1.8, function()
		if self.ikR and not self.dead then
			self.ikR.Weight = 1
		end
	end)
end

local function audience(near: Vector3, radius: number): { Player }
	local pool = Run.active and Run.players or Players:GetPlayers()
	local out = {}
	for _, p in pool do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and (r.Position - near).Magnitude <= radius then
			table.insert(out, p)
		end
	end
	return out
end

function Rider:say(text: string, dur: number?)
	local pos = self:position()
	local line = '<font color="#d8c9a8"><b>Customer:</b></font> ' .. text
	for _, p in audience(pos, 38) do
		Run.say(line, dur or 4, p)
	end
	local head = self.rig and self.rig:FindFirstChild("Head") :: BasePart?
	local id = Config.sound("radio_voice")
	if head and id ~= "" then
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = 0.2
		s.PlaybackSpeed = 0.8 + self.rng:NextNumber(0, 0.12)
		s.RollOffMaxDistance = 40
		s.Parent = head
		s:Play()
		task.delay(2.5, function()
			s:Destroy()
		end)
	end
end

function Rider:engine(volume: number?)
	local s = Util.makeSound("motorcycle_passby", self.body, { Volume = volume or 0.6, PlaybackSpeed = 0.85, RollOffMaxDistance = 160 })
	if s then
		s:Play()
		task.delay(8, function()
			s:Destroy()
		end)
	end
end

local function requestLine(fuel: string, amount: number?, note: string?): string
	local def = FuelTypes.get(fuel)
	local what = amount and string.format("₱%d", amount) or "FULL TANK"
	return string.format('⛽ <font color="#%s">%s</font>  %s%s', (def and def.color or Color3.new(1, 1, 1)):ToHex(), FuelTypes.label(fuel), what, note and ("\n" .. note) or "")
end

function Rider:showRequest(fuel: string, amount: number?, note: string?)
	self:hideRequest()
	local adornee = (self.rig and self.rig:FindFirstChild("Head")) or self.body
	local def = FuelTypes.get(fuel)
	local bb = Instance.new("BillboardGui")
	bb.Name = "J_Request"
	bb.Adornee = adornee
	bb.Size = UDim2.fromOffset(190, 50)
	bb.StudsOffset = Vector3.new(0, self.rig and 2.6 or 4.5, 0)
	bb.MaxDistance = 40
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromRGB(14, 14, 16)
	f.BackgroundTransparency = 0.2
	f.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = def and def.color or Color3.fromRGB(200, 200, 200)
	stroke.Thickness = 2
	stroke.Parent = f
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, -12, 1, -6)
	t.Position = UDim2.fromOffset(6, 3)
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.RichText = true
	t.TextColor3 = Color3.fromRGB(240, 240, 230)
	t.Text = requestLine(fuel, amount, note)
	t.Parent = f
	bb.Parent = self.model
	self.request_bb = bb
end

function Rider:setRequestNote(note: string?)
	local bb = self.request_bb
	local t = bb and bb:FindFirstChild("Text", true) :: TextLabel?
	if t and self.request then
		t.Text = requestLine(self.request.fuel, self.request.amount, note)
	end
end

function Rider:hideRequest()
	if self.request_bb then
		self.request_bb:Destroy()
		self.request_bb = nil
	end
end

-- ---------------------------------------------------------------- anger
local ANGER = Color3.fromRGB(200, 64, 48)

function Rider:angry(target: Player?, mild: boolean?)
	self.mood = mild and (self.mood or "annoyed") or "angry"
	-- the request card goes red
	local bb = self.request_bb
	local stroke = bb and bb:FindFirstChildWhichIsA("UIStroke", true)
	if stroke then
		stroke.Color = ANGER
	end
	local head = self.rig and self.rig:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	-- "!!" over the head for a moment
	local old = self.model:FindFirstChild("J_Anger")
	if old then
		old:Destroy()
	end
	local mark = Instance.new("BillboardGui")
	mark.Name = "J_Anger"
	mark.Adornee = head
	mark.Size = UDim2.fromOffset(60, 44)
	mark.StudsOffset = Vector3.new(0.9, 4.1, 0)
	mark.MaxDistance = 45
	mark.AlwaysOnTop = true
	mark.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.TextScaled = true
	t.TextColor3 = ANGER
	t.TextStrokeTransparency = 0.3
	t.Text = mild and "!" or "!!"
	t.Parent = mark
	mark.Parent = self.model
	task.delay(mild and 2 or 3.5, function()
		mark:Destroy()
	end)
	-- look straight at whoever did it
	local tc = target and target.Character
	local th = tc and tc:FindFirstChild("Head") :: BasePart?
	if self.ikLook and th then
		self.lookAt.WorldPosition = th.Position
		self.ikLook.Weight = 1
	end
	if mild or not self.ikR or not self.body then
		return
	end
	-- right fist up and shaking (IK, no animation asset needed)
	local fist = self.body:FindFirstChild("J_Fist") :: Attachment?
	if not fist then
		local a = Instance.new("Attachment")
		a.Name = "J_Fist"
		a.Parent = self.body
		fist = a
	end
	local f = fist :: Attachment
	local base = (self.cf :: CFrame) * CFrame.new(0.95, 6.1, -0.2)
	self.ikR.Target = f
	self.ikR.SmoothTime = 0.05
	task.spawn(function()
		for i = 1, 6 do
			if self.dead then
				return
			end
			f.WorldPosition = (base * CFrame.new(0, i % 2 == 0 and 0.35 or -0.1, 0)).Position
			task.wait(0.16)
		end
		if self.ikR and not self.dead then
			self.ikR.Target = self.barR
			self.ikR.SmoothTime = 0.1
		end
	end)
end

-- ---------------------------------------------------------------- spilled fuel
local function spillFolder(): Folder
	local f = workspace:FindFirstChild("J_Spills") :: Folder?
	if not f then
		f = Instance.new("Folder")
		f.Name = "J_Spills"
		f.Parent = workspace
	end
	return f :: Folder
end

function Rider:spill(on: boolean, litres: number?)
	if self.dead then
		return
	end
	-- the stream from the cap
	if not self.spillFx then
		local e = Instance.new("ParticleEmitter")
		e.Name = "J_FuelSpill"
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(214, 186, 112), Color3.fromRGB(150, 128, 70))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.85) })
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.09), NumberSequenceKeypoint.new(1, 0.22) })
		e.Lifetime = NumberRange.new(0.35, 0.55)
		e.Speed = NumberRange.new(1.5, 3)
		e.SpreadAngle = Vector2.new(30, 30)
		e.Acceleration = Vector3.new(0, -38, 0)
		e.EmissionDirection = Enum.NormalId.Top
		e.LightEmission = 0.15
		e.LightInfluence = 1
		e.Rate = 70
		e.Enabled = false
		e.Parent = self.cap
		self.spillFx = e
		local snd = Util.makeSound("fuel_pour_loop", self.body, {
			-- petrol glugging over the tank and splashing on the ground (R7, gen_audio_r7.py)
			Looped = true,
			Volume = 0.45,
			RollOffMinDistance = 4,
			RollOffMaxDistance = 30,
		})
		self.spillSound = snd
	end
	self.spillFx.Enabled = on
	if self.spillSound then
		if on and not self.spillSound.Playing then
			self.spillSound:Play()
		elseif not on then
			self.spillSound:Stop()
		end
	end
	-- the puddle spreads with the spilled litres and stays after the bike leaves
	local l = litres or 0
	if l <= 0 then
		return
	end
	if not self.puddle or not self.puddle.Parent then
		local p = Instance.new("Part")
		p.Name = "FuelPuddle"
		p.Shape = Enum.PartType.Cylinder
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Glass
		p.Color = Color3.fromRGB(58, 50, 34)
		p.Transparency = 0.3
		p.Reflectance = 0.25
		p.Size = Vector3.new(0.04, 0.4, 0.4)
		local capPos = (self.cap :: Attachment).WorldPosition
		local ground = (self.cf :: CFrame).Position.Y
		p.CFrame = CFrame.new(capPos.X, ground + 0.03, capPos.Z) * CFrame.Angles(0, 0, math.rad(90))
		p.Parent = spillFolder()
		self.puddle = p
		local puddle = p
		task.delay(120, function()
			for i = 1, 20 do
				if not puddle.Parent then
					return
				end
				puddle.Transparency = 0.3 + 0.7 * i / 20
				task.wait(0.5)
			end
			puddle:Destroy()
		end)
	end
	local d = math.clamp(0.6 + math.sqrt(l) * 4.2, 0.6, 7)
	local p = self.puddle :: Part
	if p.Size.Z < d then
		p.Size = Vector3.new(0.04, d, d)
	end
end

function Rider:destroy()
	self.dead = true
	if self.spillFx then
		self.spillFx.Enabled = false
	end
	self:hideRequest()
	if self.model then
		self.model:Destroy()
	end
end

return Rider
