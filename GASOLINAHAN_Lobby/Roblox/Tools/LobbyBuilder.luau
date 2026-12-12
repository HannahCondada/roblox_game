-- GASOLINAHAN Lobby - builds the lobby map (ServerStorage.LobbyTools.LobbyBuilder, edit-time, lobby place only)
--
--   require(game.ServerStorage.LobbyTools.LobbyBuilder).build()
--
-- Rebuilds only what it owns: workspace.GASOLINAHAN_Lobby, SoundService.LobbyAudio, Lighting children named
-- "Lobby_*", ReplicatedStorage.LobbyShared.Watcher, and the terrain inside the lobby's bounds.
-- Models come from ServerStorage.LobbyAssets (made by LobbyAssetImporter from the Blender export). A missing
-- model is replaced by a labelled grey box so the layout still builds.
-- It refuses to run in the gas station place.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")

local GAMEPLAY_PLACE_ID = 128144342912033
local S = 3.3 -- studs per metre (same as the gas station)
local HALF = 190 -- the playable square is +-HALF studs

local AUDIO = {
	crickets = 110682928415394,
	wind = 87262034507169,
	drone = 78619803957041,
	highway = 74756142715003,
	buzz = 133285100478825,
	fluoro = 116891230470000,
	radio = 72146017833135,
	tv = 70563238686470,
	dog = 113088123888227,
	moto = 70545305550766,
	knock = 121408217998959,
	whisper = 113939742434684,
	stinger = 74207254964553,
	radioVoice = 135550411203785,
}

local B = {}
local root: Folder
local missing = {}

-- ---------------------------------------------------------------- helpers
local function folder(name: string, parent: Instance): Folder
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f :: Folder
end

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "Parent" then
			(p :: any)[k] = v
		end
	end
	p.Parent = props.Parent
	return p
end

local function sound(id: number, props: { [string]: any }): Sound
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	for k, v in props do
		if k ~= "Parent" then
			(s :: any)[k] = v
		end
	end
	s:SetAttribute("BaseVolume", s.Volume)
	s.Parent = props.Parent
	return s
end

-- the model's note (pivot-local studs) or a fallback
local function note(m: Model, name: string, fallback: Vector3): Vector3
	local v = m:GetAttribute("N_" .. name)
	return typeof(v) == "Vector3" and v or fallback
end

local function place(assetName: string, cf: CFrame, parent: Instance, name: string?): Model
	local lib = ServerStorage:FindFirstChild("LobbyAssets")
	local src = lib and lib:FindFirstChild(assetName)
	local m: Model
	if src then
		m = src:Clone()
	else
		missing[assetName] = true
		m = Instance.new("Model")
		local p = part({ Size = Vector3.new(4, 4, 4), Color = Color3.fromRGB(120, 120, 120), Material = Enum.Material.SmoothPlastic, Parent = m })
		p.CFrame = CFrame.new(0, 2, 0)
		m.WorldPivot = CFrame.new()
		m:SetAttribute("Placeholder", true)
	end
	m.Name = name or assetName
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- a flat text panel facing the model's front (LookVector), centred on a note
local function textPanel(m: Model, noteName: string, size: Vector2, text: string, opts: { [string]: any }?): Part
	local o = opts or {}
	local local_ = note(m, noteName, Vector3.new(0, size.Y, -0.3))
	local cf = m:GetPivot() * CFrame.new(local_) * CFrame.new(0, 0, -(o.out or 0.06))
	local p = part({
		Name = o.name or "Text",
		Size = Vector3.new(size.X, size.Y, 0.05),
		CFrame = cf,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	local gui = Instance.new("SurfaceGui")
	gui.Name = o.guiName or "Gui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = o.pps or 60
	gui.LightInfluence = o.lit or 1
	gui.Brightness = o.brightness or 1
	gui.MaxDistance = o.maxDistance or 220
	gui.Parent = p
	if text ~= "" then
		local l = Instance.new("TextLabel")
		l.Name = "Label"
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Text = text
		l.TextScaled = true
		l.TextWrapped = true
		l.FontFace = o.font or Font.fromEnum(Enum.Font.SpecialElite)
		l.TextColor3 = o.color or Color3.fromRGB(40, 36, 30)
		l.TextTransparency = o.fade or 0.12
		l.Rotation = o.rot or 0
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.04, 0)
		pad.PaddingRight = UDim.new(0.04, 0)
		pad.PaddingTop = UDim.new(0.08, 0)
		pad.PaddingBottom = UDim.new(0.08, 0)
		pad.Parent = l
		l.Parent = gui
	end
	return p
end

local function light(class: string, parentPart: BasePart, props: { [string]: any }, flicker: boolean?)
	local l = Instance.new(class)
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parentPart
	if flicker then
		CollectionService:AddTag(l, "LobbyFlicker")
	end
	return l
end

-- an anchor part at a note, used to hold lights and sounds
local function anchorAt(m: Model, noteName: string, fallback: Vector3, name: string, neon: Color3?): Part
	local p = part({
		Name = name,
		Size = neon and Vector3.new(0.6, 0.15, 1.2) or Vector3.new(0.2, 0.2, 0.2),
		CFrame = m:GetPivot() * CFrame.new(note(m, noteName, fallback)),
		Transparency = neon and 0 or 1,
		Material = Enum.Material.Neon,
		Color = neon or Color3.new(),
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = m,
	})
	return p
end

-- ---------------------------------------------------------------- ground, road, bounds
local function ground()
	local T = workspace.Terrain
	local r = Region3.new(Vector3.new(-HALF - 80, -30, -HALF - 80), Vector3.new(HALF + 80, 60, HALF + 80)):ExpandToGrid(4)
	T:FillRegion(r, 4, Enum.Material.Air)
	T:FillBlock(CFrame.new(0, -6, 0), Vector3.new(2 * HALF + 160, 12, 2 * HALF + 160), Enum.Material.Grass)
	T:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(46, 58, 36))
	T:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(58, 48, 36))
	-- dirt patches and a gravel lot in front of the hall
	local rnd = Random.new(46)
	for _ = 1, 26 do
		local x, z = rnd:NextNumber(-HALF, HALF), rnd:NextNumber(-HALF, HALF)
		if math.abs(z) > 24 then
			T:FillCylinder(CFrame.new(x, -0.4, z), 1.4, rnd:NextNumber(6, 16), Enum.Material.Mud)
		end
	end
	T:FillBlock(CFrame.new(20, -0.5, -40), Vector3.new(150, 1.4, 50), Enum.Material.Ground)
	T:FillBlock(CFrame.new(-40, -0.5, 36), Vector3.new(80, 1.4, 26), Enum.Material.Ground)
	-- low hills beyond the bounds (fog hides the edge)
	for i = 1, 40 do
		local a = i / 40 * math.pi * 2
		local d = HALF + rnd:NextNumber(30, 60)
		T:FillBall(Vector3.new(math.cos(a) * d, rnd:NextNumber(-8, 2), math.sin(a) * d), rnd:NextNumber(26, 40), Enum.Material.Grass)
	end
end

local function road(parent: Instance)
	local f = folder("Road", parent)
	local W = 30
	part({ Name = "Asphalt", Size = Vector3.new(2 * HALF + 160, 1, W), CFrame = CFrame.new(0, -0.35, 0), Material = Enum.Material.Asphalt, Color = Color3.fromRGB(44, 44, 46), Parent = f })
	for _, z in { -W / 2 - 3, W / 2 + 3 } do
		part({ Name = "Shoulder", Size = Vector3.new(2 * HALF + 160, 1, 6), CFrame = CFrame.new(0, -0.45, z), Material = Enum.Material.Pebble, Color = Color3.fromRGB(78, 72, 62), Parent = f })
	end
	local rnd = Random.new(7)
	for x = -HALF - 70, HALF + 70, 24 do
		if rnd:NextNumber() > 0.25 then -- some dashes worn away
			part({ Name = "Dash", Size = Vector3.new(10, 0.05, 0.6), CFrame = CFrame.new(x, 0.16, 0), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(196, 186, 150), Transparency = rnd:NextNumber(0.3, 0.6), CanCollide = false, Parent = f })
		end
	end
	-- cracks and patches
	for _ = 1, 30 do
		part({ Name = "Patch", Size = Vector3.new(rnd:NextNumber(3, 9), 0.05, rnd:NextNumber(2, 6)), CFrame = CFrame.new(rnd:NextNumber(-HALF, HALF), 0.16, rnd:NextNumber(-12, 12)) * CFrame.Angles(0, rnd:NextNumber(0, 3), 0), Material = Enum.Material.Asphalt, Color = Color3.fromRGB(34, 34, 36), CanCollide = false, Parent = f })
	end
end

local function bounds(parent: Instance)
	local f = folder("Bounds", parent)
	for _, d in { { Vector3.new(2 * HALF, 80, 2), CFrame.new(0, 38, -HALF) }, { Vector3.new(2 * HALF, 80, 2), CFrame.new(0, 38, HALF) }, { Vector3.new(2, 80, 2 * HALF), CFrame.new(-HALF, 38, 0) }, { Vector3.new(2, 80, 2 * HALF), CFrame.new(HALF, 38, 0) } } do
		part({ Name = "Wall", Size = d[1], CFrame = d[2], Transparency = 1, CanQuery = false, Parent = f })
	end
end

-- ---------------------------------------------------------------- spawn, waiting shed
local function spawnArea(parent: Instance)
	local f = folder("SpawnArea", parent)
	local shed = place("WaitingShed", CFrame.new(0, 0, 30), f)
	textPanel(shed, "fascia", Vector2.new(13, 1.1), "WAITING SHED  ·  HANDOG NG BRGY. KM 46", { color = Color3.fromRGB(30, 50, 110), font = Font.fromEnum(Enum.Font.Bangers) })
	for i, x in { -9, -3, 3, 9 } do
		local sp = Instance.new("SpawnLocation")
		sp.Name = "LobbySpawn" .. i
		sp.Anchored = true
		sp.Size = Vector3.new(5, 0.4, 5)
		sp.CFrame = CFrame.new(x, 0.1, 22) * CFrame.Angles(0, math.rad(180), 0)
		sp.Transparency = 1
		sp.CanCollide = false
		sp.Duration = 0
		sp.Neutral = true
		local decal = sp:FindFirstChildWhichIsA("Decal")
		if decal then
			decal:Destroy()
		end
		sp.Parent = f
	end
end

-- ---------------------------------------------------------------- matchmaking hall + terminals
local function matchmaking(parent: Instance)
	local f = folder("Matchmaking", parent)
	local hallCF = CFrame.new(40, 0, -48) * CFrame.Angles(0, math.rad(180), 0) -- faces the road (+Z)
	local hall = place("RegistrationHall", hallCF, f)
	textPanel(hall, "sign", Vector2.new(21, 2.4), "TALAAN NG MGA GRUPO", { color = Color3.fromRGB(120, 24, 20), font = Font.fromEnum(Enum.Font.Bangers), fade = 0.15 })
	textPanel(hall, "sign", Vector2.new(21, 0.8), "BRGY. KM 46  ·  REGISTRATION  ·  BAWAL ANG TAMBAY DITO", { name = "SubText", color = Color3.fromRGB(40, 36, 30), out = 0.08, font = Font.fromEnum(Enum.Font.SpecialElite) }).CFrame *= CFrame.new(0, -1.15, 0)
	-- fluorescent tubes: light + hum, one dead
	for i = 1, 4 do
		local a = anchorAt(hall, "tube" .. i, Vector3.new(-19.8 + (i - 1) * 13.2, 10, 1.3), "TubeLight" .. i)
		if i ~= 4 then
			light("SurfaceLight", a, { Face = Enum.NormalId.Bottom, Range = 18, Angle = 120, Brightness = 1.4, Color = Color3.fromRGB(205, 235, 220), Shadows = true }, i ~= 2)
			sound(AUDIO.fluoro, { Name = "Hum", Looped = true, Playing = true, Volume = 0.25, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 6, RollOffMaxDistance = 36, Parent = a })
		end
	end
	-- 8 terminals, two per bay
	local terms = folder("Terminals", f)
	local slot = 0
	for bay = 1, 4 do
		local bayL = note(hall, "bay" .. bay, Vector3.new(-19.8 + (bay - 1) * 13.2, 0.5, 5.8))
		for _, dx in { -3.4, 3.4 } do
			slot += 1
			local cf = hallCF * CFrame.new(bayL + Vector3.new(dx, 0, 0))
			local t = place("RegistrationTerminal", cf, terms, string.format("Terminal_%d", slot))
			t:SetAttribute("Slot", slot)
			-- the CRT screen text
			local screen = textPanel(t, "screen", Vector2.new(1.3, 1.0), "", { name = "ScreenFace", guiName = "Display", pps = 160, lit = 0, brightness = 1.6, maxDistance = 60, out = 0.04 })
			local gui = screen:FindFirstChild("Display") :: SurfaceGui
			local bg = Instance.new("Frame")
			bg.Size = UDim2.fromScale(1, 1)
			bg.BackgroundColor3 = Color3.fromRGB(6, 18, 10)
			bg.BorderSizePixel = 0
			bg.Parent = gui
			local mono = Font.fromEnum(Enum.Font.Code)
			local function lbl(name: string, y: number, h: number, size: number, col: Color3)
				local l = Instance.new("TextLabel")
				l.Name = name
				l.BackgroundTransparency = 1
				l.Position = UDim2.fromScale(0.05, y)
				l.Size = UDim2.fromScale(0.9, h)
				l.FontFace = mono
				l.TextSize = size
				l.TextColor3 = col
				l.TextXAlignment = Enum.TextXAlignment.Left
				l.TextYAlignment = Enum.TextYAlignment.Top
				l.TextWrapped = true
				l.Text = ""
				l.Parent = bg
			end
			lbl("Title", 0.04, 0.14, 18, Color3.fromRGB(120, 255, 150))
			lbl("Count", 0.04, 0.14, 18, Color3.fromRGB(120, 255, 150))
			bg.Count.TextXAlignment = Enum.TextXAlignment.Right
			lbl("Status", 0.2, 0.12, 14, Color3.fromRGB(120, 255, 150))
			lbl("Members", 0.36, 0.6, 15, Color3.fromRGB(150, 230, 160))
			local scan = Instance.new("UIGradient")
			scan.Rotation = 90
			scan.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.25) })
			scan.Parent = bg
			light("PointLight", screen, { Range = 7, Brightness = 0.6, Color = Color3.fromRGB(90, 230, 130) }, false)
			sound(AUDIO.tv, { Name = "CRTWhine", Looped = true, Playing = true, Volume = 0.05, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 3, RollOffMaxDistance = 14, Parent = screen })
			-- prompt
			local pa = Instance.new("Attachment")
			pa.Name = "PromptPoint"
			pa.Position = screen.CFrame:PointToObjectSpace((t:GetPivot() * CFrame.new(note(t, "prompt", Vector3.new(-0.4, 3.3, -1.1)))).Position)
			pa.Parent = screen
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "Prompt"
			prompt.ActionText = "Gamitin [Use]"
			prompt.ObjectText = string.format("Terminal %02d", slot)
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 9
			prompt.RequiresLineOfSight = false
			prompt.Style = Enum.ProximityPromptStyle.Default
			prompt.Parent = pa
		end
	end
	-- bulletin board out front, angled toward the spawn
	local board = place("BulletinBoard", hallCF * CFrame.new(-32, 0, -12) * CFrame.Angles(0, math.rad(-25), 0), f)
	textPanel(board, "face", Vector2.new(3.2, 2.9),
		"PAANO SUMALI\n\n1. Lumapit sa terminal.\n2. Pindutin ang [E].\n3. Hanggang 4 kada grupo.\n4. Lider ang magsisimula.\n\n[Walk to a terminal, press E. Up to 4 per group. The leader starts.]",
		{ font = Font.fromEnum(Enum.Font.SpecialElite), color = Color3.fromRGB(30, 28, 24), pps = 120 })
	local lamp = part({ Name = "BoardLamp", Size = Vector3.new(0.5, 0.3, 0.5), CFrame = board:GetPivot() * CFrame.new(0, 7.9, -1.2), Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 190, 120), CanCollide = false, Parent = board })
	light("SpotLight", lamp, { Face = Enum.NormalId.Bottom, Range = 14, Angle = 70, Brightness = 1.5, Color = Color3.fromRGB(255, 190, 120) }, true)
	-- clutter and fences around the hall
	place("Debris", hallCF * CFrame.new(31, 0, -4) * CFrame.Angles(0, 0.6, 0), f)
	place("BambooFence", hallCF * CFrame.new(-40, 0, 2) * CFrame.Angles(0, math.rad(90), 0), f)
	place("BambooFence", hallCF * CFrame.new(-40, 0, 15.5) * CFrame.Angles(0, math.rad(92), 0), f)
	place("BambooFence", hallCF * CFrame.new(40, 0, 6) * CFrame.Angles(0, math.rad(88), 0), f)
	return hall
end

-- ---------------------------------------------------------------- roadside set
local function roadside(parent: Instance)
	local f = folder("Roadside", parent)
	-- the long-closed station, across from the shed
	local canopy = place("AbandonedCanopy", CFrame.new(-48, 0, -46) * CFrame.Angles(0, math.rad(180), 0), f)
	textPanel(canopy, "fascia", Vector2.new(22, 2.0), "GASOLINAHAN  ·  SARADO", { color = Color3.fromRGB(150, 30, 24), font = Font.fromEnum(Enum.Font.Bangers), fade = 0.35 })
	local cl = anchorAt(canopy, "lamp", Vector3.new(6.6, 16, -5), "CanopyLamp", Color3.fromRGB(230, 240, 255))
	light("SpotLight", cl, { Face = Enum.NormalId.Bottom, Range = 30, Angle = 100, Brightness = 1.2, Color = Color3.fromRGB(200, 225, 255), Shadows = true }, true)
	sound(AUDIO.buzz, { Name = "Buzz", Looped = true, Playing = true, Volume = 0.3, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 5, RollOffMaxDistance = 40, Parent = cl })
	local pylon = place("PricePylon", CFrame.new(-86, 0, -22) * CFrame.Angles(0, math.rad(160), 0), f)
	textPanel(pylon, "face", Vector2.new(7, 1.9), "GASOLINAHAN", { color = Color3.fromRGB(150, 30, 24), font = Font.fromEnum(Enum.Font.Bangers) })
	place("Debris", CFrame.new(-30, 0, -60) * CFrame.Angles(0, 2.1, 0), f)

	-- sari-sari store on the spawn side, the only lit window around
	local store = place("SariSariStore", CFrame.new(-52, 0, 40), f)
	textPanel(store, "sign", Vector2.new(10.8, 1.6), "TINDAHAN NI ALING NENA", { color = Color3.fromRGB(150, 30, 24), font = Font.fromEnum(Enum.Font.Bangers) })
	local bulb = anchorAt(store, "bulb", Vector3.new(0, 7, -8.9), "Bulb")
	light("PointLight", bulb, { Range = 16, Brightness = 1.6, Color = Color3.fromRGB(255, 170, 90), Shadows = true }, true)
	sound(AUDIO.radio, { Name = "Radio", Looped = true, Playing = true, Volume = 0.18, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 4, RollOffMaxDistance = 30, Parent = bulb })
	place("Tricycle", CFrame.new(-36, 0, 27) * CFrame.Angles(0, math.rad(-80), 0), f)

	-- wrecks
	local jeep = place("JeepneyWreck", CFrame.new(78, 0, 34) * CFrame.Angles(0, math.rad(104), 0), f)
	textPanel(jeep, "panel", Vector2.new(8.4, 1.0), "KM 46 - BAYAN - KM 47", { color = Color3.fromRGB(150, 30, 24), font = Font.fromEnum(Enum.Font.Bangers), fade = 0.3 }).CFrame *= CFrame.Angles(0, math.rad(-90), 0)
	place("SedanWreck", CFrame.new(112, 0, -30) * CFrame.Angles(0, math.rad(37), 0), f)

	-- signs and the km post
	local km = place("KmPost", CFrame.new(22, 0, 19) * CFrame.Angles(0, math.rad(180), 0), f)
	textPanel(km, "face", Vector2.new(0.95, 1.3), "KM\n46", { color = Color3.fromRGB(30, 30, 30), font = Font.fromEnum(Enum.Font.GothamBold), fade = 0.1 })
	local s1 = place("RoadSign", CFrame.new(128, 0, 20) * CFrame.Angles(0, math.rad(200), 0), f)
	textPanel(s1, "face", Vector2.new(4.2, 2.2), "GASOLINAHAN\n1 KM  →", { color = Color3.fromRGB(230, 230, 220), font = Font.fromEnum(Enum.Font.GothamBold), fade = 0.25 })
	local s2 = place("RoadSign", CFrame.new(-128, 0, -20) * CFrame.Angles(0, math.rad(20), 0), f)
	textPanel(s2, "face", Vector2.new(4.2, 2.2), "MAG-INGAT\nMADILIM ANG DAAN", { color = Color3.fromRGB(230, 230, 220), font = Font.fromEnum(Enum.Font.GothamBold), fade = 0.25 })
	-- hand-painted warning on the hall's end wall area
	local warn = part({ Name = "PaintedWarning", Size = Vector3.new(12, 3, 0.4), CFrame = CFrame.new(-2, 2.4, -67) , Material = Enum.Material.Concrete, Color = Color3.fromRGB(150, 148, 136), Parent = f })
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 50
	g.Parent = warn
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "BAWAL UMIHI DITO"
	t.TextScaled = true
	t.FontFace = Font.fromEnum(Enum.Font.PermanentMarker)
	t.TextColor3 = Color3.fromRGB(130, 20, 16)
	t.TextTransparency = 0.25
	t.Parent = g
end

-- ---------------------------------------------------------------- poles, wires, street lights
local function streetFurniture(parent: Instance)
	local f = folder("Street", parent)
	local poles = {}
	for i, x in { -165, -120, -75, -30, 15, 60, 105, 150 } do
		local cf = CFrame.new(x, 0, -21) * CFrame.Angles(0, math.rad(i % 2 == 0 and 2 or -3), 0)
		table.insert(poles, place("UtilityPole", cf, f, "Pole" .. i))
	end
	-- sagging wires between poles
	local wires = folder("Wires", f)
	for i = 1, #poles - 1 do
		for w = 1, 3 do
			local a = poles[i]:GetPivot() * CFrame.new(note(poles[i], "w" .. w, Vector3.new(-3.1 + (w - 1) * 3.1, 29.4, 0)))
			local b = poles[i + 1]:GetPivot() * CFrame.new(note(poles[i + 1], "w" .. w, Vector3.new(-3.1 + (w - 1) * 3.1, 29.4, 0)))
			local pa, pb = a.Position, b.Position
			local mid = (pa + pb) / 2 - Vector3.new(0, 2.2 + w * 0.3, 0)
			for _, seg in { { pa, mid }, { mid, pb } } do
				local len = (seg[2] - seg[1]).Magnitude
				part({ Name = "Wire", Size = Vector3.new(0.12, 0.12, len), CFrame = CFrame.lookAt((seg[1] + seg[2]) / 2, seg[2]), Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(18, 18, 18), CanCollide = false, CanQuery = false, CastShadow = false, Parent = wires })
			end
		end
	end
	-- street lights on the spawn side, arms over the road; two dead, two flicker
	for i, x in { -96, -40, 42, 100 } do
		local sl = place("StreetLight", CFrame.new(x, 0, 21), f, "StreetLight" .. i)
		local lamp = anchorAt(sl, "lamp", Vector3.new(0, 24, -7.9), "LampHead", i == 3 and Color3.fromRGB(30, 30, 30) or Color3.fromRGB(255, 150, 60))
		if i ~= 3 then
			light("SpotLight", lamp, { Face = Enum.NormalId.Bottom, Range = 46, Angle = 85, Brightness = 2.2, Color = Color3.fromRGB(255, 160, 80), Shadows = true }, i == 1 or i == 4)
			sound(AUDIO.buzz, { Name = "Buzz", Looped = true, Playing = true, Volume = 0.22, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 4, RollOffMaxDistance = 32, Parent = lamp })
		end
	end
end

-- ---------------------------------------------------------------- balete, shrine, trees, the watcher
local function wilds(parent: Instance)
	local f = folder("Wilds", parent)
	local balete = place("BaleteTree", CFrame.new(-6, 0, -118) * CFrame.Angles(0, 0.4, 0), f)
	local _ = balete
	local shrine = place("RoadsideShrine", CFrame.new(-4, 0, -96) * CFrame.Angles(0, math.rad(180), 0), f)
	local flame = anchorAt(shrine, "flame", Vector3.new(0, 3.1, -1.2), "CandleGlow")
	light("PointLight", flame, { Range = 9, Brightness = 1.3, Color = Color3.fromRGB(255, 150, 70) }, true)
	sound(AUDIO.wind, { Name = "Rustle", Looped = true, Playing = true, Volume = 0.35, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 10, RollOffMaxDistance = 70, Parent = flame })
	-- tree line: palms, banana clumps, dark bushes, a ring at the edge of the bounds
	local trees = folder("Trees", f)
	local rnd = Random.new(1993)
	local kinds = { "CoconutA", "CoconutB", "BananaClump", "BananaClump" }
	local function clear(x: number, z: number): boolean
		if math.abs(z) < 26 then
			return false -- road
		end
		if x > -10 and x < 95 and z > -82 and z < -14 then
			return false -- hall and its lot
		end
		if x > -95 and x < -15 and z > -75 and z < -12 then
			return false -- canopy
		end
		if x > -75 and x < -25 and z > 18 and z < 60 then
			return false -- store
		end
		if math.abs(x) < 25 and z > 15 and z < 45 then
			return false -- spawn
		end
		return true
	end
	local count = 0
	for _ = 1, 400 do
		if count >= 90 then
			break
		end
		local x, z = rnd:NextNumber(-HALF + 6, HALF - 6), rnd:NextNumber(-HALF + 6, HALF - 6)
		local edge = math.max(math.abs(x), math.abs(z)) > HALF - 60
		if clear(x, z) and (edge or rnd:NextNumber() < 0.3) then
			count += 1
			local k = kinds[rnd:NextInteger(1, #kinds)]
			local m = place(k, CFrame.new(x, -0.3, z) * CFrame.Angles(0, rnd:NextNumber(0, 6.28), 0), trees)
			if k ~= "BananaClump" then
				m:ScaleTo(rnd:NextNumber(0.85, 1.2))
			end
		end
	end
	-- bushes (parts) to hide the bounds
	local bush = folder("Bushes", f)
	for i = 1, 70 do
		local a = i / 70 * math.pi * 2
		local d = HALF - rnd:NextNumber(4, 16)
		local x, z = math.cos(a) * d, math.sin(a) * d
		x, z = math.clamp(x, -HALF + 4, HALF - 4), math.clamp(z, -HALF + 4, HALF - 4)
		if math.abs(z) > 20 then
			part({ Name = "Bush", Shape = Enum.PartType.Ball, Size = Vector3.one * rnd:NextNumber(9, 16), CFrame = CFrame.new(x, 1, z), Material = Enum.Material.Grass, Color = Color3.fromRGB(30, 40, 26), Parent = bush })
		end
	end
	-- spots where the watcher may stand, near the trees
	local spots = folder("WatchSpots", f)
	for _, p in { Vector3.new(-140, 0, -140), Vector3.new(-30, 0, -150), Vector3.new(70, 0, -140), Vector3.new(150, 0, -90), Vector3.new(160, 0, 80), Vector3.new(60, 0, 150), Vector3.new(-70, 0, 150), Vector3.new(-160, 0, 70), Vector3.new(14, 0, -112) } do
		local sp = part({ Name = "Spot", Size = Vector3.new(2, 1, 2), CFrame = CFrame.new(p), Transparency = 1, CanCollide = false, CanQuery = false, Parent = spots })
		CollectionService:AddTag(sp, "LobbyWatchSpot")
	end
	-- the watcher template goes to ReplicatedStorage (never in the world on the server)
	local shared = folder("LobbyShared", ReplicatedStorage)
	local old = shared:FindFirstChild("Watcher")
	if old then
		old:Destroy()
	end
	local w = place("Watcher", CFrame.new(), shared, "Watcher")
	w:ScaleTo(1.12)
end

-- ---------------------------------------------------------------- lighting + ambience
local function atmosphere()
	for _, c in Lighting:GetChildren() do
		if c.Name:sub(1, 6) == "Lobby_" then
			c:Destroy()
		end
	end
	Lighting.ClockTime = 0.8
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(40, 42, 52)
	Lighting.OutdoorAmbient = Color3.fromRGB(105, 112, 138)
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.GlobalShadows = true
	Lighting.ExposureCompensation = 0.25
	Lighting.FogEnd = 100000
	local atm = Instance.new("Atmosphere")
	atm.Name = "Lobby_Atmosphere"
	atm.Density = 0.33
	atm.Offset = 0.05
	atm.Color = Color3.fromRGB(78, 86, 98)
	atm.Decay = Color3.fromRGB(44, 48, 58)
	atm.Glare = 0
	atm.Haze = 1.6
	atm.Parent = Lighting
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "Lobby_Grade"
	cc.Saturation = -0.3
	cc.Contrast = 0.14
	cc.Brightness = 0.02
	cc.TintColor = Color3.fromRGB(222, 232, 215)
	cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "Lobby_Bloom"
	bloom.Intensity = 0.6
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
	local sky = Lighting:FindFirstChildWhichIsA("Sky")
	if not sky then
		sky = Instance.new("Sky")
		sky.Name = "Lobby_Sky"
		sky.Parent = Lighting
	end
	sky.StarCount = 600
	sky.MoonAngularSize = 9
	sky.CelestialBodiesShown = true
end

local function audio()
	local old = SoundService:FindFirstChild("LobbyAudio")
	if old then
		old:Destroy()
	end
	local a = Instance.new("Folder")
	a.Name = "LobbyAudio"
	local amb = folder("Ambient", a)
	sound(AUDIO.crickets, { Name = "Crickets", Looped = true, Playing = true, Volume = 0.32, Parent = amb })
	sound(AUDIO.wind, { Name = "Wind", Looped = true, Playing = true, Volume = 0.22, Parent = amb })
	sound(AUDIO.drone, { Name = "Drone", Looped = true, Playing = true, Volume = 0.1, PlaybackSpeed = 0.92, Parent = amb })
	sound(AUDIO.highway, { Name = "FarRoad", Looped = true, Playing = true, Volume = 0.1, Parent = amb })
	local one = folder("OneShots", a)
	local function shot(name: string, id: number, vol: number)
		sound(id, { Name = name, Volume = vol, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 10, RollOffMaxDistance = 320, Parent = one })
	end
	shot("DogBark", AUDIO.dog, 0.8)
	shot("Motorcycle", AUDIO.moto, 0.6)
	shot("Knock", AUDIO.knock, 0.5)
	shot("Whisper", AUDIO.whisper, 0.45)
	shot("Stinger", AUDIO.stinger, 0.25)
	shot("Static", AUDIO.radioVoice, 0.3)
	a.Parent = SoundService
end

-- ---------------------------------------------------------------- entry point
function B.build()
	assert(game.PlaceId ~= GAMEPLAY_PLACE_ID, "This is the gas station place. Build the lobby in the lobby place only.")
	assert(not workspace:FindFirstChild("ConvenienceStore"), "This place has the gas station map. Build the lobby in its own place.")
	table.clear(missing)
	local old = workspace:FindFirstChild("GASOLINAHAN_Lobby")
	if old then
		old:Destroy()
	end
	-- the empty-place template's own baseplate and spawn (not part of any gameplay)
	for _, n in { "Baseplate", "SpawnLocation" } do
		local t = workspace:FindFirstChild(n)
		if t and t:IsA("BasePart") and #t:GetChildren() <= 2 then
			t:Destroy()
		end
	end
	root = Instance.new("Folder")
	root.Name = "GASOLINAHAN_Lobby"
	root.Parent = workspace
	ground()
	task.wait()
	road(root)
	bounds(root)
	spawnArea(root)
	task.wait()
	matchmaking(root)
	task.wait()
	roadside(root)
	streetFurniture(root)
	task.wait()
	wilds(root)
	atmosphere()
	audio()
	local list = {}
	for k in missing do
		table.insert(list, k)
	end
	table.sort(list)
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return { parts = n, missingAssets = list }
end

return B
