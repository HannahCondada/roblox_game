-- JATOT R7 - surroundings retrofit (edit-time only). (ServerStorage.HG_Tools.SurroundingsRetrofit)
--
--   require(game.ServerStorage.HG_Tools.SurroundingsRetrofit).build()    -- (re)build, safe to run again
--   require(game.ServerStorage.HG_Tools.SurroundingsRetrofit).remove()   -- undo everything R7 did
--
-- Rules (docs/redesign/ART_DIRECTION.md §5): nothing that exists is changed except the rough HATINGGABI tricycle,
-- which moves to ServerStorage.R7_Backup (its Interact attribute moves to the new one, so "Suriin" still works).
-- Everything new is in Workspace.R7_Surroundings, plus the new tricycle in Workspace.Vehicles (attribute R7 = true).
-- Templates come from ServerStorage.JATOT_Surroundings (RetrofitImporter, category "Surroundings").
--  * Three service poles with tangled coils of drop wire: by the west and east entrances and by the store's east
--    corner. Spans are Beams: road poles -> entrance poles -> the store pole (over the forecourt), and drops from the
--    store pole to the store roof and from the east pole to the kerosene booth. Hand-painted BAWAL UMIHI DITO sign.
--  * A kerosene side booth on the east edge of the lot (GAAS / KEROSENE board, a lit tube on the station switch).
--  * A parked jeepney on the west side (route board, side name, tail line) and a tricycle by the store's west corner.
--  * A pista tarp on bamboo poles near the east entrance, facing the station; the kapitan's face is scratched off.
--  * Two transformer hums (the road transformer and the store pole).
--  * Tags for WrongnessClient: J_WrongLight (lights that may go out while nobody looks), J_WrongPoster (the
--    missing-person poster), J_WrongPuddle (puddles out in the open). Nothing here runs at play time.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage.Modules.Config)

local S = Config.STUDS_PER_M
local FOLDER = "R7_Surroundings"
local rgb = Color3.fromRGB

local P = {
	Charcoal = rgb(22, 22, 20),
	Soot = rgb(38, 36, 33),
	Cream = rgb(214, 204, 178),
	Mustard = rgb(201, 156, 52),
	Oxide = rgb(142, 46, 36),
	Petrol = rgb(44, 70, 92),
	Ink = rgb(34, 28, 22),
	Wire = rgb(14, 14, 14),
	TubeLight = rgb(225, 240, 212),
	TarpWhite = rgb(232, 228, 214),
}

local FONT = {
	Brand = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Heavy),
	Stencil = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
	Hand = Font.new("rbxasset://fonts/families/PermanentMarker.json"),
	Script = Font.new("rbxasset://fonts/families/DenkOne.json"),
}

-- world layout (studs). Station: store 0,7,10 (front at z = -8); canopy 0,-40; lot x -110..110, z -97..75;
-- highway at z = -120; driveways x -61..-29 and 29..61 at z = -102.
local PLACE = {
	Jeepney = CFrame.new(-88, 0, -60) * CFrame.Angles(0, math.rad(-7), 0),
	Tricycle = CFrame.new(-33, 0, -17) * CFrame.Angles(0, math.rad(28), 0),
	KeroseneBooth = CFrame.new(100, 0, -64) * CFrame.Angles(0, math.rad(90), 0), -- faces west, toward the canopy
	TarpFrame = CFrame.new(84, 0, -93) * CFrame.Angles(0, math.rad(180 - 18), 0), -- faces the station
}
local POLES = {
	West = Vector3.new(-68, 0, -92),
	East = Vector3.new(70, 0, -92),
	Store = Vector3.new(30, 0, -4),
}
local ROAD_POLES = { West = Vector3.new(-90, 0, -142), East = Vector3.new(90, 0, -142) } -- existing poles
-- the store's east roof edge, where the drops are tied (the store mesh is 14 studs high, east wall at x = 21.5)
local STORE_TIES = {
	Vector3.new(21.2, 13.3, -5.5),
	Vector3.new(21.2, 13.1, -2.0),
	Vector3.new(20.8, 12.7, 3.5),
	Vector3.new(21.2, 13.4, 1.0),
}
local WRONG_LIGHTS = { "CROutside", "SariBulb", "HouseWindow" } -- Map.Lights parts; plus the two entrance streetlights

local Surroundings = {}

-- ---------------------------------------------------------------- helpers
local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local i = Instance.new(class)
	for k, v in props do
		(i :: any)[k] = v
	end
	if parent then
		i.Parent = parent
	end
	return i
end

local function deco(props: { [string]: any }, parent: Instance): Part
	local base = {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	}
	for k, v in props do
		base[k] = v
	end
	return new("Part", base, parent)
end

local function label(parent: Instance, text: string, props: { [string]: any }): TextLabel
	local t = new("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextScaled = true,
		RichText = true,
		FontFace = FONT.Stencil,
		TextColor3 = P.Ink,
	}, parent)
	for k, v in props do
		(t :: any)[k] = v
	end
	return t
end

local function box(parent: Instance, props: { [string]: any }): Frame
	local f = new("Frame", { BorderSizePixel = 0 }, parent)
	for k, v in props do
		(f :: any)[k] = v
	end
	return f
end

-- a thin board at a template note, facing `look` (pivot-local yaw, degrees) with a SurfaceGui on its Front face
local function board(parent: Instance, name: string, cf: CFrame, note: Vector3, size: Vector3, yaw: number?, color: Color3?, ppu: number?)
	local p = deco({
		Name = name,
		Size = Vector3.new(size.X, size.Y, 0.05),
		CFrame = cf * CFrame.new(note) * CFrame.Angles(0, math.rad(yaw or 0), 0) * CFrame.new(0, 0, -0.03),
		Color = color or P.Cream,
		Transparency = color and 0 or 1,
	}, parent)
	local gui = new("SurfaceGui", {
		Name = "Gui",
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = ppu or 60,
		LightInfluence = 1,
		ClipsDescendants = true,
	}, p)
	return p, gui
end

local function note(m: Model, name: string): Vector3
	return m:GetAttribute("N_" .. name) :: Vector3
end

local function place(templateName: string, cf: CFrame, parent: Instance): Model
	local t = assert(ServerStorage:FindFirstChild("JATOT_Surroundings"), "run RetrofitImporter first"):FindFirstChild(templateName)
	assert(t, "template " .. templateName .. " missing")
	local m = t:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			if string.find(d.Name, "Glow") then
				d.Material = Enum.Material.Neon
				d.Color = P.TubeLight
				d.CastShadow = false
			elseif string.find(d.Name, "Glass") then
				d.Material = Enum.Material.Glass
				d.Color = rgb(30, 40, 40)
				d.Transparency = 0.45
				d.CastShadow = false
			end
		end
	end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

local function sound(name: string, parent: Instance, props: { [string]: any })
	local id = Config.sound(name)
	if id == "" then
		return
	end
	local s = new("Sound", {
		Name = name,
		SoundId = id,
		Looped = true,
		Playing = true,
		RollOffMode = Enum.RollOffMode.InverseTapered,
	}, parent)
	for k, v in props do
		(s :: any)[k] = v
	end
end

-- ---------------------------------------------------------------- wires
-- One sagging cable between two world points: a Beam between two attachments whose X axes point down, so the
-- bezier control points sit below both ends. A sag of d studs at mid-span needs curve sizes of d / 0.75.
local function wire(anchor: BasePart, a: Vector3, b: Vector3, sag: number, width: number?)
	local function att(p: Vector3): Attachment
		local at = new("Attachment", { Name = "W" }, anchor)
		at.WorldCFrame = CFrame.fromMatrix(p, Vector3.new(0, -1, 0), Vector3.new(1, 0, 0))
		return at
	end
	local a0, a1 = att(a), att(b)
	local c = sag / 0.75
	new("Beam", {
		Name = "Wire",
		Attachment0 = a0,
		Attachment1 = a1,
		CurveSize0 = c,
		CurveSize1 = -c,
		Width0 = width or 0.09,
		Width1 = width or 0.09,
		FaceCamera = true,
		Segments = math.clamp(math.floor((a - b).Magnitude / 2), 8, 40),
		Color = ColorSequence.new(P.Wire),
		LightInfluence = 1,
		LightEmission = 0,
		Transparency = NumberSequence.new(0),
		Texture = "",
	}, anchor)
end

local function arms(m: Model): { Vector3 }
	local cf = m:GetPivot()
	return { cf * note(m, "arm_l"), cf * note(m, "arm_m"), cf * note(m, "arm_r") }
end

-- crossarm tie points of an existing HATINGGABI road pole (mesh: crossarm along its X at about 8.42 m)
local function roadArms(pole: Instance): { Vector3 }
	local cf = (pole :: any):GetPivot() :: CFrame
	local bottom = cf.Position.Y - 29.7 / 2
	local y = bottom + 8.55 * S
	local base = Vector3.new(cf.Position.X, y, cf.Position.Z) - cf.LookVector * 0.15 * S
	local r = cf.RightVector * 1.1 * S
	return { base - r, base - cf.RightVector * 0.4 * S, base + r }
end

-- connect two sets of tie points; flips one side if the crossarms point opposite ways, so the cables don't cross
local function span(anchor: BasePart, A: { Vector3 }, B: { Vector3 }, sag: number, count: number?)
	local da, db = A[#A] - A[1], B[#B] - B[1]
	if da:Dot(db) < 0 then
		B = { B[3], B[2], B[1] }
	end
	local idx = (count == 2) and { 1, 3 } or { 1, 2, 3 }
	for _, i in idx do
		wire(anchor, A[i], B[i], sag + (i - 2) * 0.25)
	end
end

local function findRoadPole(at: Vector3): Instance?
	local best, bestD = nil, 12
	for _, p in workspace.Environment.Poles:GetChildren() do
		local d = (p:GetPivot().Position - at) * Vector3.new(1, 0, 1)
		if d.Magnitude < bestD then
			best, bestD = p, d.Magnitude
		end
	end
	return best
end

-- ---------------------------------------------------------------- signs
local function poleSign(parent: Instance, pole: Model)
	local sz = pole:GetAttribute("N_sign_size") :: Vector3
	local _, gui = board(parent, "UmihiSign", pole:GetPivot(), note(pole, "sign"), Vector3.new(sz.X * 2.2, sz.Y, 0), 0, nil, 80)
	label(gui, "BAWAL\nUMIHI\nDITO", { Size = UDim2.fromScale(1, 0.78), FontFace = FONT.Hand, TextColor3 = rgb(196, 196, 186), LineHeight = 0.85 })
	label(gui, "multa ₱500", { Position = UDim2.fromScale(0, 0.78), Size = UDim2.fromScale(1, 0.2), FontFace = FONT.Hand, TextColor3 = rgb(160, 60, 48) })
end

local function boothSign(parent: Instance, booth: Model)
	local sz = booth:GetAttribute("N_sign_size") :: Vector3
	local _, gui = board(parent, "GaasSign", booth:GetPivot(), note(booth, "sign"), sz, 0, P.Cream, 70)
	box(gui, { Size = UDim2.fromScale(0.03, 1), BackgroundColor3 = P.Oxide })
	box(gui, { Position = UDim2.fromScale(0.97, 0), Size = UDim2.fromScale(0.03, 1), BackgroundColor3 = P.Oxide })
	label(gui, "GAAS", { Position = UDim2.fromScale(0.05, 0.04), Size = UDim2.fromScale(0.34, 0.92), FontFace = FONT.Brand, TextColor3 = P.Oxide })
	label(gui, "· KEROSENE ·", { Position = UDim2.fromScale(0.38, 0.1), Size = UDim2.fromScale(0.36, 0.5), TextColor3 = P.Petrol })
	label(gui, "may tingi · ₱38/bote", { Position = UDim2.fromScale(0.38, 0.58), Size = UDim2.fromScale(0.36, 0.34), FontFace = FONT.Hand, TextColor3 = P.Ink })
	label(gui, "SARADO\nNA PO", { Position = UDim2.fromScale(0.76, 0.06), Size = UDim2.fromScale(0.19, 0.88), FontFace = FONT.Hand, TextColor3 = P.Oxide, LineHeight = 0.85 })
end

local function jeepSigns(parent: Instance, jeep: Model)
	local cf = jeep:GetPivot()
	local rs = jeep:GetAttribute("N_route_size") :: Vector3
	local _, g = board(parent, "RouteBoard", cf, note(jeep, "route"), rs, 0, P.Cream, 80)
	label(g, "BAYAN · PALENGKE · SAN ISIDRO", { Size = UDim2.fromScale(1, 1), FontFace = FONT.Stencil, TextColor3 = P.Oxide })
	local ss = jeep:GetAttribute("N_side_size") :: Vector3
	for _, side in { { "side_r", 90 }, { "side_l", -90 } } do
		local _, sg = board(parent, "SideName", cf, note(jeep, side[1]), ss, side[2], nil, 60)
		label(sg, "Mahal ko si Inay", { Size = UDim2.fromScale(1, 1), FontFace = FONT.Script, TextColor3 = P.Petrol, TextStrokeTransparency = 0.4, TextStrokeColor3 = P.Cream })
	end
	local _, tg = board(parent, "TailLine", cf, note(jeep, "tail"), Vector3.new(2.4, 0.5, 0), 180, nil, 60)
	label(tg, "God Bless Our Trip", { Size = UDim2.fromScale(1, 1), FontFace = FONT.Script, TextColor3 = P.Mustard, TextStrokeTransparency = 0.3 })
end

local function trikeSign(parent: Instance, trike: Model)
	local rs = trike:GetAttribute("N_route_size") :: Vector3
	local _, g = board(parent, "TodaPlate", trike:GetPivot(), note(trike, "route"), rs, 0, nil, 90)
	label(g, "SAN ISIDRO TODA · 27", { Size = UDim2.fromScale(1, 1), FontFace = FONT.Stencil, TextColor3 = P.Oxide })
end

-- The pista tarp: a printed vinyl banner. Greeting, dates, and the kapitan's portrait, whose face somebody has
-- scratched out with a key: pale gouges over a grey-brown smear. The rest of the tarp is untouched.
local function tarp(parent: Instance, frame: Model)
	local sz = frame:GetAttribute("N_tarp_size") :: Vector3
	local p, g = board(parent, "PistaTarp", frame:GetPivot(), note(frame, "tarp"), sz, 0, P.TarpWhite, 70)
	p.Material = Enum.Material.Fabric
	g.Parent = p
	box(g, { Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = rgb(40, 82, 150) })
	box(g, { Position = UDim2.fromScale(0, 0.86), Size = UDim2.fromScale(1, 0.14), BackgroundColor3 = rgb(196, 46, 40) })
	label(g, "MALIGAYANG PIYESTA!", { Position = UDim2.fromScale(0.02, 0.02), Size = UDim2.fromScale(0.96, 0.16), FontFace = FONT.Brand, TextColor3 = rgb(250, 214, 60) })
	label(g, "Brgy. San Isidro · Enero 15–16", { Position = UDim2.fromScale(0.36, 0.25), Size = UDim2.fromScale(0.6, 0.14), FontFace = FONT.Stencil, TextColor3 = rgb(40, 82, 150) })
	label(g, "Pabasa · Sayawan · Palarong Pinoy\nLibreng gupit at bakuna", { Position = UDim2.fromScale(0.36, 0.42), Size = UDim2.fromScale(0.6, 0.24), FontFace = FONT.Stencil, TextColor3 = P.Ink })
	label(g, "Mula kay KAP. ROMY DELA PAZ at sa inyong Sangguniang Barangay", { Position = UDim2.fromScale(0.36, 0.7), Size = UDim2.fromScale(0.6, 0.12), FontFace = FONT.Stencil, TextColor3 = rgb(196, 46, 40) })
	label(g, "SERBISYONG TAPAT, PUSO PARA SA BAYAN", { Position = UDim2.fromScale(0.03, 0.88), Size = UDim2.fromScale(0.94, 0.1), TextColor3 = rgb(250, 240, 220) })
	-- portrait
	local photo = box(g, { Name = "Portrait", Position = UDim2.fromScale(0.04, 0.23), Size = UDim2.fromScale(0.28, 0.6), BackgroundColor3 = rgb(120, 170, 220), ClipsDescendants = true })
	box(photo, { Name = "Shirt", Position = UDim2.fromScale(0.08, 0.7), Size = UDim2.fromScale(0.84, 0.5), BackgroundColor3 = rgb(236, 232, 220) })
	box(photo, { Name = "Collar", Position = UDim2.fromScale(0.4, 0.7), Size = UDim2.fromScale(0.2, 0.12), BackgroundColor3 = rgb(196, 46, 40) })
	local head = box(photo, { Name = "Head", Position = UDim2.fromScale(0.26, 0.16), Size = UDim2.fromScale(0.48, 0.58), BackgroundColor3 = rgb(176, 128, 92) })
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, head)
	local hair = box(photo, { Name = "Hair", Position = UDim2.fromScale(0.24, 0.1), Size = UDim2.fromScale(0.52, 0.22), BackgroundColor3 = rgb(24, 22, 20) })
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, hair)
	-- the scratched-out face: a dirty smear over the features, then pale gouges in every direction
	local smear = box(photo, { Name = "Smear", Position = UDim2.fromScale(0.27, 0.24), Size = UDim2.fromScale(0.46, 0.44), BackgroundColor3 = rgb(120, 104, 90), BackgroundTransparency = 0.15 })
	new("UICorner", { CornerRadius = UDim.new(0.4, 0) }, smear)
	local rnd = Random.new(15)
	for i = 1, 26 do
		local cx, cy = rnd:NextNumber(0.3, 0.7), rnd:NextNumber(0.26, 0.66)
		box(photo, {
			Name = "Gouge",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(cx, cy),
			Size = UDim2.fromScale(rnd:NextNumber(0.2, 0.5), rnd:NextNumber(0.012, 0.03)),
			Rotation = rnd:NextNumber(-80, 80) + (i % 3 == 0 and 90 or 0),
			BackgroundColor3 = i % 4 == 0 and rgb(70, 60, 54) or rgb(242, 238, 228),
			BackgroundTransparency = rnd:NextNumber(0, 0.25),
		})
	end
	new("UIStroke", { Color = rgb(250, 214, 60), Thickness = 4 }, photo)
end

-- ---------------------------------------------------------------- build
function Surroundings.remove()
	local f = workspace:FindFirstChild(FOLDER)
	if f then
		f:Destroy()
	end
	for _, v in workspace.Vehicles:GetChildren() do
		if v:GetAttribute("R7") then
			v:Destroy()
		end
	end
	local backup = ServerStorage:FindFirstChild("R7_Backup")
	local old = backup and backup:FindFirstChild("Tricycle")
	if old and not workspace.Vehicles:FindFirstChild("Tricycle") then
		old.Parent = workspace.Vehicles
	end
	for _, tag in { "J_WrongLight", "J_WrongPoster", "J_WrongPuddle" } do
		for _, i in CollectionService:GetTagged(tag) do
			CollectionService:RemoveTag(i, tag)
		end
	end
end

function Surroundings.build()
	Surroundings.remove()
	local root = new("Folder", { Name = FOLDER }, workspace)
	local props = new("Folder", { Name = "Props" }, root)
	local signs = new("Folder", { Name = "Signs" }, root)
	local wires = deco({ Name = "WireAnchor", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(0, 40, -50) }, root)
	local report = {}

	-- vehicles
	local jeep = place("Jeepney", PLACE.Jeepney, props)
	jeepSigns(signs, jeep)
	local old = workspace.Vehicles:FindFirstChild("Tricycle")
	local interact = old and old:GetAttribute("Interact")
	if old and not old:GetAttribute("R7") then
		local backup = ServerStorage:FindFirstChild("R7_Backup") or new("Folder", { Name = "R7_Backup" }, ServerStorage)
		old.Parent = backup
	end
	local trike = place("Tricycle", PLACE.Tricycle, workspace.Vehicles)
	trike:SetAttribute("R7", true)
	trike:SetAttribute("Interact", interact or "Tricycle")
	trikeSign(signs, trike)

	-- kerosene booth with its tube light on the station switch
	local booth = place("KeroseneBooth", PLACE.KeroseneBooth, props)
	boothSign(signs, booth)
	local tube = booth:FindFirstChild("KeroseneBooth_GlowWhite")
	if tube then
		new("PointLight", { Name = "TubeLight", Color = P.TubeLight, Brightness = 0.9, Range = 16, Shadows = true }, tube)
		CollectionService:AddTag(tube, "HG_CanopyLight")
	end

	-- tarp
	local frame = place("TarpFrame", PLACE.TarpFrame, props)
	tarp(signs, frame)

	-- poles, facing their main span so the crossarm stands across it
	local roadW, roadE = findRoadPole(ROAD_POLES.West), findRoadPole(ROAD_POLES.East)
	local function pole(name: string, at: Vector3, toward: Vector3, lean: number): Model
		local cf = CFrame.lookAt(at, Vector3.new(toward.X, at.Y, toward.Z)) * CFrame.Angles(math.rad(lean), 0, math.rad(lean * 0.6))
		local m = place("ServicePole", cf, props)
		m.Name = "ServicePole_" .. name
		return m
	end
	local pW = pole("West", POLES.West, ROAD_POLES.West, 1.5)
	local pE = pole("East", POLES.East, ROAD_POLES.East, -1.2)
	local pS = pole("Store", POLES.Store, POLES.West, 2.2)
	poleSign(signs, pS)
	if roadW then
		span(wires, roadArms(roadW), arms(pW), 2.2)
	end
	if roadE then
		span(wires, roadArms(roadE), arms(pE), 2.4)
	end
	span(wires, arms(pW), arms(pS), 3.6, 2) -- over the forecourt
	span(wires, arms(pE), arms(pS), 3.2, 2)
	-- the tangle: drops from the store pole's coils to the store roof, each a little different
	local drop = pS:GetPivot() * note(pS, "drop")
	for i, tie in STORE_TIES do
		wire(wires, drop + Vector3.new((i - 2.5) * 0.25, (i % 2) * 0.4, 0), tie, 1.6 + i * 0.55, 0.07)
	end
	wire(wires, drop, STORE_TIES[2] + Vector3.new(0, -0.6, 1.2), 4.2, 0.06) -- one hanging low
	-- the east pole feeds the kerosene booth
	local boothTop = booth:GetPivot() * Vector3.new(0, 2.5 * S, 0.3 * S)
	local dropE = pE:GetPivot() * note(pE, "drop")
	wire(wires, dropE, boothTop, 3.0, 0.07)
	wire(wires, dropE + Vector3.new(0, 0.5, 0), boothTop + Vector3.new(0.6, 0.1, 0), 2.4, 0.06)

	-- transformer hum: the road transformer and the store pole's can
	if roadE then
		local hum = deco({ Name = "HumRoad", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = CFrame.new(roadE:GetPivot().Position + Vector3.new(0, 7, 0)) }, root)
		sound("transformer_hum_loop", hum, { Volume = 0.35, RollOffMinDistance = 6, RollOffMaxDistance = 45 })
	end
	local humS = deco({ Name = "HumStore", Size = Vector3.new(1, 1, 1), Transparency = 1, CFrame = pS:GetPivot() * CFrame.new(0, 6.6 * S + 1.4, 0.42 * S) }, root)
	sound("transformer_hum_loop", humS, { Volume = 0.25, RollOffMinDistance = 4, RollOffMaxDistance = 32, PlaybackSpeed = 0.98 })

	-- anchors for WrongnessClient
	local lights = 0
	for _, n in WRONG_LIGHTS do
		local l = workspace.Map.Lights:FindFirstChild(n)
		if l then
			CollectionService:AddTag(l, "J_WrongLight")
			lights += 1
		end
	end
	for _, s in workspace.Environment:GetChildren() do
		if s.Name == "Streetlight" and (s:GetPivot().Position - Vector3.new(0, 0, -97)).Magnitude < 60 and s:FindFirstChildWhichIsA("Light", true) then
			CollectionService:AddTag(s, "J_WrongLight")
			lights += 1
		end
	end
	for _, p in workspace.Decorations:GetChildren() do
		if p.Name == "PaperSign" and p:GetAttribute("Line") == "MissingPoster" then
			CollectionService:AddTag(p, "J_WrongPoster")
		end
	end
	-- puddles out in the open: not under the canopy (no real light reflects there anyway) and not under the jeep
	local puddles = 0
	for _, p in workspace.GasStation.Lot:GetChildren() do
		if p.Name == "Puddle" and p:IsA("BasePart") then
			local pos = p.Position
			local underCanopy = math.abs(pos.X) < 32 and pos.Z > -62 and pos.Z < -18
			local underJeep = (pos - PLACE.Jeepney.Position).Magnitude < 14
			if not underCanopy and not underJeep then
				CollectionService:AddTag(p, "J_WrongPuddle")
				puddles += 1
			end
		end
	end
	report.lights, report.puddles = lights, puddles
	report.wires = #wires:GetChildren() // 3
	return report
end

return Surroundings
