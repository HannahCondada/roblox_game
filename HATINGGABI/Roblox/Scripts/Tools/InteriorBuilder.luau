-- JATOT R5 - store interior retrofit (edit-time only). (ServerStorage.HG_Tools.InteriorBuilder)
--
--   require(game.ServerStorage.HG_Tools.InteriorBuilder).build()    -- (re)build, safe to run again
--   require(game.ServerStorage.HG_Tools.InteriorBuilder).remove()   -- undo everything R5 did
--
-- RetrofitBuilder.build() and .remove() call these too, so one call still rebuilds or removes R4 and R5 together.
-- Everything new goes into Workspace.ConvenienceStore.Retrofit.Interior. Rules (docs/redesign/ART_DIRECTION.md §5):
-- the store models, positions, scripts, tags and attributes stay. Changes to existing parts are colour and material
-- only, and every original value is kept as an attribute (R5_OrigColor / R5_OrigMaterial) that remove() puts back:
--  * FloorTiles: the white tiles become a worn oxide-red and cream checker (vinyl), scuffed along the walkways.
--  * BeverageCooler glow strips: a slightly greener white, plus a soft light inside each cooler.
-- New parts (thin skins and decorations):
--  * Wall bands: dusty green under the window line with a mustard stripe and soot skirting, grime near the ceiling.
--  * Wood-grid shelf ends (Blender, ServerStorage.JATOT_Interior) on both ends of every shelf, with sachet strips.
--  * A sachet line over the cashier counter, candy jars on the counter top.
--  * A hand-painted "Kola Tropa" panel over the counter's old soda sign (the old sign is only covered, not changed).
--  * One flickering tube: a light on the back-west fixture, tagged J_FlickerTube (InteriorFXClient makes it flicker,
--    the light switch still turns it off because the light is also tagged HG_StoreLight).

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage.Modules.Config)

local S = Config.STUDS_PER_M
local GRIME = "rbxassetid://102748339198227" -- the wall grime texture EastWallSkin already uses

local rgb = Color3.fromRGB
local P = {
	Soot = rgb(38, 36, 33),
	Cream = rgb(214, 204, 178),
	Mustard = rgb(201, 156, 52),
	Oxide = rgb(142, 46, 36),
	Petrol = rgb(44, 70, 92),
	Paper = rgb(228, 220, 198),
	Ink = rgb(34, 28, 22),
	WallGreen = rgb(92, 116, 84), -- the front wall's green wainscot, dulled
	VinylRed = rgb(106, 50, 42),
	VinylCream = rgb(172, 162, 138),
	Scuff = rgb(128, 118, 102),
	Grout = rgb(58, 54, 48),
	CoolerGlow = rgb(196, 232, 212),
	TubeLight = rgb(225, 240, 212),
}

local FONT = {
	Brand = Font.new("rbxasset://fonts/families/Bangers.json"),
	Hand = Font.new("rbxasset://fonts/families/PermanentMarker.json"),
	Stencil = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
}

local Interior = {}

local function store(): Folder
	return workspace:WaitForChild("ConvenienceStore") :: Folder
end

local function storePivot(): CFrame
	return (store():WaitForChild("Store") :: Model):GetPivot()
end

-- Blender store-frame metres -> world position (same mapping as RetrofitBuilder)
local function B(bx: number, by: number, bz: number): Vector3
	return storePivot():PointToWorldSpace(Vector3.new(-bx * S, bz * S, by * S))
end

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
		CastShadow = false,
		Material = Enum.Material.Concrete,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	}
	for k, v in props do
		base[k] = v
	end
	return new("Part", base, parent)
end

-- keep an original value once, so remove() can put it back
local function remember(inst: Instance, attr: string, value: any)
	if inst:GetAttribute(attr) == nil then
		inst:SetAttribute(attr, value)
	end
end

-- ---------------------------------------------------------------- wall bands
-- inner wall faces (Blender store frame, metres): x = +-5.9, y = +-3.9; floor top z 0.21, ceiling z 3.13.
local BAND = 1.08 -- the window sill line (the front wall's green wainscot already stops here)
local SK = 0.12
local Z_FLOOR, Z_CEIL = 0.21, 3.13
local IN, OUT1, OUT2 = 5.9, 5.885, 5.875 -- wall face, skin face, stripe/skirting face (|x| or |y|)
local IN_Y, OUT1_Y, OUT2_Y = 3.9, 3.885, 3.875

local function skin(parent: Instance, name: string, a: Vector3, b: Vector3, color: Color3, face: Enum.NormalId?, grime: number?)
	local p1, p2 = B(a.X, a.Y, a.Z), B(b.X, b.Y, b.Z)
	local lo, hi = p1:Min(p2), p1:Max(p2)
	local part = deco({ Name = name, Color = color, Size = hi - lo, CFrame = CFrame.new((lo + hi) / 2) }, parent)
	if face and grime then
		new("Texture", { Texture = GRIME, Face = face, StudsPerTileU = 8, StudsPerTileV = 4, Transparency = grime }, part)
	end
	return part
end

-- one wall: spans are {from, to} along the wall, in metres; `axis` is "x" (side walls) or "y" (front/back)
local function band(f: Folder, name: string, axis: string, sign: number, spans: { { number } }, face: Enum.NormalId)
	for i, s in spans do
		local function pt(along: number, depth: number, z: number): Vector3
			if axis == "y" then
				return Vector3.new(along, sign * depth, z)
			end
			return Vector3.new(sign * depth, along, z)
		end
		local a, b = s[1], s[2]
		local d0, d1, d2 = IN, OUT1, OUT2
		if axis == "y" then
			d0, d1, d2 = IN_Y, OUT1_Y, OUT2_Y
		end
		skin(f, name .. "Band" .. i, pt(a, d0, Z_FLOOR), pt(b, d1, BAND), P.WallGreen, face, 0.35)
		skin(f, name .. "Stripe" .. i, pt(a, d0, BAND - 0.02), pt(b, d2, BAND + 0.02), P.Mustard)
		skin(f, name .. "Skirt" .. i, pt(a, d0, Z_FLOOR), pt(b, d2, Z_FLOOR + SK), P.Soot, face, 0.4)
		-- smoke and grime under the ceiling: a transparent strip that only shows its texture
		local g = skin(f, name .. "CeilingGrime" .. i, pt(a, d0, Z_CEIL - 0.42), pt(b, d1, Z_CEIL), P.Soot, face, 0.55)
		g.Transparency = 1
	end
end

local function paintWalls(root: Folder)
	local f = new("Folder", { Name = "WallBands" }, root)
	-- front wall (inner face y = -3.9): either side of the door gap x[-4.2, -2.8]
	band(f, "Front", "y", -1, { { -5.9, -4.2 }, { -2.8, 5.9 } }, Enum.NormalId.Back)
	-- back wall (y = +3.9): either side of the closed metal back door x[3.47, 4.53]
	band(f, "Back", "y", 1, { { -5.9, 3.47 }, { 4.53, 5.9 } }, Enum.NormalId.Front)
	-- the side walls: Blender +X is Roblox west, -X is Roblox east
	band(f, "West", "x", 1, { { -3.9, 3.9 } }, Enum.NormalId.Right)
	band(f, "East", "x", -1, { { -3.9, 3.9 } }, Enum.NormalId.Left)
end

-- ---------------------------------------------------------------- floor (colour and material only)
local function retileFloor()
	local tiles = store():FindFirstChild("FloorTiles")
	if not tiles then
		return
	end
	-- grid index from position: the unique tile centres along X and Z, in order
	local xs, zs = {}, {}
	local list = {}
	for _, t in tiles:GetChildren() do
		if t:IsA("BasePart") and t.Name == "Tile" then
			table.insert(list, t)
			xs[math.round(t.Position.X * 10)] = true
			zs[math.round(t.Position.Z * 10)] = true
		end
	end
	local function index(set: { [number]: boolean }): { [number]: number }
		local keys = {}
		for k in set do
			table.insert(keys, k)
		end
		table.sort(keys)
		local map = {}
		for i, k in keys do
			map[k] = i
		end
		return map
	end
	local ix, iz = index(xs), index(zs)
	-- the walkways get scuffed: door -> counter, door -> shelves, the aisle to the coolers
	local door = Vector2.new(10.7, 1.6)
	local paths = { { door, Vector2.new(11.5, 14.5) }, { door, Vector2.new(-5.4, 11.0) }, { Vector2.new(-5.4, 11.0), Vector2.new(-13.0, 22.5) } }
	local function distToPaths(p: Vector2): number
		local best = math.huge
		for _, s in paths do
			local a, b = s[1], s[2]
			local ab = b - a
			local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
			best = math.min(best, (a + ab * t - p).Magnitude)
		end
		return best
	end
	local rng = Random.new(55)
	for _, t in list do
		remember(t, "R5_OrigColor", t.Color)
		remember(t, "R5_OrigMaterial", t.Material.Name)
		local i, k = ix[math.round(t.Position.X * 10)], iz[math.round(t.Position.Z * 10)]
		local base = ((i + k) % 2 == 0) and P.VinylRed or P.VinylCream
		local v = rng:NextNumber(-0.06, 0.04)
		local c = Color3.new(math.clamp(base.R + v, 0, 1), math.clamp(base.G + v, 0, 1), math.clamp(base.B + v * 0.8, 0, 1))
		local p2 = Vector2.new(t.Position.X, t.Position.Z)
		local wear = math.clamp(1 - distToPaths(p2) / 6, 0, 1) * 0.5 + math.max(0, math.noise(p2.X * 0.21, p2.Y * 0.21, 3.1)) * 0.3
		c = c:Lerp(P.Scuff, math.clamp(wear, 0, 0.6))
		if rng:NextNumber() < 0.08 then
			c = c:Lerp(P.Soot, rng:NextNumber(0.15, 0.3)) -- an old stain that never came out
		end
		t.Color = c
		t.Material = Enum.Material.Plastic
	end
	local grout = tiles:FindFirstChild("Grout") :: BasePart?
	if grout then
		remember(grout, "R5_OrigColor", grout.Color)
		grout.Color = P.Grout
	end
end

local function restoreFloorAndGlow()
	for _, d in store():GetDescendants() do
		if d:IsA("BasePart") then
			local c = d:GetAttribute("R5_OrigColor")
			if typeof(c) == "Color3" then
				d.Color = c
				d:SetAttribute("R5_OrigColor", nil)
			end
			local m = d:GetAttribute("R5_OrigMaterial")
			if type(m) == "string" then
				d.Material = (Enum.Material :: any)[m]
				d:SetAttribute("R5_OrigMaterial", nil)
			end
		end
	end
end

-- ---------------------------------------------------------------- lettering helpers
local function label(parent: Instance, text: string, props: { [string]: any })
	local t = new("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextScaled = true,
		RichText = true,
		FontFace = FONT.Hand,
		TextColor3 = P.Ink,
	}, parent)
	for k, v in props do
		(t :: any)[k] = v
	end
	return t
end

local function box(parent: Instance, props: { [string]: any })
	local f = new("Frame", { BorderSizePixel = 0 }, parent)
	for k, v in props do
		(f :: any)[k] = v
	end
	return f
end

local function surface(part: BasePart, face: Enum.NormalId, pps: number?): SurfaceGui
	return new("SurfaceGui", {
		Name = "Paint",
		Face = face,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = pps or 60,
		LightInfluence = 1,
		MaxDistance = 120,
		ClipsDescendants = true,
	}, part)
end

-- a thin, invisible card at a prop's note, turned with the prop (its Front face = the prop's front)
local function noteCard(parent: Instance, name: string, m: Model, note: string): (Part, SurfaceGui)
	local pos = m:GetAttribute("N_" .. note) :: Vector3
	local size = m:GetAttribute("N_" .. note .. "_size") :: Vector3
	assert(pos and size, "missing note " .. note .. " on " .. m.Name)
	local cf = m:GetPivot() * CFrame.new(pos)
	local part = deco({ Name = name, Transparency = 1, Size = Vector3.new(size.X, size.Y, 0.02), CFrame = cf }, parent)
	return part, surface(part, Enum.NormalId.Front, 120)
end

-- worn paint blotches
local function wear(parent: Instance, seed: number, n: number)
	local r = Random.new(seed)
	for _ = 1, n do
		local s = r:NextNumber(0.04, 0.12)
		local w = box(parent, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(r:NextNumber(), r:NextNumber()),
			Size = UDim2.fromScale(s * r:NextNumber(1, 2.5), s),
			BackgroundColor3 = r:NextNumber() < 0.5 and P.Paper or rgb(90, 70, 50),
			BackgroundTransparency = r:NextNumber(0.55, 0.8),
			ZIndex = 9,
		})
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, w)
	end
end

-- ---------------------------------------------------------------- the Kola Tropa counter panel
-- The counter's SodaSign (a red board with an old soda decal) is covered by a painted panel 1 cm in front of it.
local function kolaTropaPanel(root: Instance)
	local sign: BasePart? = nil
	for _, d in store():FindFirstChild("CashierCounter") and store().CashierCounter:GetDescendants() or {} do
		if d:IsA("BasePart") and d.Name == "SodaSign" then
			sign = d
		end
	end
	if not sign then
		return
	end
	local cf = sign.CFrame * CFrame.new(0, 0, -sign.Size.Z / 2 - 0.025) -- Front face = the sign's front (-Z)
	local panel = deco({
		Name = "KolaTropa_Counter",
		Material = Enum.Material.SmoothPlastic,
		Color = rgb(150, 38, 32),
		Size = Vector3.new(sign.Size.X, sign.Size.Y, 0.03),
		CFrame = cf,
	}, root)
	local g = surface(panel, Enum.NormalId.Front, 70)
	local bg = box(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(156, 40, 34) })
	box(bg, { Position = UDim2.fromScale(0, 0.8), Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = P.Mustard })
	box(bg, { Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 0.05), BackgroundColor3 = P.Cream, BackgroundTransparency = 0.2 })
	local cap = box(bg, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.12, 0.43), Size = UDim2.fromScale(0.6, 0.6), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = P.Cream, ZIndex = 2 })
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, cap)
	new("UIStroke", { Color = P.Mustard, Thickness = 5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, cap)
	label(cap, "KT", { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1), FontFace = FONT.Brand, TextColor3 = rgb(156, 40, 34), ZIndex = 3 })
	local title = label(bg, "KOLA TROPA", { Position = UDim2.fromScale(0.25, 0.06), Size = UDim2.fromScale(0.72, 0.46), FontFace = FONT.Brand, TextColor3 = P.Cream, ZIndex = 3 })
	new("UIStroke", { Color = P.Ink, Thickness = 3 }, title)
	label(bg, "Malamig dito! <i>[Ice cold here!]</i>", { Position = UDim2.fromScale(0.26, 0.52), Size = UDim2.fromScale(0.7, 0.26), TextColor3 = P.Cream, ZIndex = 3 })
	label(bg, "₱15 · 8 oz · IBALIK ANG BOTE", { Position = UDim2.fromScale(0.04, 0.81), Size = UDim2.fromScale(0.92, 0.18), FontFace = FONT.Stencil, TextColor3 = P.Ink, ZIndex = 3 })
	wear(bg, 41, 8)
end

-- ---------------------------------------------------------------- Blender props
local function lib(): Folder
	local f = ServerStorage:FindFirstChild("JATOT_Interior")
	assert(f, "ServerStorage.JATOT_Interior is missing: run RetrofitImporter.process(model, manifest, \"Interior\") first")
	return f :: Folder
end

local function place(root: Instance, template: string, cf: CFrame, name: string?): Model
	local m = (lib():FindFirstChild(template) :: Model):Clone()
	m.Name = name or template
	m:PivotTo(cf)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CastShadow = template ~= "SachetLine"
			if d.Name:match("_Glass$") then
				d.Material = Enum.Material.Glass
				d.Transparency = 0.45
				d.Color = rgb(200, 216, 210)
				d.CastShadow = false
			end
		end
	end
	m.Parent = root
	return m
end

-- hand-written price card on a shelf end
local CARDS = { "SHAMPOO ₱7", "KAPE 3-in-1 ₱8", "SABON ₱12", "TOYO ₱10", "SUKA ₱10", "BISKWIT ₱6", "SARDINAS ₱22", "NOODLES ₱14", "ASUKAL ₱5", "POSPORO ₱2" }

local function shelfEnds(root: Folder)
	local f = new("Folder", { Name = "ShelfEnds" }, root)
	local n = 0
	for _, m in store():GetChildren() do
		local template = (m.Name == "ShelfStocked" and "ShelfEndWide") or (m.Name == "WallShelf" and "ShelfEndNarrow") or nil
		local mesh = template and m:FindFirstChild(m.Name)
		if template and mesh and mesh:IsA("BasePart") then
			local cf, size = mesh.CFrame, mesh.Size
			-- some stock (cans, jars, the grey side strips) sits right at or past the mesh ends: the panel goes just
			-- outside the furthest part on each end, so nothing pokes through it
			local reach = { [1] = size.X / 2, [-1] = size.X / 2 }
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d ~= mesh then
					local lc = cf:ToObjectSpace(d.CFrame)
					local h = d.Size / 2
					local ext = math.abs(lc.RightVector.X) * h.X + math.abs(lc.UpVector.X) * h.Y + math.abs(lc.LookVector.X) * h.Z
					local side = lc.Position.X >= 0 and 1 or -1
					reach[side] = math.max(reach[side], math.abs(lc.Position.X) + ext)
				end
			end
			for _, side in { 1, -1 } do
				local outward = cf.RightVector * side
				local bottom = cf.Position - cf.UpVector * (size.Y / 2)
				local pos = bottom + outward * (reach[side] + 0.02)
				local panel = place(f, template, CFrame.lookAt(pos, pos + outward), template .. "_" .. m.Name)
				n += 1
				local card, g = noteCard(f, "Card", panel, "card")
				-- the modelled card sits behind the sachet hook, so a paper card goes up onto the middle rail instead
				card.CFrame += panel:GetPivot().UpVector * 0.62 - panel:GetPivot().LookVector * 0.02
				card.Transparency = 0
				card.Material = Enum.Material.SmoothPlastic
				card.Color = P.Paper
				label(g, CARDS[(n - 1) % #CARDS + 1], { Size = UDim2.fromScale(1, 1), TextColor3 = P.Ink })
			end
		end
	end
end

local function counterProps(root: Folder)
	local f = new("Folder", { Name = "Counter" }, root)
	local top = 3.49 -- CashierCounter.CounterVisual.Top upper face
	local face = Vector3.new(0, 0, -1) -- the counter faces the customers (-Z)
	-- the sachet line above the counter's front edge, hung from the ceiling (10.53)
	local wire = Vector3.new(12.0, 9.42, 15.6)
	place(f, "SachetLine", CFrame.lookAt(wire, wire + face))
	-- candy jars: between the bell and the till, and in the free corner by the east wall
	for i, pos in { Vector3.new(11.1, top, 15.86), Vector3.new(17.66, top, 16.3) } do
		local jars = place(f, "CandyJars", CFrame.lookAt(pos, pos + face), "CandyJars" .. i)
		local _, g = noteCard(f, "JarTag" .. i, jars, "tag")
		box(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = P.Paper })
		label(g, i == 1 and "₱1 isa" or "3 for ₱5", { Size = UDim2.fromScale(1, 1), TextColor3 = rgb(160, 40, 34) })
	end
end

-- ---------------------------------------------------------------- lights
local FLICKER_FIXTURE = Vector3.new(-14.0, 10.31, 20.4) -- back-west tube, over the coolers

local function lights(root: Folder)
	local f = new("Folder", { Name = "Lights" }, root)
	-- coolers: a slightly greener glow strip and a soft light behind the glass
	for _, m in store():GetChildren() do
		if m.Name == "BeverageCooler" then
			local glow = m:FindFirstChild("BeverageCooler_GlowWhite") :: BasePart?
			local glass = m:FindFirstChild("BeverageCooler_Glass_Glass") :: BasePart?
			if glow then
				remember(glow, "R5_OrigColor", glow.Color)
				glow.Color = P.CoolerGlow
			end
			if glass then
				local holder = deco({ Name = "CoolerGlow", Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2), CFrame = glass.CFrame * CFrame.new(0, 0.6, 0.5) }, f)
				new("PointLight", { Color = P.CoolerGlow, Brightness = 0.9, Range = 7, Shadows = false }, holder)
			end
		elseif m.Name == "IceCreamFreezer" then
			local glass = m:FindFirstChild("IceCreamFreezer_Glass_Glass") :: BasePart?
			if glass then
				local holder = deco({ Name = "FreezerGlow", Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(glass.Position - Vector3.new(0, 0.5, 0)) }, f)
				new("PointLight", { Color = rgb(200, 226, 240), Brightness = 0.5, Range = 5, Shadows = false }, holder)
			end
		end
	end
	-- the flickering tube
	local tube: BasePart? = nil
	for _, m in store():GetChildren() do
		local g = m.Name == "FluorescentLight" and m:FindFirstChild("FluorescentLight_GlowWhite")
		if g and g:IsA("BasePart") and (g.Position - FLICKER_FIXTURE).Magnitude < 1 then
			tube = g
		end
	end
	if tube then
		local holder = deco({ Name = "FlickerTube", Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2), CFrame = tube.CFrame * CFrame.new(0, -0.4, 0) }, f)
		local l = new("PointLight", { Color = P.TubeLight, Brightness = 0.7, Range = 14, Shadows = false }, holder)
		CollectionService:AddTag(l, "HG_StoreLight") -- the light switch turns it off with the others
		new("ObjectValue", { Name = "Tube", Value = tube }, holder)
		CollectionService:AddTag(holder, "J_FlickerTube")
	end
end

-- ---------------------------------------------------------------- build / remove
function Interior.remove()
	local rf = store():FindFirstChild("Retrofit")
	local old = rf and rf:FindFirstChild("Interior")
	if old then
		old:Destroy()
	end
	restoreFloorAndGlow()
end

-- parent: the Retrofit folder (RetrofitBuilder passes its new one); defaults to the live one
function Interior.build(parent: Instance?)
	local rf = parent or store():FindFirstChild("Retrofit")
	assert(rf, "Workspace.ConvenienceStore.Retrofit is missing: run RetrofitBuilder.build() (R4) first")
	local old = rf:FindFirstChild("Interior")
	if old then
		old:Destroy()
	end
	local root = new("Folder", { Name = "Interior" }, nil)
	root:SetAttribute("Phase", "R5")
	paintWalls(root)
	retileFloor()
	kolaTropaPanel(root)
	if ServerStorage:FindFirstChild("JATOT_Interior") then
		shelfEnds(root)
		counterProps(root)
	else
		warn("[R5] ServerStorage.JATOT_Interior is missing: shelf ends, sachet line and candy jars skipped")
	end
	lights(root)
	root.Parent = rf
	return root
end

return Interior
