-- HATINGGABI - edit-time world builder (ServerStorage.HG_Tools.WorldBuilder)
-- Run from Studio (command bar / MCP):  require(game.ServerStorage.HG_Tools.WorldBuilder:Clone()).run("all")
-- Steps: "structure", "lighting", "terrain", "ground", "populate", "sounds", or "all".
-- Uses ReplicatedStorage.Assets.<Category>.<Asset> templates (imported Blender meshes). If a template is
-- missing it drops a grey placeholder block sized from the Blender manifest so the layout can be tested.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local ServerScriptService = game:GetService("ServerScriptService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Modules.Config)
local S = Config.STUDS_PER_M
local MANIFEST_URL = "http://127.0.0.1:8765/Blender/Exports/manifest.json"

local WB = {}
local manifest: any = nil
local rng = Random.new(47)

-- ======================================================================================
-- helpers
-- ======================================================================================

local function folder(parent: Instance, name: string): Folder
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Folder
end

local function clear(f: Instance)
	for _, c in f:GetChildren() do
		c:Destroy()
	end
end

local function L(bx: number, by: number, bz: number, yaw: number?): CFrame
	return CFrame.new(-bx * S, bz * S, by * S) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

local function at(x: number, y: number, z: number, yaw: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
end

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = true
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function collider(parent: Instance, cf: CFrame, size: Vector3, name: string?)
	local p = part({
		Name = name or "Collider",
		CFrame = cf,
		Size = size,
		Transparency = 1,
		CanCollide = true,
		CanTouch = false,
		CastShadow = false,
		Parent = parent,
	})
	return p
end

local function anchorPart(parent: Instance, name: string, cf: CFrame): Part
	return part({
		Name = name,
		CFrame = cf,
		Size = Vector3.new(0.4, 0.4, 0.4),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = parent,
	})
end

local function getManifest()
	if not manifest then
		manifest = HttpService:JSONDecode(HttpService:GetAsync(MANIFEST_URL))
	end
	return manifest
end

local function manifestEntry(name: string)
	for cat, assets in getManifest().categories do
		if assets[name] then
			return cat, assets[name]
		end
	end
	return nil, nil
end

local GLOW_COLORS = {
	GlowWhite = Color3.fromRGB(210, 225, 235),
	GlowWarm = Color3.fromRGB(255, 170, 95),
	GlowOrange = Color3.fromRGB(255, 110, 30),
	GlowRed = Color3.fromRGB(200, 30, 25),
	GlowYellow = Color3.fromRGB(255, 210, 120),
	GlowGreen = Color3.fromRGB(80, 220, 120),
	GlowCyan = Color3.fromRGB(120, 220, 255),
}
WB.GLOW_COLORS = GLOW_COLORS

-- assets whose render mesh never collides (we add simple colliders instead, or none at all)
local NO_COLLIDE = {
	CoconutTreeA = true, CoconutTreeB = true, CoconutTreeC = true, BananaTree = true, Bush = true,
	TallGrass = true, Canopy = true, Store = true, Restroom = true, WaitingShed = true, FluorescentLight = true,
	CeilingFan = true, WallClock = true, PaperSign = true, Poster = true, Candle = true, LightSwitch = true,
	CCTVCamera = true, Newspapers = true, Streetlight = true, ElectricPole = true, ElectricPoleTransformer = true,
	DrainageCanal = true, RoadSign = true, RoadSignDiamond = true, PhotoFrame = true, BrokenMirror = true,
	WallAltar = true, CashierBell = true, Silhouette = true, WhiteLady = true, Customer = true, Rock = true,
	ForestTree = false,
}

local function templateFor(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if assets then
		for _, d in assets:GetDescendants() do
			if d:IsA("Model") and d.Name == name then
				return d
			end
		end
	end
	return nil
end

local function placeholder(name: string): Model
	local _, e = manifestEntry(name)
	local size = Vector3.new(2, 2, 2)
	if e then
		size = Vector3.new(e.size[1] * S, e.size[3] * S, e.size[2] * S)
	end
	local m = Instance.new("Model")
	m.Name = name
	local p = part({
		Name = name .. "_Placeholder",
		Size = Vector3.new(math.max(size.X, 0.2), math.max(size.Y, 0.2), math.max(size.Z, 0.2)),
		CFrame = CFrame.new(0, size.Y / 2, 0),
		Color = Color3.fromRGB(120, 120, 120),
		Material = Enum.Material.Concrete,
		Parent = m,
	})
	m.PrimaryPart = p
	m.WorldPivot = CFrame.new()
	m:SetAttribute("Placeholder", true)
	return m
end

local function finishParts(m: Model, name: string)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			local suffix = d.Name:match("_(Glow%a+)$") or d.Name:match("_(Glass)$")
			if suffix and GLOW_COLORS[suffix] then
				d.Material = Enum.Material.Neon
				d.Color = GLOW_COLORS[suffix]
				d.CastShadow = false
				d.CanCollide = false
				CollectionService:AddTag(d, "HG_Glow")
			elseif suffix == "Glass" then
				d.Material = Enum.Material.Glass
				d.Transparency = 0.55
				d.Color = Color3.fromRGB(70, 92, 88)
				d.Reflectance = 0.08
				d.CastShadow = false
				d.CanCollide = name == "StoreDoor" or name == "Store"
			elseif NO_COLLIDE[name] then
				d.CanCollide = false
			else
				d.CanCollide = true
				if d:IsA("MeshPart") then
					pcall(function()
						(d :: any).CollisionFidelity = Enum.CollisionFidelity.Box
					end)
				end
			end
		end
	end
end

-- Clone an asset and put its pivot (Blender origin = ground centre) at cf.
local function place(name: string, cf: CFrame, parent: Instance, attrs: { [string]: any }?): Model
	local t = templateFor(name)
	local m = if t then t:Clone() else placeholder(name)
	m:PivotTo(cf)
	finishParts(m, name)
	if attrs then
		for k, v in attrs do
			m:SetAttribute(k, v)
		end
	end
	m.Parent = parent
	return m
end
WB.place = place

local function partNamed(m: Model, suffix: string): BasePart?
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == m.Name .. "_" .. suffix or d.Name == suffix) then
			return d
		end
	end
	return nil
end

local function mainPart(m: Model): BasePart?
	return (m:FindFirstChild(m.Name) :: BasePart?) or m:FindFirstChildWhichIsA("BasePart", true)
end

local function frontFace(p: BasePart, front: Vector3): Enum.NormalId
	local best, bestDot = Enum.NormalId.Front, -2
	for _, n in Enum.NormalId:GetEnumItems() do
		local d = p.CFrame:VectorToWorldSpace(Vector3.FromNormalId(n)):Dot(front)
		if d > bestDot then
			best, bestDot = n, d
		end
	end
	return best
end

-- Text on a sign face. opts: font, color, bg, bgT, bright, light, ppu, stroke
local function signText(p: BasePart?, front: Vector3, text: string, opts: { [string]: any }?)
	if not p then
		return
	end
	local o = opts or {}
	local old = p:FindFirstChild("SignGui")
	if old then
		old:Destroy()
	end
	local g = Instance.new("SurfaceGui")
	g.Name = "SignGui"
	g.Face = frontFace(p, front)
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = o.ppu or 40
	g.LightInfluence = o.light or 1
	g.Brightness = o.bright or 1
	g.ClipsDescendants = true
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundColor3 = o.bg or Color3.new(1, 1, 1)
	t.BackgroundTransparency = o.bgT or 1
	t.TextScaled = true
	t.RichText = true
	t.Font = o.font or Enum.Font.Arimo
	t.TextColor3 = o.color or Color3.fromRGB(30, 30, 30)
	t.Text = text
	t.TextStrokeTransparency = o.stroke or 1
	t.Parent = g
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.06, 0)
	pad.PaddingBottom = UDim.new(0.06, 0)
	pad.Parent = t
	return g
end
WB.signText = signText

local function light(className: string, parentPart: BasePart, props: { [string]: any }, tags: { string }?)
	local l = Instance.new(className)
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parentPart
	for _, tg in tags or {} do
		CollectionService:AddTag(l, tg)
	end
	return l
end

local function lightAt(parent: Instance, name: string, cf: CFrame, className: string, props: { [string]: any }, tags: { string }?)
	local a = anchorPart(parent, name, cf)
	return light(className, a, props, tags), a
end

local function soundAt(parent: Instance, name: string, soundName: string, pos: Vector3, props: { [string]: any })
	local a = anchorPart(parent, name, CFrame.new(pos))
	local s = Instance.new("Sound")
	s.Name = soundName
	s:SetAttribute("HG_Sound", soundName)
	s.SoundId = Config.sound(soundName)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	for k, v in props do
		(s :: any)[k] = v
	end
	s.Parent = a
	return s
end

-- ======================================================================================
-- STRUCTURE
-- ======================================================================================

function WB.structure()
	for _, n in { "Map", "GasStation", "ConvenienceStore", "FuelPumps", "Road", "Environment", "Decorations", "Vehicles", "HorrorObjects" } do
		folder(workspace, n)
	end
	local assets = folder(ReplicatedStorage, "Assets")
	for _, c in { "Buildings", "FuelPumps", "Furniture", "Vehicles", "Environment", "HorrorProps" } do
		folder(assets, c)
	end
	folder(ReplicatedStorage, "Modules")
	local re = folder(ReplicatedStorage, "RemoteEvents")
	for _, n in { "Subtitle", "Horror", "Dialogue", "TaskUpdate", "ScreenFX", "CCTVState" } do
		if not re:FindFirstChild(n) then
			local r = Instance.new("RemoteEvent")
			r.Name = n
			r.Parent = re
		end
	end
	for _, n in { "GameSystems", "HorrorEvents", "InteractionSystems" } do
		folder(ServerScriptService, n)
	end
	for _, n in { "AmbientSounds", "EnvironmentalAudio", "HorrorAudio" } do
		folder(SoundService, n)
	end
	for _, n in { "GameUI", "InteractionUI" } do
		local g = StarterGui:FindFirstChild(n)
		if not g then
			g = Instance.new("ScreenGui")
			g.Name = n
			g.Parent = StarterGui
		end
		g.ResetOnSpawn = false
		g.IgnoreGuiInset = true
		g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		g.DisplayOrder = n == "GameUI" and 5 or 10
	end

	-- player setup: first person, slow walk
	StarterPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
	StarterPlayer.CameraMaxZoomDistance = 0.5
	StarterPlayer.CharacterWalkSpeed = Config.WALK_SPEED
	StarterPlayer.CharacterUseJumpPower = true
	StarterPlayer.CharacterJumpPower = 28
	StarterPlayer.HealthDisplayDistance = 0
	StarterPlayer.NameDisplayDistance = 0
	pcall(function()
		StarterPlayer.EnableMouseLockOption = false
	end)

	-- streaming for mobile; interactive/horror models are made Persistent in populate()
	pcall(function()
		workspace.StreamingEnabled = true
		workspace.StreamingMinRadius = 128
		workspace.StreamingTargetRadius = 640
	end)
	print("[WB] structure ok")
end

-- ======================================================================================
-- LIGHTING  (02:30 AM, fog, analog grade)
-- ======================================================================================

function WB.lighting()
	pcall(function()
		Lighting.Technology = Enum.Technology.Future
	end)
	Lighting.ClockTime = 2.5
	Lighting.GeographicLatitude = 14 -- Philippines
	Lighting.Brightness = 0.4
	Lighting.Ambient = Color3.fromRGB(14, 16, 14)
	Lighting.OutdoorAmbient = Color3.fromRGB(26, 32, 28)
	Lighting.EnvironmentDiffuseScale = 0.15
	Lighting.EnvironmentSpecularScale = 0.1
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.3
	Lighting.ExposureCompensation = 0.1
	for _, c in Lighting:GetChildren() do
		c:Destroy()
	end
	local sky = Instance.new("Sky")
	sky.StarCount = 400
	sky.MoonAngularSize = 6
	sky.CelestialBodiesShown = true
	sky.Parent = Lighting

	local atm = Instance.new("Atmosphere")
	atm.Density = 0.43
	atm.Offset = 0.12
	atm.Color = Color3.fromRGB(46, 54, 48)
	atm.Decay = Color3.fromRGB(20, 26, 22)
	atm.Glare = 0
	atm.Haze = 2.2
	atm.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "AnalogGrade"
	cc.Brightness = -0.01
	cc.Contrast = 0.14
	cc.Saturation = -0.32
	cc.TintColor = Color3.fromRGB(228, 238, 205)
	cc.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.55
	bloom.Size = 26
	bloom.Threshold = 1.5
	bloom.Parent = Lighting

	local dof = Instance.new("DepthOfFieldEffect")
	dof.FarIntensity = 0.18
	dof.FocusDistance = 30
	dof.InFocusRadius = 70
	dof.NearIntensity = 0
	dof.Parent = Lighting
	print("[WB] lighting ok")
end

-- ======================================================================================
-- TERRAIN
-- ======================================================================================

local function dirtRoadX(z: number): number
	-- the little dirt road behind the station that wanders into the forest
	return math.sin((z - 72) / 70) * 22 + (z - 72) * 0.12
end
WB.dirtRoadX = dirtRoadX

function WB.terrain()
	local T = workspace.Terrain
	T:Clear()
	T:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(40, 50, 30))
	T:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(58, 48, 36))
	T:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(46, 38, 30))
	T:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(36, 46, 28))
	pcall(function()
		T.Decoration = true
	end)
	-- base ground in strips (keeps each call small)
	-- voxel grid is 4 studs centred on multiples of 4, so a block topping out at -2 gives a surface at ~0
	for x = -880, 880, 160 do
		T:FillBlock(CFrame.new(x, -8, 0), Vector3.new(160, 12, 1760), Enum.Material.Grass)
		task.wait()
	end
	-- leafy patches for variety
	for _ = 1, 40 do
		local x, z = rng:NextNumber(-700, 700), rng:NextNumber(-700, 700)
		if not (math.abs(x) < 130 and z > -110 and z < 90) and math.abs(z + 120) > 20 then
			T:FillBlock(CFrame.new(x, -3, z), Vector3.new(rng:NextNumber(20, 60), 2, rng:NextNumber(20, 60)), Enum.Material.LeafyGrass)
		end
	end
	task.wait()
	-- distant hills (ring) - silhouettes in the fog
	for i = 1, 34 do
		local a = (i / 34) * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local r = rng:NextNumber(560, 760)
		local x, z = math.cos(a) * r, math.sin(a) * r
		if math.abs(z + 120) > 60 or math.abs(x) < 400 then
			T:FillBall(Vector3.new(x, -rng:NextNumber(30, 70), z), rng:NextNumber(90, 170), Enum.Material.Grass)
		end
		task.wait()
	end
	-- dirt road behind the station into the forest
	for z = 72, 470, 6 do
		local x = dirtRoadX(z)
		T:FillBlock(CFrame.new(x, -3, z) * CFrame.Angles(0, math.atan((dirtRoadX(z + 6) - x) / 6), 0),
			Vector3.new(14, 2, 8), z % 24 == 0 and Enum.Material.Mud or Enum.Material.Ground)
	end
	task.wait()
	-- roadside drainage canal trench (near side) + muddy shoulders
	-- no grass decoration under the lot, buildings or road (decoration renders through parts)
	T:FillBlock(CFrame.new(0, -3, -12), Vector3.new(236, 2, 188), Enum.Material.Ground)
	T:FillBlock(CFrame.new(0, -3, -120), Vector3.new(1760, 2, 44), Enum.Material.Ground)
	T:FillBlock(CFrame.new(-150, -3, -80), Vector3.new(16, 2, 16), Enum.Material.Ground)
	T:FillBlock(CFrame.new(60, -3, -152), Vector3.new(20, 2, 12), Enum.Material.Ground)
	T:FillBlock(CFrame.new(0, -2, -101), Vector3.new(560, 6, 4.4), Enum.Material.Air)
	T:FillBlock(CFrame.new(0, -3, -137), Vector3.new(1760, 2, 8), Enum.Material.Mud)
	print("[WB] terrain ok")
end

-- ======================================================================================
-- GROUND: highway, lot, driveways, markings, puddles
-- ======================================================================================

function WB.ground()
	local road = folder(workspace, "Road")
	clear(road)
	local asphalt = Color3.fromRGB(36, 36, 38)
	part({ Name = "Highway", Size = Vector3.new(1800, 1, 24), CFrame = CFrame.new(0, -0.35, -120),
		Material = Enum.Material.Asphalt, Color = asphalt, Parent = road })
	for _, z in { -106, -134 } do
		part({ Name = "Shoulder", Size = Vector3.new(1800, 1, 4), CFrame = CFrame.new(0, -0.42, z),
			Material = Enum.Material.Ground, Color = Color3.fromRGB(64, 58, 48), Parent = road })
	end
	for _, z in { -108.6, -131.4 } do
		part({ Name = "EdgeLine", Size = Vector3.new(1800, 0.05, 0.35), CFrame = CFrame.new(0, 0.16, z),
			Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(170, 168, 150), Transparency = 0.35,
			CanCollide = false, CastShadow = false, Parent = road })
	end
	local dashes = folder(road, "CenterLine")
	for x = -890, 890, 22 do
		if rng:NextNumber() > 0.12 then -- some dashes worn away
			part({ Name = "Dash", Size = Vector3.new(10, 0.05, 0.35), CFrame = CFrame.new(x, 0.16, -120),
				Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(180, 150, 60), Transparency = 0.3,
				CanCollide = false, CastShadow = false, Parent = dashes })
		end
	end

	local gs = folder(workspace, "GasStation")
	local lot = gs:FindFirstChild("Lot")
	if lot then
		lot:Destroy()
	end
	lot = folder(gs, "Lot")
	part({ Name = "LotSlab", Size = Vector3.new(220, 1, 172), CFrame = CFrame.new(0, -0.3, -11),
		Material = Enum.Material.Concrete, Color = Color3.fromRGB(86, 86, 82), Parent = lot })
	for _, x in { -45, 45 } do
		part({ Name = "Driveway", Size = Vector3.new(32, 1, 12), CFrame = CFrame.new(x, -0.32, -102.5),
			Material = Enum.Material.Asphalt, Color = Color3.fromRGB(44, 44, 46), Parent = lot })
	end
	-- concrete slab joints (dark lines) give the PS1 "tile" read
	for x = -100, 100, 20 do
		part({ Name = "Joint", Size = Vector3.new(0.15, 0.04, 172), CFrame = CFrame.new(x, 0.21, -11),
			Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(55, 55, 52), CanCollide = false,
			CastShadow = false, Parent = lot })
	end
	for z = -90, 70, 20 do
		part({ Name = "Joint", Size = Vector3.new(220, 0.04, 0.15), CFrame = CFrame.new(0, 0.21, z),
			Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(55, 55, 52), CanCollide = false,
			CastShadow = false, Parent = lot })
	end
	-- lane arrows + stop lines under the canopy
	for _, x in { -9, 9 } do
		for i = 0, 1 do
			part({ Name = "Arrow", Size = Vector3.new(0.4, 0.04, 4), CFrame = CFrame.new(x, 0.215, -66 - i * 3) * CFrame.Angles(0, math.rad(i == 0 and 35 or -35), 0),
				Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(190, 160, 60), Transparency = 0.3,
				CanCollide = false, CastShadow = false, Parent = lot })
		end
	end
	-- parking stalls in front of the store
	for i = 0, 4 do
		part({ Name = "Stall", Size = Vector3.new(0.3, 0.04, 16), CFrame = CFrame.new(52 + i * 10, 0.215, -32),
			Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(170, 168, 150), Transparency = 0.4,
			CanCollide = false, CastShadow = false, Parent = lot })
	end
	-- wet puddles (reflective, slightly darker)
	for _ = 1, 16 do
		local x, z = rng:NextNumber(-95, 95), rng:NextNumber(-92, 50)
		local d = rng:NextNumber(4, 14)
		part({ Name = "Puddle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.05, d, d * rng:NextNumber(0.6, 1)),
			CFrame = CFrame.new(x, 0.215, z) * CFrame.Angles(0, rng:NextNumber(0, 6), math.rad(90)),
			Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(26, 28, 28), Reflectance = 0.22,
			Transparency = 0.2, CanCollide = false, CastShadow = false, Parent = lot })
	end
	print("[WB] ground ok")
end

-- ======================================================================================
-- POPULATE (all placed meshes, lights, interactables, colliders, horror anchors)
-- ======================================================================================

local function persistent(m: Model)
	pcall(function()
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
end

local function placeWire(parent: Instance, a: Vector3, b: Vector3, sag: number)
	local segs = 6
	local prev = a
	for i = 1, segs do
		local t = i / segs
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(math.pi * t) * sag, 0)
		local len = (p - prev).Magnitude
		part({ Name = "Wire", Size = Vector3.new(0.09, 0.09, len), CFrame = CFrame.lookAt((prev + p) / 2, p),
			Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(15, 15, 15), CanCollide = false,
			CanQuery = false, CastShadow = false, Parent = parent })
		prev = p
	end
end

local function blocked(x: number, z: number): boolean
	if x > -125 and x < 125 and z > -108 and z < 84 then
		return true -- the lot itself
	end
	if z > -150 and z < -92 then
		return true -- highway corridor
	end
	if z > 70 and math.abs(x - dirtRoadX(z)) < 14 then
		return true -- dirt road
	end
	for _, h in { Vector2.new(-200, -175), Vector2.new(230, -170), Vector2.new(-230, 140), Vector2.new(180, 210), Vector2.new(-150, -80) } do
		if (Vector2.new(x, z) - h).Magnitude < 28 then
			return true
		end
	end
	return false
end

function WB.populate()
	local gs = folder(workspace, "GasStation")
	local cs = folder(workspace, "ConvenienceStore")
	local fp = folder(workspace, "FuelPumps")
	local env = folder(workspace, "Environment")
	local deco = folder(workspace, "Decorations")
	local veh = folder(workspace, "Vehicles")
	local hor = folder(workspace, "HorrorObjects")
	local map = folder(workspace, "Map")
	for _, f in { cs, fp, env, deco, veh, hor, map } do
		clear(f)
	end
	for _, c in gs:GetChildren() do
		if c.Name ~= "Lot" then
			c:Destroy()
		end
	end
	local lights = folder(map, "Lights")
	local colliders = folder(map, "Colliders")
	local sounds = folder(map, "SoundEmitters")
	local cams = folder(map, "CCTVViews")
	local anchors = folder(hor, "Anchors")
	local Y = 0.2 -- lot surface

	-- ---------------------------------------------------------------- canopy + pumps
	local canopyCF = at(0, Y, -40)
	local canopy = place("Canopy", canopyCF, gs)
	signText(partNamed(canopy, "BrandPanel"), -canopyCF.ZVector * -1 * -1, "<b>PETRO SIKAT</b>",
		{ font = Enum.Font.GothamBlack, color = Color3.fromRGB(200, 80, 20), bright = 1.6, light = 0.2 })
	for i, x in { -18, 0, 18 } do
		place("PumpIsland", at(x, Y, -40), fp)
		local pump = place("FuelPump", at(x, Y + 0.2 * S, -40), fp, { Interact = "Pump", PumpIndex = i })
		persistent(pump)
		for _, side in { "Display", "DisplayBack" } do
			local d = partNamed(pump, side)
			local front = side == "Display" and -canopyCF.ZVector or canopyCF.ZVector
			signText(d, front, string.format('<font color="#ff4a2a">%s</font>\n<font color="#e8d080">00.00 L   ₱ 0.00</font>',
				({ "DIESEL", "UNLEADED", "PREMIUM" })[i]), { font = Enum.Font.Arcade, bg = Color3.fromRGB(12, 16, 14), bgT = 0,
				bright = 1.4, light = 0.1, ppu = 60 })
		end
		for _, dz in { -4.6, 4.6 } do
			local col = place("CanopyColumn", at(x, Y + 0.2 * S, -40 + dz, dz > 0 and 180 or 0), gs)
			collider(colliders, CFrame.new(x, Y + 8, -40 + dz), Vector3.new(1.9, 16, 1.9))
			if dz < 0 and i == 2 then
				place("FireExtinguisher", col:GetPivot() * L(0.45, 0, 0, 90), deco)
			end
		end
		place("SandBucket", at(x + 2.6, Y + 0.2 * S, -46.5), deco)
	end
	-- canopy lights: 6 spots under the roof (2 flicker)
	for ix, bx in { -5, 0, 5 } do
		for iy, by in { -3, 3 } do
			local tags = { "HG_CanopyLight" }
			if (ix == 3 and iy == 1) or (ix == 1 and iy == 2) then
				table.insert(tags, "HG_Flicker")
			end
			lightAt(lights, "CanopySpot", canopyCF * L(bx, by, 4.85) * CFrame.Angles(math.rad(-90), 0, 0), "SpotLight",
				{ Brightness = 2.4, Range = 28, Angle = 115, Color = Color3.fromRGB(214, 228, 255), Shadows = ix ~= 2,
					Face = Enum.NormalId.Front }, tags)
		end
	end
	place("TrashBin", at(24, Y, -30), deco)
	place("TrafficCone", at(-24, Y, -52), deco)
	place("TrafficCone", at(-26.5, Y, -50.5, 30), deco)
	soundAt(sounds, "CanopyHum", "fluorescent_hum_loop", canopyCF.Position + Vector3.new(0, 15, 0),
		{ Volume = 0.35, Looped = true, RollOffMinDistance = 10, RollOffMaxDistance = 60 })

	-- ---------------------------------------------------------------- convenience store
	local storeCF = at(70, Y, 2)
	local store = place("Store", storeCF, cs)
	persistent(store)
	signText(partNamed(store, "Sign"), -storeCF.ZVector,
		'<b>SIKAT MART</b>  <font color="#c0401c">24 ORAS</font>',
		{ font = Enum.Font.GothamBlack, color = Color3.fromRGB(40, 60, 40), bright = 1.3, light = 0.3 })
	local door = place("StoreDoor", storeCF * L(-4.15, -4.0, 0.18), cs, { Interact = "Door", OpenAngle = 100, DoorSound = "door_chime" })
	persistent(door)
	-- store colliders (walls with door gap, floor, roof)
	local function sc(bx, by, bz, sx, sy, sz)
		collider(colliders, storeCF * L(bx, by, bz), Vector3.new(sx * S, sz * S, sy * S), "StoreWall")
	end
	sc(0, 0, 0.09, 12.4, 8.4, 0.18) -- floor
	sc(0, 0, 3.4, 12.4, 8.4, 0.4) -- roof
	sc(-5.1, -4, 1.7, 1.8, 0.3, 3.4) -- front left of door
	sc(1.3, -4, 1.7, 8.2, 0.3, 3.4) -- front right (window wall)
	sc(-3.5, -4, 2.9, 1.4, 0.3, 1.0) -- above door
	sc(0, 4, 1.7, 12, 0.3, 3.4) -- back
	sc(-6, 0, 1.7, 0.3, 8, 3.4) -- left
	sc(6, 0, 1.7, 0.3, 8, 3.4) -- right
	sc(0, -5.4, 0.08, 12.4, 2.6, 0.16) -- sidewalk

	local function sp(name, bx, by, bz, yaw, parent, attrs)
		return place(name, storeCF * L(bx, by, bz, yaw), parent or cs, attrs)
	end
	local F = 0.21
	sp("CashierCounter", -3.6, 0.9, F, 0)
	sp("CashRegister", -4.3, 1.0, F + 1.0, 180)
	local monitor = sp("CCTVMonitor", -2.75, 1.1, F + 1.0, 180, cs, { Interact = "CCTV" })
	persistent(monitor)
	local bell = sp("CashierBell", -3.3, 0.65, F + 1.0, 0, cs, { Interact = "Bell" })
	persistent(bell)
	local radio = sp("Radio", -2.4, 1.7, F + 1.0, 180, cs, { Interact = "Radio" })
	persistent(radio)
	sp("Newspapers", -4.6, 0.75, F + 1.0, 10, cs, { Interact = "Read", Line = "Newspaper" })
	sp("MonoblocChair", -3.8, 2.5, F, 0)
	sp("BoxStack", -5.2, 3.3, F, 20)
	sp("WaterDispenser", -1.2, 3.6, F, 0)
	local altar = sp("WallAltar", -4.6, 3.72, F + 1.75, 0, hor)
	local nino = sp("SantoNino", -4.6, 3.66, F + 1.78, 0, hor, { Interact = "SantoNino" })
	persistent(nino)
	for i, bx in { -4.88, -4.32 } do
		local c = sp("Candle", bx, 3.62, F + 1.78, 0, hor)
		local fl = partNamed(c, "Flame_GlowWarm") or partNamed(c, "Flame")
		if fl then
			light("PointLight", fl, { Brightness = 0.6, Range = 6, Color = Color3.fromRGB(255, 150, 70), Shadows = false }, { "HG_Candle" })
		end
		c.Name = "AltarCandle" .. i
	end
	_ = altar
	local tv = sp("OldTV", -1.6, 3.5, F + 2.25, 0, cs, { Interact = "TV" })
	persistent(tv)
	local clock = sp("WallClock", 0.9, 3.86, F + 2.45, 0, cs, { Clock = true })
	persistent(clock)
	local utang = sp("PaperSign", -3.0, 3.87, F + 1.25, 0, deco)
	signText(mainPart(utang), -storeCF.ZVector, "BAWAL\nUTANG!", { font = Enum.Font.PermanentMarker, color = Color3.fromRGB(160, 20, 20) })
	local smoke = sp("PaperSign", 2.0, 3.87, F + 1.45, 0, deco)
	signText(mainPart(smoke), -storeCF.ZVector, "BAWAL\nMANIGARILYO", { font = Enum.Font.Arimo, color = Color3.fromRGB(30, 30, 30) })
	sp("Poster", 2.9, -3.87, F + 1.0, 180, deco)
	local warnIn = sp("PaperSign", -5.25, -3.87, F + 1.05, 180, deco, { Interact = "Read", Line = "WarningSign" })
	signText(mainPart(warnIn), storeCF.ZVector, "HUWAG LUMABAS\nPAGKATAPOS\nNG 12", { font = Enum.Font.PermanentMarker, color = Color3.fromRGB(20, 20, 20) })
	local missing = sp("PaperSign", -5.25, -4.13, F + 1.0, 0, deco, { Interact = "Read", Line = "MissingPoster" })
	signText(mainPart(missing), -storeCF.ZVector, "<b>NAWAWALA</b>\n\nMaria L. Santos, 19\nHuling nakita: Km 47\n2:30 AM", { font = Enum.Font.Arimo })
	local sw = sp("LightSwitch", -4.55, -3.89, F + 1.35, 180, cs, { Interact = "LightSwitch" })
	persistent(sw)
	sp("ShelfStocked", 0.2, 0.3, F, 90)
	sp("ShelfStocked", 2.6, 0.3, F, 90)
	sp("WallShelf", 0.3, 3.65, F, 0)
	sp("WallShelf", 5.6, 0.0, F, -90)
	sp("WallShelf", 5.6, -2.15, F, -90)
	for i, bx in { 2.7, 3.75, 4.8 } do
		local cooler = sp("BeverageCooler", bx, 3.4, F, 0)
		if i == 2 then
			soundAt(sounds, "FridgeHum", "fridge_hum_loop", cooler:GetPivot().Position + Vector3.new(0, 3, 0),
				{ Volume = 0.4, Looped = true, RollOffMinDistance = 6, RollOffMaxDistance = 40 })
		end
	end
	sp("IceCreamFreezer", 4.2, -2.95, F, 180)
	sp("FireExtinguisher", -5.78, -2.6, F + 0.35, 90, deco)
	for _, p in { { -3.5, 0.6 }, { 2.5, 0.0 } } do
		local fan = sp("CeilingFan", p[1], p[2], F + 2.92, 0, cs, { Fan = true })
		persistent(fan)
	end
	for _, bx in { -3.5, 0.5, 4.0 } do
		for _, by in { -2.0, 2.0 } do
			local fl = sp("FluorescentLight", bx, by, F + 2.92, 0, cs)
			for _, d in fl:GetDescendants() do
				if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
					CollectionService:AddTag(d, "HG_StoreLightPart")
				end
			end
		end
		lightAt(lights, "StoreLight", storeCF * L(bx, 0, F + 2.75), "PointLight",
			{ Brightness = 1.15, Range = 20, Color = Color3.fromRGB(225, 240, 212), Shadows = true }, { "HG_StoreLight" })
	end
	soundAt(sounds, "StoreHum", "fluorescent_hum_loop", (storeCF * L(0, 0, 2.8)).Position,
		{ Volume = 0.25, Looped = true, RollOffMinDistance = 5, RollOffMaxDistance = 30 })
	-- exterior: sign light, door lamps, outdoor seating
	lightAt(lights, "StoreSignLight", storeCF * L(0, -5.0, 3.0), "PointLight",
		{ Brightness = 1.2, Range = 16, Color = Color3.fromRGB(255, 170, 95), Shadows = false })
	lightAt(lights, "StoreDoorLamp", storeCF * L(-3.5, -4.6, 2.6), "PointLight",
		{ Brightness = 0.7, Range = 12, Color = Color3.fromRGB(255, 190, 120), Shadows = true })
	sp("MonoblocTable", 1.5, -5.6, 0.15, 0, deco)
	sp("MonoblocChair", 0.9, -5.4, 0.15, 70, deco)
	sp("MonoblocChairRed", 2.2, -5.9, 0.15, -100, deco)
	sp("MonoblocChair", 4.2, -5.2, 0.15, 160, deco)
	sp("TrashBin", -5.8, -5.2, 0.15, 0, deco)
	place("CCTVCamera", storeCF * L(5.7, -3.7, F + 2.75, -135), cs)

	-- ---------------------------------------------------------------- restroom (CR)
	local crCF = at(-70, Y, 5, -90)
	local cr = place("Restroom", crCF, gs)
	persistent(cr)
	signText(partNamed(cr, "Sign"), crCF.LookVector, "<b>CR</b>", { font = Enum.Font.GothamBlack, color = Color3.fromRGB(30, 50, 120) })
	local crDoor = place("RestroomDoor", crCF * L(-0.45, -1.3, 0.12), gs, { Interact = "Door", OpenAngle = -100, DoorSound = "door_creak", Restroom = true })
	persistent(crDoor)
	local function rc(bx, by, bz, sx, sy, sz)
		collider(colliders, crCF * L(bx, by, bz), Vector3.new(sx * S, sz * S, sy * S), "CRWall")
	end
	rc(0, 0, 0.06, 3.5, 2.9, 0.12)
	rc(0, 0, 2.9, 3.6, 3.0, 0.3)
	rc(-1.05, -1.3, 1.4, 1.15, 0.15, 2.8)
	rc(1.05, -1.3, 1.4, 1.15, 0.15, 2.8)
	rc(0, -1.3, 2.5, 0.95, 0.15, 0.7)
	rc(0, 1.3, 1.4, 3.2, 0.15, 2.8)
	rc(-1.6, 0, 1.4, 0.15, 2.6, 2.8)
	rc(1.6, 0, 1.4, 0.15, 2.6, 2.8)
	place("Toilet", crCF * L(0.85, 0.75, 0.14, 0), gs)
	place("Sink", crCF * L(-0.9, 1.05, 0.14, 0), gs)
	place("BrokenMirror", crCF * L(-0.9, 1.21, 1.15, 0), hor, { Interact = "Read", Line = "Mirror" })
	place("BaldeTabo", crCF * L(0.15, 0.95, 0.14, 0), gs)
	lightAt(lights, "CRInside", crCF * L(0, 0, 2.5), "PointLight",
		{ Brightness = 0.5, Range = 10, Color = Color3.fromRGB(255, 205, 150), Shadows = true }, { "HG_Flicker", "HG_CRLight" })
	lightAt(lights, "CROutside", crCF * L(0.8, -1.6, 2.4), "PointLight",
		{ Brightness = 0.6, Range = 14, Color = Color3.fromRGB(255, 185, 110), Shadows = true })
	anchorPart(anchors, "RestroomKnock", crCF * L(0, -0.6, 1.1))
	place("TrafficCone", at(-58, Y, -8), deco)

	-- ---------------------------------------------------------------- vehicles
	local tri = place("Tricycle", at(-84, Y, -26, -70), veh, { Interact = "Tricycle" })
	persistent(tri)
	local hl = partNamed(tri, "Headlights_GlowYellow") or partNamed(tri, "Headlights")
	if hl then
		hl.Material = Enum.Material.SmoothPlastic
		hl.Color = Color3.fromRGB(80, 75, 60)
		light("SpotLight", hl, { Enabled = false, Brightness = 3, Range = 45, Angle = 50, Color = Color3.fromRGB(255, 225, 160),
			Shadows = true, Face = frontFace(hl, tri:GetPivot().LookVector) }, { "HG_TricycleLight" })
	end
	place("Motorcycle", at(-60, 0, 96, 30) * CFrame.Angles(0, 0, math.rad(9)), veh)

	-- ---------------------------------------------------------------- roadside
	local sign = place("StationSign", at(100, Y, -90), gs)
	signText(partNamed(sign, "Logo"), -sign:GetPivot().ZVector, "<b>PETRO\nSIKAT</b>",
		{ font = Enum.Font.GothamBlack, color = Color3.fromRGB(210, 90, 25), bright = 1.8, light = 0.1 })
	signText(partNamed(sign, "Prices"), -sign:GetPivot().ZVector,
		"DIESEL  58.40\nUNLEADED  61.25\nPREMIUM  66.90", { font = Enum.Font.Arcade, color = Color3.fromRGB(20, 20, 20), bright = 1.5, light = 0.1 })
	collider(colliders, sign:GetPivot() * CFrame.new(0, 3, 0), Vector3.new(6, 6, 2.6))
	lightAt(lights, "SignLight", sign:GetPivot() * CFrame.new(0, 16, -4), "PointLight",
		{ Brightness = 1, Range = 18, Color = Color3.fromRGB(255, 140, 60), Shadows = false })

	-- drainage canal + streetlights
	for x = -250, 250, 13.2 do
		if math.abs(x + 45) > 17 and math.abs(x - 45) > 17 then
			place("DrainageCanal", at(x, 0, -101), env)
		end
	end
	for _, d in { { -45, -97, 0, true }, { 45, -97, 0, true }, { -300, -140, 180, false }, { 310, -140, 180, false }, { 620, -97, 0, false } } do
		local sl = place("Streetlight", at(d[1], 0, d[2], d[3]), env)
		collider(colliders, CFrame.new(d[1], 6, d[2]), Vector3.new(0.8, 12, 0.8))
		local lamp = partNamed(sl, "Lamp_GlowWarm") or partNamed(sl, "Lamp")
		if lamp then
			if d[1] == 620 then
				lamp.Material = Enum.Material.SmoothPlastic
				lamp.Color = Color3.fromRGB(50, 45, 40) -- dead lamp
			else
				light("SpotLight", lamp, { Brightness = d[4] and 1.8 or 1.0, Range = 48, Angle = 120,
					Color = Color3.fromRGB(255, 175, 100), Shadows = d[4], Face = Enum.NormalId.Bottom },
					d[4] and {} or { "HG_Flicker" })
			end
		end
	end

	-- utility poles along the far side of the highway + wires
	local poles = folder(env, "Poles")
	local wires = folder(env, "Wires")
	local prevEnds = nil
	for i, x in ipairs((function()
		local t = {}
		for xx = -630, 630, 90 do
			table.insert(t, xx)
		end
		return t
	end)()) do
		local name = (i % 3 == 0) and "ElectricPoleTransformer" or "ElectricPole"
		local pcf = at(x, 0, -142, 180)
		local pole = place(name, pcf, poles)
		collider(colliders, CFrame.new(x, 6, -142), Vector3.new(1.1, 12, 1.1))
		local ends = { (pcf * L(-1.1, -0.15, 8.5)).Position, (pcf * L(1.1, -0.15, 8.5)).Position }
		if prevEnds then
			placeWire(wires, prevEnds[1], ends[1], 2.2)
			placeWire(wires, prevEnds[2], ends[2], 2.6)
		end
		prevEnds = ends
		if name == "ElectricPoleTransformer" and math.abs(x) < 200 then
			soundAt(sounds, "TransformerBuzz", "electric_buzz_loop", (pcf * L(0, -0.45, 6.8)).Position,
				{ Volume = 0.3, Looped = true, RollOffMinDistance = 4, RollOffMaxDistance = 35 })
		end
		_ = pole
	end
	-- service drop from the nearest pole to the store roof
	placeWire(wires, (at(90, 0, -142, 180) * L(1.1, -0.15, 8.5)).Position, (storeCF * L(-5.5, -3.5, 3.5)).Position, 3)
	-- poles following the dirt road into the forest
	local prev = nil
	for z = 90, 420, 70 do
		local x = dirtRoadX(z) + 12
		local pcf = at(x, 0, z, 90)
		place("ElectricPole", pcf, poles)
		collider(colliders, CFrame.new(x, 6, z), Vector3.new(1.1, 12, 1.1))
		local e = (pcf * L(1.1, -0.15, 8.5)).Position
		if prev then
			placeWire(wires, prev, e, 2.4)
		end
		prev = e
	end

	-- road signs (Filipino)
	local function roadSign(x, z, yaw, text, color)
		local rs = place("RoadSign", at(x, 0, z, yaw), env)
		signText(partNamed(rs, "Panel"), rs:GetPivot().LookVector, text,
			{ font = Enum.Font.Arimo, color = color or Color3.fromRGB(215, 215, 205), light = 1 })
	end
	roadSign(-200, -97, 0, "<b>STA. LUCIA  18 km</b>\nSAN ISIDRO  3 km")
	roadSign(170, -143, 180, "<b>MAG-INGAT SA\nPAGMAMANEHO</b>")
	roadSign(-420, -143, 180, "<b>Km 47</b>")
	place("RoadSignDiamond", at(330, 0, -97, 0), env)
	place("RoadSignDiamond", at(-360, 0, -143, 180), env)

	-- road closures far away (natural boundary, with fog + forest)
	for _, side in { -1, 1 } do
		for j = -2, 2 do
			place("ConcreteBarrier", at(side * 640, 0.15, -120 + j * 6.8, 0) * CFrame.Angles(0, math.rad(90), 0), env)
		end
		collider(colliders, CFrame.new(side * 640, 3, -120), Vector3.new(3, 6, 36))
		local ws = place("WarningSign", at(side * 632, 0, -112, side > 0 and 90 or -90), deco)
		signText(partNamed(ws, "Board"), ws:GetPivot().LookVector, "DAAN SARADO\nHUWAG TUMULOY", { font = Enum.Font.PermanentMarker })
	end

	-- waiting shed across the road, sari-sari store, houses
	local shed = place("WaitingShed", at(60, 0.1, -152, 180), gs)
	signText(partNamed(shed, "Sign"), shed:GetPivot().LookVector, "WAITING SHED\n<font size=\"14\">Proyekto ng Brgy. San Isidro</font>",
		{ font = Enum.Font.Arimo, color = Color3.fromRGB(30, 60, 130) })
	local shedCF = shed:GetPivot()
	collider(colliders, shedCF * L(0, 0.8, 0.6), Vector3.new(4 * S, 1.2 * S, 0.3 * S))
	collider(colliders, shedCF * L(0, 0.45, 0.3), Vector3.new(3.6 * S, 0.6 * S, 0.5 * S))
	place("Newspapers", shedCF * L(-1.0, 0.45, 0.6, 30), hor, { Interact = "Read", Line = "Newspaper" })

	local sari = place("SariSari", at(-150, 0.1, -80, 0), gs)
	signText(partNamed(sari, "Sign"), sari:GetPivot().LookVector, "<b>ALING NENA</b>\nSARI-SARI STORE",
		{ font = Enum.Font.Arimo, color = Color3.fromRGB(150, 30, 30) })
	collider(colliders, sari:GetPivot() * CFrame.new(0, 4.5, 0), Vector3.new(3.2 * S, 9, 2.8 * S))
	place("Bench", sari:GetPivot() * L(0, -2.2, 0, 0), deco)
	lightAt(lights, "SariBulb", sari:GetPivot() * L(0, -1.6, 2.3), "PointLight",
		{ Brightness = 0.7, Range = 16, Color = Color3.fromRGB(255, 180, 100), Shadows = true }, { "HG_Flicker" })

	for _, h in { { "House", -200, -175, 180 }, { "HouseNipa", 230, -170, 170 }, { "House", -230, 140, 120 }, { "HouseNipa", 180, 210, -30 } } do
		local hm = place(h[1], at(h[2], 0, h[3], h[4]), env)
		collider(colliders, hm:GetPivot() * CFrame.new(0, 6, 0), Vector3.new(7 * S, 12, 6 * S))
	end
	lightAt(lights, "HouseWindow", at(-200, 0, -175, 180) * L(2.2, -2.5, 1.6), "PointLight",
		{ Brightness = 0.35, Range = 10, Color = Color3.fromRGB(255, 160, 90), Shadows = false })

	-- back fence with gap for the dirt road
	for x = -105, 105, 9.9 do
		if math.abs(x) > 12 then
			place("BlockFence", at(x, 0, 74), env)
		end
	end
	collider(colliders, CFrame.new(-60, 3, 74), Vector3.new(100, 6, 0.6))
	collider(colliders, CFrame.new(60, 3, 74), Vector3.new(100, 6, 0.6))

	-- ---------------------------------------------------------------- horror set dressing
	local altarCF = at(-128, 0, -93, 0)
	place("RoadAltar", altarCF, hor, { Interact = "Read", Line = "Altar" })
	collider(colliders, altarCF * CFrame.new(0, 3, 0), Vector3.new(2, 6, 2))
	lightAt(lights, "AltarCandle", altarCF * L(0, -0.2, 1.2), "PointLight",
		{ Brightness = 0.5, Range = 8, Color = Color3.fromRGB(255, 140, 60), Shadows = false }, { "HG_Candle" })
	place("GraveCross", at(-136, 0, -94, 10), hor)
	local ws = place("WarningSign", at(dirtRoadX(80) + 9, 0, 80, 180), hor, { Interact = "Read", Line = "WarningSign" })
	signText(partNamed(ws, "Board"), ws:GetPivot().LookVector, "HUWAG LUMABAS\nPAGKATAPOS NG 12", { font = Enum.Font.PermanentMarker })
	place("WoodenCross", at(dirtRoadX(160) - 10, 0, 160, 20), hor)
	place("PhotoFrame", altarCF * L(0.12, -0.2, 1.05, 10), hor)

	-- anchors used by the horror director (invisible)
	anchorPart(anchors, "CoconutPerson", at(-122, 0, -80, 180) * CFrame.new(0, 0, 0))
	anchorPart(anchors, "WindowShadow", storeCF * L(2.0, -6.6, 0.15, 180))
	anchorPart(anchors, "Customer", storeCF * L(-3.4, -0.2, F, 180))
	anchorPart(anchors, "BehindCounter", storeCF * L(-3.8, 2.6, F))
	anchorPart(anchors, "WhiteLadyStart", at(-260, 0, -100, 0))
	anchorPart(anchors, "WhiteLadyEnd", at(-260, 0, -146, 0))
	for i, x in { -380, -220, 180, 300, 460 } do
		anchorPart(anchors, "HighwayFigure" .. i, at(x, 0, x % 2 == 0 and -97 or -144, 0))
	end
	for i, p in { { -40, 105 }, { 30, 140 }, { -15, 200 } } do
		anchorPart(anchors, "ForestFigure" .. i, at(p[1], 0, p[2], 180))
	end

	-- spawn: behind the counter, like starting the shift
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "ShiftSpawn"
	spawnLoc.Anchored = true
	spawnLoc.Size = Vector3.new(4, 0.2, 4)
	spawnLoc.CFrame = storeCF * L(-3.6, 2.7, 0.23, 0)
	spawnLoc.Transparency = 1
	spawnLoc.CanCollide = false
	spawnLoc.Neutral = true
	spawnLoc.Duration = 0
	for _, d in spawnLoc:GetChildren() do
		d:Destroy()
	end
	spawnLoc.Parent = map

	-- CCTV views (camera CFrames)
	local function camView(name, pos, target)
		local p = anchorPart(cams, name, CFrame.lookAt(pos, target))
		return p
	end
	camView("CAM1", (storeCF * L(5.5, -3.5, 2.95)).Position, (storeCF * L(-2.5, 2.0, 0.8)).Position)
	camView("CAM2", (storeCF * L(-6.2, -4.6, 3.3)).Position, Vector3.new(0, 2, -45))
	camView("CAM3", Vector3.new(-26, 15, -24), Vector3.new(-80, 0, -10))
	camView("CAM4", Vector3.new(98, 19, -92), Vector3.new(-120, 0, -120))
	place("CCTVCamera", CFrame.lookAt(Vector3.new(-26, 15.4, -24), Vector3.new(-80, 0, -10)) * CFrame.Angles(0, math.rad(180), 0), gs)

	-- ---------------------------------------------------------------- vegetation
	local veg = folder(env, "Vegetation")
	local function coconut(x, z)
		local nm = ({ "CoconutTreeA", "CoconutTreeB", "CoconutTreeC" })[rng:NextInteger(1, 3)]
		place(nm, at(x, 0, z, rng:NextNumber(0, 360)), veg)
		collider(colliders, CFrame.new(x, 3, z), Vector3.new(1.3, 6, 1.3), "Trunk")
	end
	-- hero coconut trees around the station
	for _, p in { { -124, -86 }, { -118, -30 }, { -122, 30 }, { -112, 66 }, { 118, -40 }, { 116, 20 }, { 120, 62 },
		{ -40, 86 }, { 45, 90 }, { 96, -97 }, { -96, -97 }, { 140, -86 }, { -175, -95 }, { 10, -160 }, { 120, -160 } } do
		coconut(p[1], p[2])
	end
	local placed = 0
	while placed < 46 do
		local x, z = rng:NextNumber(-330, 330), rng:NextNumber(-260, 330)
		if not blocked(x, z) then
			coconut(x, z)
			placed += 1
		end
	end
	task.wait()
	placed = 0
	while placed < 30 do
		local x, z = rng:NextNumber(-260, 260), rng:NextNumber(-250, 260)
		if not blocked(x, z) then
			place("BananaTree", at(x, 0, z, rng:NextNumber(0, 360)), veg)
			placed += 1
		end
	end
	for _, p in { { -84, 80 }, { -95, 84 }, { 88, 82 }, { -160, -60 }, { -140, -64 } } do
		place("BananaTree", at(p[1], 0, p[2], rng:NextNumber(0, 360)), veg)
	end
	placed = 0
	while placed < 80 do
		local x, z = rng:NextNumber(-300, 300), rng:NextNumber(-240, 300)
		if not blocked(x, z) then
			place("Bush", at(x, 0, z, rng:NextNumber(0, 360)), veg)
			placed += 1
		end
	end
	task.wait()
	-- tall grass: hugging the lot edges, roadside, and scattered
	for _ = 1, 70 do
		local side = rng:NextInteger(1, 3)
		local x, z
		if side == 1 then
			x, z = rng:NextNumber(-125, -112) * (rng:NextNumber() > 0.5 and 1 or -1), rng:NextNumber(-95, 80)
		elseif side == 2 then
			x, z = rng:NextNumber(-300, 300), rng:NextNumber(-96, -92)
			if math.abs(math.abs(x) - 45) < 18 then
				x += 40
			end
		else
			x, z = rng:NextNumber(-300, 300), rng:NextNumber(-160, -148)
		end
		place("TallGrass", at(x, 0, z, rng:NextNumber(0, 360)), veg)
	end
	placed = 0
	while placed < 110 do
		local x, z = rng:NextNumber(-340, 340), rng:NextNumber(-260, 340)
		if not blocked(x, z) then
			place("TallGrass", at(x, 0, z, rng:NextNumber(0, 360)), veg)
			placed += 1
		end
	end
	task.wait()
	-- dark forest ring (natural map boundary)
	local forest = folder(env, "Forest")
	placed = 0
	local tries = 0
	while placed < 190 and tries < 3000 do
		tries += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(230, 470)
		local x, z = math.cos(a) * r, math.sin(a) * r + 40
		local nearRoad = z > -150 and z < -92
		if not nearRoad and not blocked(x, z) then
			place("ForestTree", at(x, 0, z, rng:NextNumber(0, 360)) * CFrame.new(0, 0, 0), forest)
			placed += 1
			if placed % 40 == 0 then
				task.wait()
			end
		end
	end
	-- tree walls hugging the highway far out, so the road becomes a dark tunnel
	for x = 260, 630, 26 do
		for _, sx in { -1, 1 } do
			for _, z in { -160, -84 } do
				place("ForestTree", at(sx * x + rng:NextNumber(-8, 8), 0, z + rng:NextNumber(-6, 6), rng:NextNumber(0, 360)), forest)
			end
		end
	end
	for _ = 1, 25 do
		local x, z = rng:NextNumber(-300, 300), rng:NextNumber(-250, 300)
		if not blocked(x, z) then
			place("Rock", at(x, 0, z, rng:NextNumber(0, 360)), veg)
		end
	end
	print("[WB] populate ok")
end

-- ======================================================================================
-- SOUNDS (ambient beds; positional emitters are created in populate)
-- ======================================================================================

function WB.sounds()
	local amb = folder(SoundService, "AmbientSounds")
	clear(amb)
	for _, s in { { "crickets_loop", 0.35 }, { "wind_trees_loop", 0.28 }, { "highway_distant_loop", 0.22 }, { "horror_drone_loop", 0.06 } } do
		local snd = Instance.new("Sound")
		snd.Name = s[1]
		snd:SetAttribute("HG_Sound", s[1])
		snd.SoundId = Config.sound(s[1])
		snd.Volume = s[2]
		snd.Looped = true
		snd.Parent = amb
	end
	local ha = folder(SoundService, "HorrorAudio")
	clear(ha)
	for _, n in { "knock", "knock_heavy", "whisper", "stinger_soft", "radio_voice", "dog_bark_distant", "motorcycle_passby" } do
		local snd = Instance.new("Sound")
		snd.Name = n
		snd:SetAttribute("HG_Sound", n)
		snd.SoundId = Config.sound(n)
		snd.Parent = ha
	end
	local ea = folder(SoundService, "EnvironmentalAudio")
	clear(ea)
	for _, n in { "door_creak", "door_chime", "door_glass_shut", "cashier_bell", "switch_click", "footstep_concrete", "radio_static_loop", "tv_static_loop" } do
		local snd = Instance.new("Sound")
		snd.Name = n
		snd:SetAttribute("HG_Sound", n)
		snd.SoundId = Config.sound(n)
		snd.Parent = ea
	end
	print("[WB] sounds ok")
end

-- Re-apply Config sound ids to every Sound tagged with HG_Sound (after uploading audio).
function WB.bindSounds()
	local n = 0
	for _, root in { workspace, SoundService } do
		for _, d in root:GetDescendants() do
			if d:IsA("Sound") and d:GetAttribute("HG_Sound") then
				d.SoundId = Config.sound(d:GetAttribute("HG_Sound"))
				n += 1
			end
		end
	end
	print("[WB] bound sounds", n)
end

function WB.run(step: string)
	manifest = nil
	if step == "all" then
		WB.structure()
		WB.lighting()
		WB.terrain()
		WB.ground()
		WB.populate()
		WB.sounds()
	else
		(WB :: any)[step]()
	end
	game:GetService("ChangeHistoryService"):SetWaypoint("HG WorldBuilder " .. step)
	return "ok " .. step
end

return WB
