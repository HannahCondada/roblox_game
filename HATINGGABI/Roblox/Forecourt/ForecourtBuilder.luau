-- JATOT - forecourt builder (ServerStorage.HG_Tools.ForecourtBuilder)
-- Edit-time tool. Builds the single central pump island with two pump stations (one per side) in Workspace.FuelPumps.
-- Each station has all three grades (Unleaded, Premium, Regular): three nozzles, three hoses, one display.
--   require(game.ServerStorage.HG_Tools.ForecourtBuilder).build()
-- Safe to run again: it rebuilds its own models only. The first run moves the two old HATINGGABI islands and
-- pumps to ServerStorage.OldForecourt_Backup (nothing is deleted).
--
-- Layout (studs, lot surface y = 0.2):
--   island   x -3.5..3.5, z -47.5..-30.5 (rounded ends), top y = 0.8, under the existing canopy (0, -40)
--   pumps    Pump_1 west side at z -39, facing -X (lane x = -7.2 park, -12.5 pass)
--            Pump_2 east side at z -39, facing +X (lane x = +7.2 park, +12.5 pass)
--   Canopy columns at x = +-18 are untouched; both lanes run between the island and the columns.
-- Pump model contract (read by ForecourtSystems.PumpStation):
--   attributes PumpIndex, Side ("W"/"E"), J_ParkCF (bike pivot when parked), tag "J_FuelPump"
--   Body (BasePart): PromptAnchor + HoseOut_<fuel> attachments, Hose_<fuel> beams
--   Nozzle_<fuel> (Model, PrimaryPart Handle with Grip + HoseEnd attachments), J_HolsterCF attribute
--   Screen.Display (SurfaceGui: Title, State, Main, Meter), StatusLamp (with PointLight)

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FuelTypes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FuelTypes"))

local Builder = {}

local LOT_Y = 0.2
local TOP_Y = 0.8
local PUMP_Z = -39
local ISLAND_S, ISLAND_N = -44, -34 -- straight part; the rounded ends add 3.5 each way
local ISLAND_LEN = ISLAND_N - ISLAND_S
local ISLAND_MID = (ISLAND_N + ISLAND_S) / 2
local STAND_Z = -32
local PUMP_X = 0.95
local PARK_X = 7.2
local GRADE_X = { Unleaded = 1.15, Premium = 0, Regular = -1.15 } -- reads left to right from the lane

local C = {
	concrete = Color3.fromRGB(146, 144, 136),
	concreteTop = Color3.fromRGB(160, 158, 150),
	yellow = Color3.fromRGB(232, 186, 62),
	black = Color3.fromRGB(26, 26, 28),
	teal = Color3.fromRGB(22, 98, 100),
	tealDark = Color3.fromRGB(30, 54, 56),
	body = Color3.fromRGB(204, 199, 184),
	metal = Color3.fromRGB(108, 110, 114),
	hose = Color3.fromRGB(24, 24, 26),
	glass = Color3.fromRGB(10, 16, 14),
}

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, parent: Instance, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function decor(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

local function surfaceText(p: BasePart, text: string, color: Color3, font: Enum.Font, ppsu: number?): TextLabel
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppsu or 80
	g.LightInfluence = 0.6
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = font
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color
	t.Parent = g
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.Parent = t
	return t
end

local VERTICAL = CFrame.Angles(0, 0, math.rad(90)) -- turns a cylinder's X axis upright

-- ---------------------------------------------------------------- island
local function buildIsland(parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "ForecourtIsland"
	local h = TOP_Y - LOT_Y
	local midY = LOT_Y + h / 2
	local base = part("Curb", Vector3.new(7, h, ISLAND_LEN), CFrame.new(0, midY, ISLAND_MID), C.concrete, Enum.Material.Concrete, m)
	part("NoseS", Vector3.new(h, 7, 7), CFrame.new(0, midY, ISLAND_S) * VERTICAL, C.concrete, Enum.Material.Concrete, m, Enum.PartType.Cylinder)
	part("NoseN", Vector3.new(h, 7, 7), CFrame.new(0, midY, ISLAND_N) * VERTICAL, C.concrete, Enum.Material.Concrete, m, Enum.PartType.Cylinder)
	local top = part("TopPaint", Vector3.new(6.3, 0.04, ISLAND_LEN - 0.6), CFrame.new(0, TOP_Y + 0.02, ISLAND_MID), C.concreteTop, Enum.Material.Concrete, m)
	decor(top)
	for _, x in { -3.38, 3.38 } do
		local s = part("CautionEdge", Vector3.new(0.24, 0.05, ISLAND_LEN), CFrame.new(x, TOP_Y + 0.025, ISLAND_MID), C.yellow, Enum.Material.SmoothPlastic, m)
		decor(s)
	end
	-- bollards protect the island ends
	local bollards = {
		Vector3.new(-2.3, 0, ISLAND_S - 1.9), Vector3.new(2.3, 0, ISLAND_S - 1.9), Vector3.new(0, 0, ISLAND_S - 3.1),
		Vector3.new(-2.4, 0, STAND_Z - 1.4), Vector3.new(2.4, 0, STAND_Z - 1.4),
	}
	for _, b in bollards do
		part("Bollard", Vector3.new(3, 0.7, 0.7), CFrame.new(b.X, TOP_Y + 1.5, b.Z) * VERTICAL, C.yellow, Enum.Material.SmoothPlastic, m, Enum.PartType.Cylinder)
		local band = part("BollardBand", Vector3.new(0.32, 0.74, 0.74), CFrame.new(b.X, TOP_Y + 2.3, b.Z) * VERTICAL, C.black, Enum.Material.SmoothPlastic, m, Enum.PartType.Cylinder)
		decor(band)
	end
	-- attendant stand (the logbook / ledger sits on top of it)
	local stand = part("AttendantStand", Vector3.new(1.8, 2.5, 1.0), CFrame.new(0, TOP_Y + 1.25, STAND_Z), C.tealDark, Enum.Material.Metal, m)
	local lip = part("AttendantStandTop", Vector3.new(2.0, 0.12, 1.2), CFrame.new(0, TOP_Y + 2.56, STAND_Z), C.metal, Enum.Material.Metal, m)
	decor(lip)
	local sign = part("AttendantSign", Vector3.new(1.6, 0.5, 0.04), CFrame.new(0, TOP_Y + 1.9, STAND_Z - 0.52) * CFrame.Angles(0, math.pi, 0), C.yellow, Enum.Material.SmoothPlastic, m)
	decor(sign)
	surfaceText(sign, "BANTAY · ATTENDANT", C.black, Enum.Font.GothamBold)
	local _ = stand
	-- oil stains where bikes and cars stop
	for _, s in { Vector3.new(-6.8, 0, -39.6), Vector3.new(7.1, 0, -38.4) } do
		local st = part("OilStain", Vector3.new(3.2, 0.02, 2.2), CFrame.new(s.X, LOT_Y + 0.012, s.Z) * CFrame.Angles(0, math.rad(math.random(-25, 25)), 0), C.black, Enum.Material.SmoothPlastic, m)
		st.Transparency = 0.45
		decor(st)
	end
	m.PrimaryPart = base
	m.Parent = parent
	return m
end

-- ---------------------------------------------------------------- nozzle
local function buildNozzle(fuel: string, cf: CFrame, parent: Instance): Model
	local def = FuelTypes.def[fuel]
	local m = Instance.new("Model")
	m.Name = "Nozzle_" .. fuel
	local handle = part("Handle", Vector3.new(0.3, 0.42, 0.9), cf, C.metal, Enum.Material.Metal, m)
	local pieces = {
		part("Boot", Vector3.new(0.38, 0.5, 0.42), cf * CFrame.new(0, 0.02, -0.55), def.color, Enum.Material.SmoothPlastic, m),
		part("Spout", Vector3.new(0.8, 0.14, 0.14), cf * CFrame.new(0, 0.05, -1.05) * CFrame.Angles(0, math.rad(90), 0), C.metal, Enum.Material.Metal, m, Enum.PartType.Cylinder),
		part("Lever", Vector3.new(0.08, 0.07, 0.55), cf * CFrame.new(0, -0.27, 0.05), C.black, Enum.Material.Metal, m),
		part("Collar", Vector3.new(0.3, 0.24, 0.24), cf * CFrame.new(0, 0, 0.55) * CFrame.Angles(0, math.rad(90), 0), C.hose, Enum.Material.Rubber, m, Enum.PartType.Cylinder),
	}
	for _, p in { handle, table.unpack(pieces) } do
		decor(p)
		p.Massless = true
	end
	for _, p in pieces do
		p.Anchored = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
	end
	local grip = Instance.new("Attachment")
	grip.Name = "Grip"
	grip.Position = Vector3.new(0, -0.05, 0.1)
	grip.Parent = handle
	local hoseEnd = Instance.new("Attachment")
	hoseEnd.Name = "HoseEnd"
	hoseEnd.Position = Vector3.new(0, 0, 0.7)
	hoseEnd.Parent = handle
	m.PrimaryPart = handle
	m:SetAttribute("Fuel", fuel)
	m:SetAttribute("J_HolsterCF", cf)
	m.Parent = parent
	return m
end

-- ---------------------------------------------------------------- pump
local function buildPump(index: number, side: string, z: number, parent: Instance): Model
	local dir = side == "W" and Vector3.new(-1, 0, 0) or Vector3.new(1, 0, 0)
	local pos = Vector3.new(side == "W" and -PUMP_X or PUMP_X, TOP_Y, z)
	local cf = CFrame.lookAt(pos, pos + dir) -- local -Z faces the lane
	local m = Instance.new("Model")
	m.Name = "Pump_" .. index

	local base = part("Base", Vector3.new(3.9, 0.35, 1.8), cf * CFrame.new(0, 0.175, 0), Color3.fromRGB(58, 60, 62), Enum.Material.Metal, m)
	local body = part("Body", Vector3.new(3.5, 4.6, 1.5), cf * CFrame.new(0, 2.65, 0.1), C.body, Enum.Material.SmoothPlastic, m)
	part("Kick", Vector3.new(3.54, 0.8, 1.54), cf * CFrame.new(0, 0.75, 0.1), C.tealDark, Enum.Material.Metal, m)
	local header = part("Header", Vector3.new(3.7, 1.1, 1.7), cf * CFrame.new(0, 5.5, 0.1), C.teal, Enum.Material.SmoothPlastic, m)
	part("Stripe", Vector3.new(3.72, 0.18, 1.72), cf * CFrame.new(0, 4.92, 0.1), C.yellow, Enum.Material.SmoothPlastic, m)
	surfaceText(header, "JATOT   " .. index, Color3.fromRGB(246, 210, 96), Enum.Font.GothamBlack, 60)

	-- display
	part("Bezel", Vector3.new(2.8, 1.55, 0.12), cf * CFrame.new(0, 4.05, -0.7), C.black, Enum.Material.SmoothPlastic, m)
	local screen = part("Screen", Vector3.new(2.6, 1.35, 0.04), cf * CFrame.new(0, 4.05, -0.77), C.glass, Enum.Material.SmoothPlastic, m)
	decor(screen)
	local g = Instance.new("SurfaceGui")
	g.Name = "Display"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 100
	g.LightInfluence = 0
	g.Brightness = 1.3
	g.Parent = screen
	local function label(name: string, pos: UDim2, size: UDim2, color: Color3, font: Enum.Font, align: Enum.TextXAlignment?): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Position = pos
		t.Size = size
		t.Font = font
		t.TextScaled = true
		t.TextColor3 = color
		t.TextXAlignment = align or Enum.TextXAlignment.Left
		t.Text = ""
		t.Parent = g
		return t
	end
	label("Title", UDim2.fromScale(0.04, 0.04), UDim2.fromScale(0.4, 0.2), Color3.fromRGB(200, 210, 200), Enum.Font.Code).Text = "PUMP " .. index
	label("State", UDim2.fromScale(0.44, 0.06), UDim2.fromScale(0.52, 0.16), FuelTypes.StateColor.Available, Enum.Font.GothamBold, Enum.TextXAlignment.Right).Text = FuelTypes.StateLabel.Available
	label("Main", UDim2.fromScale(0.04, 0.3), UDim2.fromScale(0.92, 0.3), Color3.fromRGB(235, 235, 225), Enum.Font.GothamBold, Enum.TextXAlignment.Center).Text = "—"
	label("Meter", UDim2.fromScale(0.04, 0.66), UDim2.fromScale(0.92, 0.28), Color3.fromRGB(255, 180, 70), Enum.Font.Code, Enum.TextXAlignment.Center).Text = "₱ 0.00    0.000 L"

	-- grades: plate, holster, nozzle, hose
	for _, fuel in FuelTypes.list do
		local def = FuelTypes.def[fuel]
		local x = GRADE_X[fuel]
		local plate = part("Grade_" .. fuel, Vector3.new(0.95, 0.42, 0.06), cf * CFrame.new(x, 3.0, -0.69), def.color, Enum.Material.SmoothPlastic, m)
		decor(plate)
		surfaceText(plate, string.format("%s\n₱%.2f", def.label, def.price), def.textColor, Enum.Font.GothamBold, 120)
		local holster = part("Holster_" .. fuel, Vector3.new(0.8, 1.25, 0.12), cf * CFrame.new(x, 2.15, -0.7), Color3.fromRGB(34, 34, 36), Enum.Material.Metal, m)
		decor(holster)
		local nozzleCF = cf * CFrame.new(x, 2.25, -1.05) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(25), 0, 0)
		local nozzle = buildNozzle(fuel, nozzleCF, m)
		local grommet = part("Grommet_" .. fuel, Vector3.new(0.12, 0.34, 0.34), cf * CFrame.new(x, 1.15, -0.68) * CFrame.Angles(0, math.rad(90), 0), C.black, Enum.Material.Rubber, m, Enum.PartType.Cylinder)
		decor(grommet)
		local out = Instance.new("Attachment")
		out.Name = "HoseOut_" .. fuel
		out.WorldCFrame = cf * CFrame.new(x, 1.15, -0.75)
		out.Parent = body
		out.WorldCFrame = cf * CFrame.new(x, 1.15, -0.75)
		local beam = Instance.new("Beam")
		beam.Name = "Hose_" .. fuel
		beam.Attachment0 = out
		beam.Attachment1 = (nozzle.PrimaryPart :: BasePart):FindFirstChild("HoseEnd") :: Attachment
		beam.Color = ColorSequence.new(C.hose)
		beam.Width0 = 0.2
		beam.Width1 = 0.2
		beam.Segments = 18
		beam.FaceCamera = true
		beam.LightInfluence = 1
		beam.Transparency = NumberSequence.new(0)
		beam.Texture = ""
		beam.CurveSize0 = 0.5
		beam.CurveSize1 = -0.5
		beam:SetAttribute("Fuel", fuel)
		beam.Parent = body
		CollectionService:AddTag(beam, "J_Hose")
	end

	-- status lamp on top
	local lamp = part("StatusLamp", Vector3.new(3.0, 0.16, 0.22), cf * CFrame.new(0, 6.13, -0.6), FuelTypes.StateColor.Available, Enum.Material.Neon, m)
	decor(lamp)
	local light = Instance.new("PointLight")
	light.Range = 8
	light.Brightness = 0.6
	light.Shadows = false
	light.Color = FuelTypes.StateColor.Available
	light.Parent = lamp

	local anchor = Instance.new("Attachment")
	anchor.Name = "PromptAnchor"
	anchor.Parent = body
	anchor.WorldPosition = (cf * CFrame.new(0, 2.7, -1.0)).Position

	m.PrimaryPart = base
	m:SetAttribute("PumpIndex", index)
	m:SetAttribute("Side", side)
	local parkPos = Vector3.new(side == "W" and -PARK_X or PARK_X, LOT_Y, z - 0.35)
	m:SetAttribute("J_ParkCF", CFrame.lookAt(parkPos, parkPos + Vector3.new(0, 0, 1)))
	m:SetAttribute("PumpState", FuelTypes.State.Available)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "J_FuelPump")
	local _ = body
	m.Parent = parent
	return m
end

-- ---------------------------------------------------------------- run
function Builder.build(): string
	local log = {}
	local fp = workspace:FindFirstChild("FuelPumps")
	if not fp then
		fp = Instance.new("Folder")
		fp.Name = "FuelPumps"
		fp.Parent = workspace
	end
	-- back up the old HATINGGABI islands and pumps (first run only)
	local backup = ServerStorage:FindFirstChild("OldForecourt_Backup")
	for _, c in fp:GetChildren() do
		if c.Name == "PumpIsland" or c.Name == "FuelPump" then
			if not backup then
				backup = Instance.new("Folder")
				backup.Name = "OldForecourt_Backup"
				backup.Parent = ServerStorage
			end
			c.Parent = backup
			table.insert(log, "backed up " .. c.Name)
		elseif c.Name == "ForecourtIsland" or string.match(c.Name, "^Pump_%d$") then
			c:Destroy()
		end
	end
	buildIsland(fp)
	buildPump(1, "W", PUMP_Z, fp)
	buildPump(2, "E", PUMP_Z, fp)
	table.insert(log, "built island + 2 pump stations")

	-- anchors that sat on the old islands
	local anchors = workspace:FindFirstChild("JATOT") and workspace.JATOT:FindFirstChild("Station")
	local function move(name: string, pos: Vector3)
		local a = anchors and anchors:FindFirstChild(name, true)
		if a and a:IsA("BasePart") then
			a.CFrame = CFrame.new(pos) * a.CFrame.Rotation
			table.insert(log, "moved " .. name)
		end
	end
	move("J_Clue_Ledger", Vector3.new(0, TOP_Y + 2.62, STAND_Z)) -- on the attendant stand
	move("J_Flash_Pump2", Vector3.new(-5, 2.2, -39)) -- in front of the west pump (name kept: Chapter 1 reads it)
	move("J_Miguel_Greet", Vector3.new(0, 2.2, -56.8)) -- just south of the island

	-- the sand bucket that stood in the east exit lane
	local deco = workspace:FindFirstChild("Decorations")
	if deco then
		for _, d in deco:GetChildren() do
			if d.Name == "SandBucket" and d:IsA("Model") then
				local p = d:GetPivot().Position
				if (Vector3.new(p.X, 0, p.Z) - Vector3.new(21, 0, -47)).Magnitude < 2 then
					d:PivotTo(CFrame.new(18, p.Y, -48.6) * d:GetPivot().Rotation)
					table.insert(log, "moved SandBucket out of the east exit lane")
				end
			end
		end
	end
	return table.concat(log, "\n")
end

return Builder
