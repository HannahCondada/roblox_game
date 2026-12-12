-- JATOT R4 - store exterior retrofit (edit-time only). (ServerStorage.HG_Tools.RetrofitBuilder)
--
--   require(game.ServerStorage.HG_Tools.RetrofitBuilder).build()    -- (re)build, safe to run again
--   require(game.ServerStorage.HG_Tools.RetrofitBuilder).remove()   -- undo everything R4 did
--   Both also run the R5 interior (HG_Tools.InteriorBuilder) when it is there, so one call covers R4 and R5.
--
-- Everything goes into Workspace.ConvenienceStore.Retrofit, so it can be removed in one step.
-- Rules (docs/redesign/ART_DIRECTION.md section 5): the store models, positions, scripts, tags and attributes stay.
--  * The Blender props (ServerStorage.JATOT_Retrofit, made by RetrofitImporter) are modelled in the store's frame:
--    each is placed with PivotTo(store pivot).
--  * RustyAwning is replaced by the GI-sheet awning: it is moved (not deleted) to ServerStorage.R4_Backup.
--  * The walls get a two-tone paint job as thin skin parts: aged cream over an oxide-red band, a mustard pinstripe
--    and a soot skirting. EastWallSkin is only recoloured; its old colours are kept as attributes R4_OrigColor.
--  * Hand-painted lettering is SurfaceGui text on thin parts at the props' notes (so R7 can change it later).

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Modules.Config)

local S = Config.STUDS_PER_M
local GRIME = "rbxassetid://102748339198227" -- the wall grime texture EastWallSkin already uses

local rgb = Color3.fromRGB
local P = {
	Charcoal = rgb(22, 22, 20),
	Soot = rgb(38, 36, 33),
	Cream = rgb(214, 204, 178),
	Mustard = rgb(201, 156, 52),
	Oxide = rgb(142, 46, 36),
	Petrol = rgb(44, 70, 92),
	Rust = rgb(112, 62, 34),
	Paper = rgb(228, 220, 198),
	Ink = rgb(34, 28, 22),
}

local FONT = {
	Brand = Font.new("rbxasset://fonts/families/Bangers.json"),
	Hand = Font.new("rbxasset://fonts/families/PermanentMarker.json"),
	Stencil = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
}

local Builder = {}

local function store(): Folder
	return workspace:WaitForChild("ConvenienceStore") :: Folder
end

local function storePivot(): CFrame
	return (store():WaitForChild("Store") :: Model):GetPivot()
end

-- Blender store-frame metres -> world position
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

-- ---------------------------------------------------------------- wall skins
-- a box between two Blender corners (metres, store frame), coloured, with the shared grime texture
local function skin(parent: Instance, name: string, a: Vector3, b: Vector3, color: Color3, face: Enum.NormalId?, grime: boolean?)
	local p1, p2 = B(a.X, a.Y, a.Z), B(b.X, b.Y, b.Z)
	local lo, hi = p1:Min(p2), p1:Max(p2)
	local part = new("Part", {
		Name = name,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Material = Enum.Material.Concrete,
		Color = color,
		Size = hi - lo,
		CFrame = CFrame.new((lo + hi) / 2),
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	}, parent)
	if grime ~= false and face then
		new("Texture", {
			Texture = GRIME,
			Face = face,
			StudsPerTileU = 9,
			StudsPerTileV = 4.5,
			Transparency = 0.5,
		}, part)
	end
	return part
end

local V = Vector3.new
local FRONT = Enum.NormalId.Front -- world -Z (the store's street side)
local WEST = Enum.NormalId.Left -- world -X (Blender +X)
local BACK = Enum.NormalId.Back -- world +Z

local BAND_FRONT = 1.08 -- m above ground: the window sill line on the front
local BAND_SIDE = (4.35 - 0.2) / S -- the sides match the top of EastWallSkin.Lower (Y 4.35)
local ROOF = 3.38
local SK = 0.12 -- skirting height (m)

local function paintWalls(root: Folder)
	local f = new("Folder", { Name = "WallPaint" }, root)
	local y0, y1 = -4.1, -4.115 -- front skin: from the wall face out 1.5 cm
	local ys = -4.125 -- pinstripe / skirting sit 1 cm proud of the skin
	-- front lower band (oxide), split around the sari-sari window backing and the door gap
	for i, r in { { -6.1, -5.83, BAND_FRONT }, { -5.83, -4.37, 1.04 }, { -4.37, -4.24, BAND_FRONT }, { -2.76, 6.16, BAND_FRONT } } do
		skin(f, "FrontBand" .. i, V(r[1], y0, 0.15), V(r[2], y1, r[3]), P.Oxide, FRONT)
	end
	-- front upper (cream): pillars and the strips above the door and the windows
	for i, r in {
		{ -6.1, -5.83, BAND_FRONT, ROOF }, -- beside the sari-sari window
		{ -4.37, -4.24, BAND_FRONT, ROOF },
		{ -5.83, -4.37, 2.56, ROOF }, -- above the sari-sari sign
		{ -4.24, -2.76, 2.52, ROOF }, -- above the door
		{ -2.76, -2.44, BAND_FRONT, ROOF }, -- pillar between door and windows
		{ -2.44, 5.44, 2.77, ROOF }, -- above the windows
		{ 5.44, 6.16, BAND_FRONT, ROOF }, -- west corner pillar
	} do
		skin(f, "FrontUpper" .. i, V(r[1], y0, r[3]), V(r[2], y1, r[4]), P.Cream, FRONT)
	end
	-- pinstripe and skirting (not across the sari-sari window)
	for i, r in { { -6.1, -5.83 }, { -4.37, -4.24 }, { -2.76, 6.17 } } do
		skin(f, "FrontStripe" .. i, V(r[1], y0, BAND_FRONT - 0.02), V(r[2], ys, BAND_FRONT + 0.02), P.Mustard, nil, false)
		skin(f, "FrontSkirt" .. i, V(r[1], y0, 0.15), V(r[2], ys, 0.15 + SK), P.Soot, FRONT)
	end
	skin(f, "FrontSkirt4", V(-5.83, y0, 0.15), V(-4.37, ys, 0.15 + SK), P.Soot, FRONT)

	-- west wall (Blender +X): band over the green wainscot, stripe, skirting
	local x0, x1, xs = 6.1, 6.16, 6.17
	skin(f, "WestBand", V(x0, -4.1, 0.15), V(x1, 4.16, BAND_SIDE), P.Oxide, WEST)
	skin(f, "WestStripe", V(x0, -4.1, BAND_SIDE - 0.02), V(xs, 4.17, BAND_SIDE + 0.02), P.Mustard, nil, false)
	skin(f, "WestSkirt", V(x0, -4.1, 0.15), V(xs, 4.17, 0.15 + SK), P.Soot, WEST)
	-- back wall (Blender +Y)
	local b0, b1, bs = 4.1, 4.16, 4.17
	skin(f, "BackBand", V(-6.1, b0, 0.15), V(6.16, b1, BAND_SIDE), P.Oxide, BACK)
	skin(f, "BackStripe", V(-6.1, b0, BAND_SIDE - 0.02), V(6.17, bs, BAND_SIDE + 0.02), P.Mustard, nil, false)
	skin(f, "BackSkirt", V(-6.1, b0, 0.15), V(6.17, bs, 0.15 + SK), P.Soot, BACK)

	-- east: recolour the existing EastWallSkin, and add the stripe on its face
	local east = store():FindFirstChild("EastWallSkin")
	if east then
		for name, col in { Lower = P.Oxide, Upper = P.Cream, FrontCap = P.Cream } do
			local part = east:FindFirstChild(name) :: BasePart?
			if part then
				if part:GetAttribute("R4_OrigColor") == nil then
					part:SetAttribute("R4_OrigColor", part.Color)
				end
				part.Color = col
			end
		end
		local lower = east:FindFirstChild("Lower") :: BasePart?
		if lower then
			local top = lower.Position.Y + lower.Size.Y / 2
			local xo = lower.Position.X + lower.Size.X / 2
			local zf, zb = lower.Position.Z - lower.Size.Z / 2, lower.Position.Z + lower.Size.Z / 2
			new("Part", {
				Name = "EastStripe",
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Material = Enum.Material.Concrete,
				Color = P.Mustard,
				Size = Vector3.new(0.06, 0.13, zb - zf),
				CFrame = CFrame.new(xo + 0.02, top, (zf + zb) / 2),
			}, f)
			new("Part", {
				Name = "EastSkirt",
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
				Material = Enum.Material.Concrete,
				Color = P.Soot,
				Size = Vector3.new(0.06, SK * S, zb - zf),
				CFrame = CFrame.new(xo + 0.02, lower.Position.Y - lower.Size.Y / 2 + SK * S / 2, (zf + zb) / 2),
			}, f)
			-- the front corner of the east skin: a band piece so the oxide wraps the corner
			local cap = east:FindFirstChild("FrontCap") :: BasePart?
			if cap then
				local bandH = top - (cap.Position.Y - cap.Size.Y / 2)
				new("Part", {
					Name = "EastCornerBand",
					Anchored = true,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
					Material = Enum.Material.Concrete,
					Color = P.Oxide,
					Size = Vector3.new(cap.Size.X, bandH, 0.05),
					CFrame = CFrame.new(cap.Position.X, top - bandH / 2, cap.Position.Z - cap.Size.Z / 2 - 0.025),
				}, f)
			end
		end
	end
end

-- ---------------------------------------------------------------- painted lettering
-- a thin part at a note, facing out of the wall; returns the SurfaceGui
local function face(parent: Instance, name: string, model: Model, note: string, side: Enum.NormalId, opts: { [string]: any }?)
	local pos = model:GetAttribute("N_" .. note) :: Vector3
	local o = opts or {}
	local size = model:GetAttribute("N_" .. (o.sizeNote or (note .. "_size"))) :: Vector3
	assert(pos and size, "missing note " .. note .. " on " .. model.Name)
	local world = model:GetPivot():PointToWorldSpace(pos)
	local thick = o.thick or 0.04
	local partSize = (side == Enum.NormalId.Front or side == Enum.NormalId.Back) and Vector3.new(size.X, size.Y, thick)
		or Vector3.new(thick, size.Y, size.X)
	local part = new("Part", {
		Name = name,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Material = o.material or Enum.Material.SmoothPlastic,
		Color = o.color or P.Paper,
		Transparency = o.transparency or 1,
		Size = partSize,
		CFrame = CFrame.new(world),
	}, parent)
	local guis = {}
	for _, s in o.sides or { side } do
		table.insert(guis, new("SurfaceGui", {
			Name = "Paint",
			Face = s,
			SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
			PixelsPerStud = 60,
			LightInfluence = 1,
			MaxDistance = 160,
			ClipsDescendants = true,
		}, part))
	end
	return part, guis
end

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

local function round(inst: Instance, r: number?)
	new("UICorner", { CornerRadius = UDim.new(r or 1, 0) }, inst)
end

local function stroke(inst: Instance, col: Color3, th: number, tr: number?)
	new("UIStroke", { Color = col, Thickness = th, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual }, inst)
end

-- worn paint: a few pale blotches over a painted area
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
		round(w, 0.5)
	end
end

local function paintKolaTropa(root: Instance, m: Model)
	local _, guis = face(root, "KolaTropa_Paint", m, "face", WEST)
	local g = guis[1]
	local bg = box(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(160, 40, 34), BackgroundTransparency = 0.08 })
	box(bg, { Position = UDim2.fromScale(0, 0.84), Size = UDim2.fromScale(1, 0.16), BackgroundColor3 = P.Mustard, BackgroundTransparency = 0.05 })
	local cap = box(bg, { -- a painted bottle cap
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.13, 0.45),
		Size = UDim2.fromScale(0.17, 0.7),
		BackgroundColor3 = P.Cream,
		ZIndex = 2,
	})
	round(cap)
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, cap)
	stroke(cap, P.Mustard, 6)
	label(cap, "KT", { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1), FontFace = FONT.Brand, TextColor3 = rgb(160, 40, 34), ZIndex = 3 })
	local t = label(bg, "KOLA TROPA", {
		Position = UDim2.fromScale(0.26, 0.04),
		Size = UDim2.fromScale(0.72, 0.5),
		FontFace = FONT.Brand,
		TextColor3 = P.Cream,
		ZIndex = 3,
	})
	stroke(t, P.Ink, 4)
	label(bg, "Malamig! Pang-tropa! <i>[Ice cold! For the gang!]</i>", {
		Position = UDim2.fromScale(0.27, 0.54),
		Size = UDim2.fromScale(0.7, 0.26),
		TextColor3 = P.Cream,
		ZIndex = 3,
	})
	label(bg, "₱15 LANG · DITO NA!", { Position = UDim2.fromScale(0.05, 0.85), Size = UDim2.fromScale(0.9, 0.14), TextColor3 = P.Ink, ZIndex = 3 })
	wear(bg, 31, 9)
end

local function paintNoSmoking(root: Instance, m: Model)
	local _, guis = face(root, "NoSmoking_Paint", m, "face", FRONT, { sides = { FRONT, BACK } })
	for _, g in guis do
		local bg = box(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = P.Paper })
		stroke(bg, rgb(160, 40, 34), 6)
		local icon = box(bg, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.11, 0.5),
			Size = UDim2.fromScale(0.8, 0.8),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			BackgroundTransparency = 1,
		})
		round(icon)
		stroke(icon, rgb(160, 40, 34), 5)
		box(icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.7, 0.16), BackgroundColor3 = P.Ink })
		box(icon, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 0.1), Rotation = 45, BackgroundColor3 = rgb(160, 40, 34), ZIndex = 2 })
		label(bg, "BAWAL MANIGARILYO", { Position = UDim2.fromScale(0.22, 0.06), Size = UDim2.fromScale(0.76, 0.52), FontFace = FONT.Stencil, TextColor3 = rgb(160, 40, 34) })
		label(bg, "NO SMOKING · PATAYIN ANG MAKINA", { Position = UDim2.fromScale(0.22, 0.58), Size = UDim2.fromScale(0.76, 0.34), FontFace = FONT.Stencil, TextColor3 = P.Ink })
		wear(bg, 17, 5)
	end
end

local function paintLoad(root: Instance, m: Model)
	local _, guis = face(root, "Load_Paint", m, "face", FRONT)
	local g = guis[1]
	local bg = box(g, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local list = box(bg, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }) -- the words only (wear sits beside it)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0.02, 0) }, list)
	for i, w in { { "LOAD", rgb(160, 40, 34) }, { "YELO", P.Petrol }, { "KAPE", rgb(112, 62, 34) }, { "PAN", rgb(60, 110, 64) } } do
		label(list, w[1], { LayoutOrder = i, Size = UDim2.fromScale(1, 0.235), TextColor3 = w[2], FontFace = FONT.Hand })
	end
	wear(bg, 5, 4)
end

local function paintSariSari(root: Instance, m: Model)
	local _, guis = face(root, "SariSari_Paint", m, "sign_face", FRONT, { sizeNote = "sign_size" })
	label(guis[1], "SARI-SARI · TINGI-TINGI", { Size = UDim2.fromScale(1, 1), TextColor3 = P.Cream, FontFace = FONT.Hand })
end

local function paintCooler(root: Instance, m: Model)
	local _, guis = face(root, "Cooler_Paint", m, "face", FRONT)
	label(guis[1], "YELO · ICE", { Size = UDim2.fromScale(1, 1), TextColor3 = P.Petrol, FontFace = FONT.Hand })
end

-- the tarpaulin itself: a real part (so the design can be swapped later), on the TarpFrame battens
local function tarp(root: Instance, m: Model)
	local part, guis = face(root, "Tarp_LakasKape", m, "face", Enum.NormalId.Right, {
		transparency = 0,
		material = Enum.Material.Fabric,
		color = rgb(236, 232, 220),
		thick = 0.05,
	})
	part.CastShadow = true
	local g = guis[1]
	local bg = box(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(120, 40, 26) })
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(255, 230, 200), rgb(170, 120, 100)) }, bg)
	box(bg, { Position = UDim2.fromScale(0, 0.8), Size = UDim2.fromScale(1, 0.2), BackgroundColor3 = P.Mustard })
	-- a steaming mug
	local mug = box(bg, { Position = UDim2.fromScale(0.05, 0.22), Size = UDim2.fromScale(0.2, 0.5), BackgroundColor3 = P.Cream, ZIndex = 2 })
	round(mug, 0.12)
	box(mug, { Position = UDim2.fromScale(0.08, 0.06), Size = UDim2.fromScale(0.84, 0.18), BackgroundColor3 = rgb(70, 40, 24), ZIndex = 3 })
	local handle = box(bg, { Position = UDim2.fromScale(0.235, 0.32), Size = UDim2.fromScale(0.06, 0.24), BackgroundTransparency = 1, ZIndex = 2 })
	round(handle, 0.5)
	stroke(handle, P.Cream, 8)
	for i = 0, 2 do
		local st = box(bg, { Position = UDim2.fromScale(0.08 + i * 0.05, 0.05), Size = UDim2.fromScale(0.02, 0.14), BackgroundColor3 = P.Cream, BackgroundTransparency = 0.45, Rotation = (i - 1) * 12 })
		round(st, 1)
	end
	local title = label(bg, "LAKAS 3-in-1", { Position = UDim2.fromScale(0.3, 0.05), Size = UDim2.fromScale(0.66, 0.36), FontFace = FONT.Brand, TextColor3 = P.Cream, ZIndex = 3 })
	stroke(title, rgb(60, 20, 12), 4)
	label(bg, "KAPE PARA SA PUYAT <i>[Coffee for the sleepless]</i>", { Position = UDim2.fromScale(0.3, 0.42), Size = UDim2.fromScale(0.66, 0.2), FontFace = FONT.Stencil, TextColor3 = P.Cream, ZIndex = 3 })
	local burst = box(bg, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.86, 0.68), Size = UDim2.fromScale(0.36, 0.36), SizeConstraint = Enum.SizeConstraint.RelativeYY, BackgroundColor3 = rgb(220, 190, 42), Rotation = -10, ZIndex = 4 })
	round(burst)
	label(burst, "₱8\nlang!", { Size = UDim2.fromScale(0.8, 0.8), Position = UDim2.fromScale(0.1, 0.1), FontFace = FONT.Brand, TextColor3 = rgb(160, 40, 34), ZIndex = 5 })
	label(bg, "Mabibili dito · Available here", { Position = UDim2.fromScale(0.04, 0.82), Size = UDim2.fromScale(0.6, 0.16), FontFace = FONT.Stencil, TextColor3 = P.Ink, ZIndex = 3 })
	-- creases where the tarp was folded
	for _, x in { 0.33, 0.66 } do
		box(bg, { Position = UDim2.fromScale(x, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.82, ZIndex = 8 })
	end
	box(bg, { Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.85, ZIndex = 8 })
	wear(bg, 77, 6)
end

-- ---------------------------------------------------------------- props
local NO_COLLIDE = { Bunting = true, SignKolaTropa = true, SignNoSmoking = true, SignLoad = true, TarpFrame = true, DrainGutter = true }

local function placeProps(root: Folder): { [string]: Model }
	local lib = ServerStorage:FindFirstChild("JATOT_Retrofit")
	assert(lib, "ServerStorage.JATOT_Retrofit is missing: run RetrofitImporter first")
	local pivot = storePivot()
	local placed = {}
	for _, t in lib:GetChildren() do
		if t:IsA("Model") then
			local m = t:Clone()
			m:PivotTo(pivot)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					if NO_COLLIDE[m.Name] then
						d.CanCollide = false
						d.CanQuery = false
					end
					if m.Name == "Bunting" then
						d.CastShadow = false
					end
				end
			end
			m.Parent = root
			placed[m.Name] = m
		end
	end
	return placed
end

-- The missing-person poster (a Workspace.Decorations.PaperSign model with Line=MissingPoster, Interact=Read) was
-- taped to the outside of the pillar the sari-sari window now covers. It keeps its interaction and is re-taped on
-- the outside of the front window glass, beside the door. (There is a second PaperSign, Line=WarningSign, on the
-- inside of the front wall; it is not touched.) The old pivot is kept as attribute R4_OrigPivot; remove() puts it back.
local PAPER_X, PAPER_Z = 4.4, 0.5 -- world X and Z of the poster paper (its height stays)

local function missingPoster(): Model?
	local deco = workspace:FindFirstChild("Decorations")
	if not deco then
		return nil
	end
	for _, m in deco:GetChildren() do
		if m:IsA("Model") and m.Name == "PaperSign" and m:GetAttribute("Line") == "MissingPoster" then
			return m
		end
	end
	return nil
end

local function movePaperSign()
	local ps = missingPoster()
	if not ps then
		return
	end
	if ps:GetAttribute("R4_OrigPivot") == nil then
		ps:SetAttribute("R4_OrigPivot", ps:GetPivot())
	end
	local orig = ps:GetAttribute("R4_OrigPivot") :: CFrame
	ps:PivotTo(orig)
	local paper = ps:FindFirstChildWhichIsA("BasePart")
	if paper then
		ps:PivotTo(orig + Vector3.new(PAPER_X - paper.Position.X, 0, PAPER_Z - paper.Position.Z))
	end
end

local function restorePaperSign()
	local deco = workspace:FindFirstChild("Decorations")
	for _, ps in (deco and deco:GetChildren() or {}) do
		local orig = ps:GetAttribute("R4_OrigPivot")
		if ps:IsA("Model") and typeof(orig) == "CFrame" then
			ps:PivotTo(orig)
			ps:SetAttribute("R4_OrigPivot", nil)
		end
	end
end

-- ---------------------------------------------------------------- build / remove
local function interior(): any?
	local m = script.Parent:FindFirstChild("InteriorBuilder")
	return m and require(m) :: any
end

function Builder.remove()
	local r5 = interior()
	if r5 then
		r5.remove()
	end
	local cs = store()
	local old = cs:FindFirstChild("Retrofit")
	if old then
		old:Destroy()
	end
	local backup = ServerStorage:FindFirstChild("R4_Backup")
	local aw = backup and backup:FindFirstChild("RustyAwning")
	if aw and not cs:FindFirstChild("RustyAwning") then
		aw.Parent = cs
	end
	restorePaperSign()
	local east = cs:FindFirstChild("EastWallSkin")
	if east then
		for _, part in east:GetChildren() do
			local c = part:GetAttribute("R4_OrigColor")
			if part:IsA("BasePart") and typeof(c) == "Color3" then
				part.Color = c
				part:SetAttribute("R4_OrigColor", nil)
			end
		end
	end
end

function Builder.build()
	local cs = store()
	local old = cs:FindFirstChild("Retrofit")
	if old then
		old:Destroy()
	end
	local root = new("Folder", { Name = "Retrofit" }, nil)
	root:SetAttribute("Phase", "R4")

	-- the old awning goes to a backup (not deleted)
	local aw = cs:FindFirstChild("RustyAwning")
	if aw then
		local backup = ServerStorage:FindFirstChild("R4_Backup") or new("Folder", { Name = "R4_Backup" }, ServerStorage)
		local prev = backup:FindFirstChild("RustyAwning")
		if prev then
			prev:Destroy()
		end
		aw.Parent = backup
	end

	local props = placeProps(root)
	paintWalls(root)
	restorePaperSign() -- undo any earlier move first, so a rebuild starts from the original spots
	movePaperSign()
	local paint = new("Folder", { Name = "Paint" }, root)
	if props.SignKolaTropa then
		paintKolaTropa(paint, props.SignKolaTropa)
	end
	if props.SignNoSmoking then
		paintNoSmoking(paint, props.SignNoSmoking)
	end
	if props.SignLoad then
		paintLoad(paint, props.SignLoad)
	end
	if props.SariSariWindow then
		paintSariSari(paint, props.SariSariWindow)
		-- a warm bulb inside the tindahan window (the store is open)
		local pos = props.SariSariWindow:GetPivot():PointToWorldSpace(props.SariSariWindow:GetAttribute("N_window_light"))
		local bulb = new("Part", {
			Name = "SariSariBulb",
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Transparency = 1,
			Size = Vector3.new(0.2, 0.2, 0.2),
			CFrame = CFrame.new(pos),
		}, paint)
		new("PointLight", { Color = rgb(255, 196, 130), Brightness = 0.8, Range = 7, Shadows = false }, bulb)
	end
	if props.IceCooler then
		paintCooler(paint, props.IceCooler)
	end
	if props.TarpFrame then
		tarp(paint, props.TarpFrame)
	end
	local r5 = interior()
	if r5 then
		r5.build(root)
	end
	root.Parent = cs
	return root
end

return Builder
