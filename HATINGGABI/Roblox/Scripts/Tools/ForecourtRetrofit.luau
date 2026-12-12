-- JATOT R6 - forecourt retrofit (edit-time only). (ServerStorage.HG_Tools.ForecourtRetrofit)
--
--   require(game.ServerStorage.HG_Tools.ForecourtRetrofit).build()    -- (re)build, safe to run again
--   require(game.ServerStorage.HG_Tools.ForecourtRetrofit).remove()   -- undo everything R6 did
--
-- Rules (docs/redesign/ART_DIRECTION.md §5): the canopy, the pumps, the island and every script, tag and attribute
-- stay. Changes to existing parts are colour, material, transparency and SurfaceGui layout only, and every original
-- value is kept in an "R6_Orig*" attribute that remove() puts back. Everything new is in Workspace.GasStation.R6_Forecourt.
--  * Canopy: a rounded box fascia (Blender) around the old canopy edge, with a half sunburst and painted lettering;
--    the teal glow panels under the roof become fluorescent white-green; the JATOT roof sign is raised clear of the lip.
--  * Pumps: oxide-red body, cream header, mustard stripe, soot kick; a chrome two-window face (Blender) over the
--    Screen, whose SurfaceGui is laid out behind amber glass: top window = pump, state and order; lower windows =
--    pesos ("Peso") and litres ("Litre"), which PumpStation fills in.
--  * Island: a painted mustard ring with an oxide pinstripe, real oil stains (the old flat rectangles are hidden),
--    mustard bollards and kerb paint, a petrol-blue attendant stand.
--  * A flip-tile price board on mustard posts by the entrance (prices from FuelTypes), and two hanging boards under
--    the canopy: BAWAL MANIGARILYO and PATAYIN ANG MAKINA.
--  * Night: 6 warm lamps outside the fascia and one over the price board, tagged HG_CanopyLight (the light switch).
-- If ForecourtBuilder.build() rebuilds the pumps, run this build() again.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage.Modules.Config)
local FuelTypes = require(ReplicatedStorage.Modules.FuelTypes)

local S = Config.STUDS_PER_M
local GRIME = "rbxassetid://102748339198227" -- the wall grime texture the store skins already use
local FOLDER = "R6_Forecourt"

local rgb = Color3.fromRGB
local P = {
	Charcoal = rgb(22, 22, 20),
	Soot = rgb(38, 36, 33),
	Cream = rgb(214, 204, 178),
	Mustard = rgb(201, 156, 52),
	Oxide = rgb(142, 46, 36),
	Petrol = rgb(44, 70, 92),
	Amber = rgb(232, 160, 60),
	AmberDim = rgb(150, 98, 40),
	AmberGlass = rgb(46, 28, 12),
	Ink = rgb(34, 28, 22),
	Tile = rgb(30, 42, 60),
	TubeLight = rgb(225, 240, 212),
	PumpRed = rgb(132, 44, 34), -- oxide, a shade darker on the big flat body
}

local FONT = {
	Brand = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Heavy),
	Stencil = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
	Mono = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold),
	Hand = Font.new("rbxasset://fonts/families/PermanentMarker.json"),
}

local Forecourt = {}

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

-- keep an original value once, so remove() can put it back
local function remember(inst: Instance, attr: string, value: any)
	if inst:GetAttribute(attr) == nil then
		inst:SetAttribute(attr, value)
	end
end

local function paint(p: Instance?, color: Color3, material: Enum.Material?)
	if not (p and p:IsA("BasePart")) then
		return
	end
	remember(p, "R6_OrigColor", p.Color)
	p.Color = color
	if material then
		remember(p, "R6_OrigMaterial", p.Material.Name)
		p.Material = material
	end
end

local function grime(p: BasePart, faces: { Enum.NormalId }, transparency: number)
	for _, f in faces do
		new("Texture", { Name = "R6_Grime", Texture = GRIME, Face = f, StudsPerTileU = 4, StudsPerTileV = 3, Transparency = transparency }, p)
	end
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

local function surface(part: BasePart, face: Enum.NormalId, pps: number?): SurfaceGui
	return new("SurfaceGui", {
		Name = "Paint",
		Face = face,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = pps or 60,
		LightInfluence = 1,
		MaxDistance = 200,
		ClipsDescendants = true,
	}, part)
end

-- worn paint blotches over a painted panel
local function wear(parent: Instance, seed: number, n: number, color: Color3?)
	local r = Random.new(seed)
	for _ = 1, n do
		local s = r:NextNumber(0.05, 0.16)
		local w = box(parent, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(r:NextNumber(), r:NextNumber()),
			Size = UDim2.fromScale(s * r:NextNumber(0.6, 1.4), s * r:NextNumber(1, 3)),
			BackgroundColor3 = color or rgb(90, 70, 50),
			BackgroundTransparency = r:NextNumber(0.7, 0.88),
			ZIndex = 9,
		})
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, w)
	end
end

local function lib(): Folder
	local f = ServerStorage:FindFirstChild("JATOT_Forecourt")
	assert(f, "ServerStorage.JATOT_Forecourt is missing: run RetrofitImporter.process(model, manifest, \"Forecourt\") first")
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
			d.CastShadow = template == "CanopyFascia" or template == "PriceBoard"
		end
	end
	m.Parent = root
	return m
end

-- a thin, invisible card at a prop's note (its Front face = the prop's front, turned by `turn` degrees about Y)
local function noteCard(parent: Instance, name: string, m: Model, note: string, sizeNote: string?, turn: number?): (Part, SurfaceGui)
	local pos = m:GetAttribute("N_" .. note) :: Vector3
	local size = m:GetAttribute("N_" .. (sizeNote or (note .. "_size"))) :: Vector3
	assert(pos and size, "missing note " .. note .. " on " .. m.Name)
	local cf = m:GetPivot() * CFrame.new(pos) * CFrame.Angles(0, math.rad(turn or 0), 0)
	local part = deco({ Name = name, Transparency = 1, Size = Vector3.new(size.X, size.Y, 0.02), CFrame = cf }, parent)
	return part, surface(part, Enum.NormalId.Front, 60)
end

-- ---------------------------------------------------------------- canopy
local function canopyParts(): (Model?, BasePart?)
	local gs = workspace:FindFirstChild("GasStation")
	local canopy = gs and gs:FindFirstChild("Canopy") :: Model?
	local mesh = canopy and canopy:FindFirstChild("Canopy") :: BasePart?
	return canopy, mesh
end

local function fasciaText(card: SurfaceGui, kind: string)
	local bg = box(card, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	if kind == "brand" then
		local t = label(bg, "JATOT", { Size = UDim2.fromScale(0.62, 1), FontFace = FONT.Brand, TextColor3 = P.Oxide })
		new("UIStroke", { Color = P.Ink, Thickness = 4 }, t)
		label(bg, "GASOLINAHAN", {
			Position = UDim2.fromScale(0.62, 0.2),
			Size = UDim2.fromScale(0.38, 0.6),
			FontFace = FONT.Stencil,
			TextColor3 = P.Ink,
		})
	elseif kind == "open" then
		label(bg, "BUKAS 24 ORAS", { Size = UDim2.fromScale(1, 0.68), FontFace = FONT.Brand, TextColor3 = P.Oxide })
		label(bg, "<i>[Open 24 hours]</i> · UNLEADED · PREMIUM · REGULAR", {
			Position = UDim2.fromScale(0, 0.68),
			Size = UDim2.fromScale(1, 0.3),
			TextColor3 = P.Ink,
		})
	elseif kind == "back" then
		label(bg, "SALAMAT PO! BALIK KAYO", { Size = UDim2.fromScale(1, 0.7), FontFace = FONT.Brand, TextColor3 = P.Oxide })
		label(bg, "<i>[Thank you, come again]</i>", { Position = UDim2.fromScale(0, 0.7), Size = UDim2.fromScale(1, 0.28), TextColor3 = P.Ink })
	else
		label(bg, "JATOT  ·  ISANG LITRO, ISANG NGITI", { Size = UDim2.fromScale(1, 0.68), FontFace = FONT.Brand, TextColor3 = P.Oxide })
		label(bg, "<i>[One litre, one smile]</i>", { Position = UDim2.fromScale(0, 0.68), Size = UDim2.fromScale(1, 0.3), TextColor3 = P.Ink })
	end
	wear(bg, #kind * 7, 6, P.Cream)
end

local function canopy(root: Folder)
	local cm, mesh = canopyParts()
	if not (cm and mesh) then
		warn("[R6] GasStation.Canopy not found: fascia skipped")
		return
	end
	local f = new("Folder", { Name = "Canopy" }, root)
	local pos = Vector3.new(mesh.Position.X, mesh.Position.Y - mesh.Size.Y / 2, mesh.Position.Z)
	local fascia = place(f, "CanopyFascia", CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1)))
	-- the Blender +X side is Roblox west (-X), so "side_e" is the west face
	local cards = {
		{ "front_l", "panel_size", 0, "brand" },
		{ "front_r", "panel_size", 0, "open" },
		{ "back", "panel_size", 180, "back" },
		{ "side_e", "side_size", 90, "side" },
		{ "side_w", "side_size", -90, "side" },
	}
	for _, c in cards do
		local _, g = noteCard(f, "Fascia_" .. c[1], fascia, c[1], c[2], c[3])
		g.PixelsPerStud = 40
		g.LightInfluence = 0.6
		fasciaText(g, c[4])
	end
	-- glow under the roof: the teal panels become fluorescent white-green (the strips are now behind the fascia)
	for _, n in { "Canopy_GlowWhite", "Canopy_GlowOrange" } do
		paint(cm:FindFirstChild(n), P.TubeLight)
	end
	for _, l in CollectionService:GetTagged("HG_CanopyLight") do
		if l:IsA("Light") then
			remember(l, "R6_OrigLightColor", l.Color)
			l.Color = P.TubeLight
		end
	end
	-- fascia lamps: small warm lights just outside the band so the lettering reads from the road at night.
	-- Tagged HG_CanopyLight (after the recolour above), so the station light switch turns them off too.
	local midY = pos.Y + (0.18 + 1.28) / 2 * S
	local outZ = (6.094 + 0.27 + 0.1) * S + 2.2
	local outX = (9.07 + 0.27 + 0.1) * S + 2.2
	local lamps = {
		Vector3.new(-14, midY, -outZ), Vector3.new(0, midY, -outZ), Vector3.new(14, midY, -outZ),
		Vector3.new(0, midY, outZ), Vector3.new(-outX, midY, 0), Vector3.new(outX, midY, 0),
	}
	for i, off in lamps do
		local holder = deco({ Name = "FasciaLamp_" .. i, Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(pos + off) }, f)
		local l = new("PointLight", { Color = rgb(236, 196, 140), Range = 18, Brightness = 1.5, Shadows = false }, holder)
		CollectionService:AddTag(l, "HG_CanopyLight")
	end
	-- the JATOT roof sign: the new lip hides the bottom of its letters, so lift it and give it longer posts
	local sign = workspace.GasStation:FindFirstChild("JatotSign") :: Model?
	if sign then
		local lift = (pos.Y + (1.23 + 0.27) * S + 0.6) - (sign:GetBoundingBox().Position.Y - sign:GetExtentsSize().Y / 2)
		if lift > 0 and sign:GetAttribute("R6_OrigPivot") == nil then
			remember(sign, "R6_OrigPivot", sign:GetPivot())
			sign:PivotTo(sign:GetPivot() + Vector3.new(0, lift, 0))
		end
		for _, post in sign:GetChildren() do
			if post:IsA("BasePart") and post.Name == "Post" then
				local top = post.Position.Y - post.Size.Y / 2
				local bottom = mesh.Position.Y + mesh.Size.Y / 2
				if top > bottom + 0.05 then
					deco({
						Name = "SignPostExtension",
						Material = Enum.Material.Metal,
						Color = P.Soot,
						Size = Vector3.new(post.Size.X * 0.8, top - bottom, post.Size.Z * 0.8),
						CFrame = CFrame.new(post.Position.X, (top + bottom) / 2, post.Position.Z),
						CastShadow = true,
					}, f)
				end
			end
		end
	end
	-- two hanging boards over the island ends, readable from both lanes
	local underside = mesh.Position.Y - mesh.Size.Y / 2
	local boards = {
		{ z = -27.5, title = "BAWAL MANIGARILYO", sub = "[NO SMOKING]" },
		{ z = -51.5, title = "PATAYIN ANG MAKINA", sub = "[ENGINE OFF]" },
	}
	for i, bd in boards do
		local y = 12.4
		local board = deco({
			Name = "HangingBoard_" .. i,
			Color = P.Cream,
			Size = Vector3.new(5.6, 1.7, 0.12),
			CFrame = CFrame.new(0, y, bd.z),
			CastShadow = true,
		}, f)
		grime(board, { Enum.NormalId.Front, Enum.NormalId.Back }, 0.5)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local g = surface(board, face, 50)
			local bg = box(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = P.Cream })
			new("UIStroke", { Color = P.Oxide, Thickness = 8, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, bg)
			box(bg, { Position = UDim2.fromScale(0.03, 0.08), Size = UDim2.fromScale(0.94, 0.06), BackgroundColor3 = P.Oxide })
			label(bg, bd.title, { Position = UDim2.fromScale(0.04, 0.17), Size = UDim2.fromScale(0.92, 0.5), FontFace = FONT.Brand, TextColor3 = P.Oxide })
			label(bg, bd.sub, { Position = UDim2.fromScale(0.04, 0.66), Size = UDim2.fromScale(0.92, 0.26), TextColor3 = P.Ink })
			wear(bg, i * 13 + face.Value, 7)
		end
		for _, dx in { -2.3, 2.3 } do
			local top, bot = underside, y + 0.85
			deco({
				Name = "Chain",
				Material = Enum.Material.Metal,
				Color = rgb(70, 66, 60),
				Size = Vector3.new(0.06, top - bot, 0.06),
				CFrame = CFrame.new(dx, (top + bot) / 2, bd.z),
			}, f)
		end
	end
end

-- ---------------------------------------------------------------- pumps
-- Screen SurfaceGui layout behind the PumpFace frame (fractions of the screen, X from the left, Y from the top):
-- top window y 0..0.47, mid rail 0.48..0.55, counters y 0.56..0.98 split at x 0.485..0.515.
local LAYOUT = {
	Title = { UDim2.fromScale(0.03, 0.03), UDim2.fromScale(0.3, 0.13), Enum.TextXAlignment.Left },
	State = { UDim2.fromScale(0.35, 0.03), UDim2.fromScale(0.62, 0.13), Enum.TextXAlignment.Right },
	Main = { UDim2.fromScale(0.03, 0.19), UDim2.fromScale(0.94, 0.25), Enum.TextXAlignment.Center },
}

local function relayoutScreen(screen: BasePart, index: number)
	local display = screen:FindFirstChild("Display") :: SurfaceGui?
	if not display then
		return
	end
	paint(screen, P.AmberGlass)
	for name, l in LAYOUT do
		local t = display:FindFirstChild(name) :: TextLabel?
		if t then
			remember(t, "R6_OrigPos", t.Position)
			remember(t, "R6_OrigSize", t.Size)
			remember(t, "R6_OrigXAlign", t.TextXAlignment.Name)
			t.Position, t.Size, t.TextXAlignment = l[1], l[2], l[3]
		end
	end
	local title = display:FindFirstChild("Title") :: TextLabel?
	if title then
		remember(title, "R6_OrigTextColor", title.TextColor3)
		remember(title, "R6_OrigFont", title.Font.Name)
		title.FontFace = FONT.Mono
		title.TextColor3 = P.AmberDim
		title.Text = "BOMBA " .. index
	end
	local meter = display:FindFirstChild("Meter") :: TextLabel?
	if meter then
		remember(meter, "R6_OrigVisible", meter.Visible)
		meter.Visible = false
	end
	for _, n in { "Peso", "Litre", "PesoCap", "LitreCap" } do
		local old = display:FindFirstChild(n)
		if old then
			old:Destroy()
		end
	end
	local function counter(name: string, cap: string, x: number, sample: string)
		local c = label(display, cap, {
			Name = name .. "Cap",
			Position = UDim2.fromScale(x, 0.575),
			Size = UDim2.fromScale(0.44, 0.09),
			FontFace = FONT.Stencil,
			TextColor3 = P.AmberDim,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		c:SetAttribute("R6_New", true)
		local v = label(display, sample, {
			Name = name,
			Position = UDim2.fromScale(x, 0.66),
			Size = UDim2.fromScale(0.44, 0.3),
			FontFace = FONT.Mono,
			TextColor3 = P.Amber,
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		v:SetAttribute("R6_New", true)
	end
	counter("Peso", "HALAGA ₱", 0.03, "0.00")
	counter("Litre", "LITRO", 0.53, "0.000")
end

local function pumps(root: Folder)
	local f = new("Folder", { Name = "Pumps" }, root)
	for _, m in CollectionService:GetTagged("J_FuelPump") do
		if not (m:IsA("Model") and m:IsDescendantOf(workspace)) then
			continue
		end
		local index = m:GetAttribute("PumpIndex") or 0
		local body = m:FindFirstChild("Body") :: BasePart?
		paint(body, P.PumpRed)
		if body and not body:FindFirstChild("R6_Grime") then
			grime(body, { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }, 0.72)
		end
		paint(m:FindFirstChild("Kick"), P.Soot)
		paint(m:FindFirstChild("Base"), P.Charcoal)
		paint(m:FindFirstChild("Stripe"), P.Mustard)
		paint(m:FindFirstChild("Bezel"), P.Soot)
		local header = m:FindFirstChild("Header") :: BasePart?
		paint(header, P.Cream)
		if header then
			if not header:FindFirstChild("R6_Grime") then
				grime(header, { Enum.NormalId.Front, Enum.NormalId.Back }, 0.7)
			end
			for _, d in header:GetDescendants() do
				if d:IsA("TextLabel") then
					remember(d, "R6_OrigTextColor", d.TextColor3)
					remember(d, "R6_OrigFont", d.Font.Name)
					d.TextColor3 = P.Oxide
					d.FontFace = FONT.Brand
				end
			end
		end
		local screen = m:FindFirstChild("Screen") :: BasePart?
		if screen then
			relayoutScreen(screen, index)
			place(f, "PumpFace", screen.CFrame * CFrame.new(0, 0, -screen.Size.Z / 2), "PumpFace_" .. index)
		end
	end
end

-- ---------------------------------------------------------------- island
local function island(root: Folder)
	local isl = workspace:FindFirstChild("FuelPumps") and workspace.FuelPumps:FindFirstChild("ForecourtIsland")
	local f = new("Folder", { Name = "Island" }, root)
	if isl then
		for _, p in isl:GetChildren() do
			if p.Name == "Bollard" or p.Name == "CautionEdge" or p.Name == "AttendantSign" then
				paint(p, P.Mustard)
			elseif p.Name == "BollardBand" then
				paint(p, P.Soot)
			elseif p.Name == "AttendantStand" then
				paint(p, P.Petrol)
			elseif p.Name == "OilStain" and p:IsA("BasePart") then
				remember(p, "R6_OrigTransparency", p.Transparency)
				p.Transparency = 1
			end
		end
	end
	-- just above the lot's joint lines (top y 0.23) and puddles (0.24)
	local pos = Vector3.new(0, 0.236, -39)
	local cf = CFrame.lookAt(pos, pos + Vector3.new(0, 0, -1))
	place(f, "IslandRing", cf)
	local stains = place(f, "OilStains", cf + Vector3.new(0, 0.003, 0))
	for _, d in stains:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = 0.25
		end
	end
end

-- ---------------------------------------------------------------- price board
local function priceRow(card: SurfaceGui, price: number)
	local bg = box(card, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local digits = string.format("%05.2f", price):gsub("%.", "")
	local n = #digits
	local w, gap = 0.2, 0.035
	local x0 = (1 - (n * w + (n - 1) * gap) - 0.04) / 2
	for i = 1, n do
		local x = x0 + (i - 1) * (w + gap) + (i > n - 2 and 0.04 or 0)
		local tile = box(bg, { Position = UDim2.fromScale(x, 0.06), Size = UDim2.fromScale(w, 0.88), BackgroundColor3 = P.Tile })
		new("UICorner", { CornerRadius = UDim.new(0.06, 0) }, tile)
		label(tile, digits:sub(i, i), { Size = UDim2.fromScale(1, 1), FontFace = FONT.Stencil, TextColor3 = P.Cream })
		box(tile, { Position = UDim2.fromScale(0, 0.49), Size = UDim2.fromScale(1, 0.025), BackgroundColor3 = P.Charcoal, ZIndex = 2 })
	end
	-- the decimal point, painted on the slot between the peso and centavo tiles
	local dotX = x0 + (n - 2) * (w + gap) - gap / 2 + 0.02
	local dot = box(bg, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(dotX, 0.82), Size = UDim2.fromScale(0.03, 0.09), BackgroundColor3 = P.Cream })
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
end

local function priceBoard(root: Folder)
	local f = new("Folder", { Name = "PriceBoard" }, root)
	-- on the lot's front edge, west of the canopy, turned a little toward the west entrance
	local pos = Vector3.new(-27, 0.2, -86)
	local m = place(f, "PriceBoard", CFrame.lookAt(pos, pos + Vector3.new(-0.3, 0, -1).Unit))
	local _, head = noteCard(f, "Board_Head", m, "head")
	label(box(head, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }), "PRESYO NGAYON", {
		Size = UDim2.fromScale(1, 1),
		FontFace = FONT.Brand,
		TextColor3 = P.Cream,
	})
	local order = { "Unleaded", "Premium", "Regular" }
	for i, id in order do
		local def = FuelTypes.def[id]
		if def then
			local _, name = noteCard(f, "Board_Name" .. i, m, "name" .. i, "name_size")
			label(name, def.label, { Size = UDim2.fromScale(0.94, 0.8), Position = UDim2.fromScale(0.03, 0.1), FontFace = FONT.Stencil, TextColor3 = def.textColor })
			local tilesCard, tiles = noteCard(f, "Board_Tiles" .. i, m, "tiles" .. i, "tiles_size")
			tilesCard:SetAttribute("Fuel", id)
			priceRow(tiles, def.price)
		end
	end
	-- a small lamp under the GI cap so the prices read at night (switched with the canopy lights)
	local lampPos = (m:GetPivot() * CFrame.new(0, 4.1 * S, -0.7 * S)).Position
	local aim = (m:GetPivot() * CFrame.new(0, 2.9 * S, 0)).Position
	local lamp = deco({ Name = "BoardLamp", Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.lookAt(lampPos, aim) }, f)
	local spot = new("SpotLight", { Face = Enum.NormalId.Front, Angle = 70, Range = 14, Brightness = 2.2, Color = rgb(236, 210, 160), Shadows = false }, lamp)
	CollectionService:AddTag(spot, "HG_CanopyLight")
	local _, foot = noteCard(f, "Board_Foot", m, "foot")
	label(foot, "BAWAT LITRO <i>[per litre]</i>", { Size = UDim2.fromScale(1, 1), TextColor3 = P.Ink })
	-- the back of the board (plain white) gets a hand-painted line
	local board = m:GetPivot() * CFrame.new(0, (2.05 + 0.95) * S, 0.03 * S)
	local back = deco({ Name = "Board_Back", Transparency = 1, Size = Vector3.new(1.6 * S, 0.5 * S, 0.02), CFrame = board * CFrame.Angles(0, math.pi, 0) }, f)
	label(surface(back, Enum.NormalId.Front, 40), "JATOT · BUKAS 24 ORAS", { Size = UDim2.fromScale(1, 1), FontFace = FONT.Hand, TextColor3 = P.Oxide })
end

-- ---------------------------------------------------------------- run
local function restore()
	local roots = { workspace:FindFirstChild("GasStation"), workspace:FindFirstChild("FuelPumps") }
	for _, l in CollectionService:GetTagged("HG_CanopyLight") do
		table.insert(roots, l)
	end
	for _, r in roots do
		if not r then
			continue
		end
		local list = r:GetDescendants()
		table.insert(list, r)
		for _, d in list do
			local a = d:GetAttributes()
			if a.R6_New then
				d:Destroy()
				continue
			end
			if d.Name == "R6_Grime" and d:IsA("Texture") then
				d:Destroy()
				continue
			end
			if a.R6_OrigColor ~= nil then
				(d :: any).Color = a.R6_OrigColor
			end
			if a.R6_OrigMaterial ~= nil then
				(d :: any).Material = (Enum.Material :: any)[a.R6_OrigMaterial]
			end
			if a.R6_OrigTransparency ~= nil then
				(d :: any).Transparency = a.R6_OrigTransparency
			end
			if a.R6_OrigLightColor ~= nil then
				(d :: any).Color = a.R6_OrigLightColor
			end
			if a.R6_OrigPivot ~= nil then
				(d :: any):PivotTo(a.R6_OrigPivot)
			end
			if a.R6_OrigTextColor ~= nil then
				(d :: any).TextColor3 = a.R6_OrigTextColor
			end
			if a.R6_OrigFont ~= nil then
				(d :: any).Font = (Enum.Font :: any)[a.R6_OrigFont]
			end
			if a.R6_OrigPos ~= nil then
				(d :: any).Position = a.R6_OrigPos
			end
			if a.R6_OrigSize ~= nil then
				(d :: any).Size = a.R6_OrigSize
			end
			if a.R6_OrigXAlign ~= nil then
				(d :: any).TextXAlignment = (Enum.TextXAlignment :: any)[a.R6_OrigXAlign]
			end
			if a.R6_OrigVisible ~= nil then
				(d :: any).Visible = a.R6_OrigVisible
			end
			for k in a do
				if string.sub(k, 1, 7) == "R6_Orig" then
					d:SetAttribute(k, nil)
				end
			end
			if d.Name == "Title" and d:IsA("TextLabel") and d.Parent and d.Parent.Name == "Display" then
				local m = d:FindFirstAncestorWhichIsA("Model")
				local idx = m and m:GetAttribute("PumpIndex")
				if idx then
					d.Text = "PUMP " .. idx
				end
			end
		end
	end
end

function Forecourt.remove()
	local gs = workspace:FindFirstChild("GasStation")
	local old = gs and gs:FindFirstChild(FOLDER)
	if old then
		old:Destroy()
	end
	restore()
end

function Forecourt.build()
	lib()
	local gs = workspace:WaitForChild("GasStation")
	local old = gs:FindFirstChild(FOLDER)
	if old then
		old:Destroy()
	end
	local root = new("Folder", { Name = FOLDER }, nil)
	root:SetAttribute("Phase", "R6")
	canopy(root)
	pumps(root)
	island(root)
	priceBoard(root)
	root.Parent = gs
	return root
end

return Forecourt
