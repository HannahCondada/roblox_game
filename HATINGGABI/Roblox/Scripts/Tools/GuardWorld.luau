-- JATOT - places the Guard role's world (edit-time only). (ServerStorage.HG_Tools.GuardWorld)
--
--   require(game.ServerStorage.HG_Tools.GuardWorld).build()
--
-- Reads the templates in ServerStorage.JATOT_Guard (GRD_Guard.glb, made by Blender/Retrofit/build_guard.py and
-- cleaned by HG_Tools.RetrofitImporter) and rebuilds ONE folder, Workspace.GuardStation. Nothing else in the place is
-- edited, apart from two extra camera views in Map.CCTVViews (CAM7 rear yard, CAM8 parking).
-- Running it again replaces the folder. The game scripts (ServerScriptService.GuardSystems) find things by the
-- attribute "GuardId" and the folder they sit in.

local ServerStorage = game:GetService("ServerStorage")

local S = 3.3
local GROUND = 0.2
local B = {}

local function yaw(deg: number): CFrame
	return CFrame.Angles(0, math.rad(deg), 0)
end

-- Blender metres (asset frame) -> studs in the pivot frame
local function L(x: number, y: number, z: number): CFrame
	return CFrame.new(-x * S, z * S, y * S)
end

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local i = Instance.new(class)
	for k, v in props do
		(i :: any)[k] = v
	end
	i.Parent = parent
	return i
end

function B.build()
	local T = assert(ServerStorage:FindFirstChild("JATOT_Guard"), "run RetrofitImporter for the Guard category first")
	local old = workspace:FindFirstChild("GuardStation")
	if old then
		old:Destroy()
	end
	local root = new("Folder", { Name = "GuardStation" })
	local folders = {}
	for _, n in { "Rooms", "Electrical", "PerimeterLights", "Fence", "Gate", "Cameras", "Equipment", "Colliders", "Runtime" } do
		folders[n] = new("Folder", { Name = n }, root)
	end

	local GLOW = {
		GlowRed = Color3.fromRGB(255, 70, 50),
		GlowGreen = Color3.fromRGB(110, 240, 130),
		GlowWarm = Color3.fromRGB(255, 206, 140),
		GlowWhite = Color3.fromRGB(214, 228, 235),
	}
	local function place(name: string, cf: CFrame, folder: string, id: string): Model
		local m = (T:FindFirstChild(name) :: Model):Clone()
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanTouch = false
				p.Material = Enum.Material.SmoothPlastic
				for suffix, color in GLOW do
					if string.sub(p.Name, -#suffix) == suffix then
						p.Material = Enum.Material.Neon
						p.Color = color
						p.CastShadow = false
						if p:IsA("MeshPart") then
							p.TextureID = ""
						end
					end
				end
			end
		end
		m:PivotTo(cf)
		m.Name = id
		m:SetAttribute("GuardId", id)
		m:SetAttribute("Asset", name)
		m.Parent = folders[folder]
		return m
	end

	local function collider(name: string, cf: CFrame, size: Vector3, parent: Instance?): Part
		return new("Part", {
			Name = name,
			Size = size,
			CFrame = cf,
			Anchored = true,
			Transparency = 1,
			CanCollide = true,
			CanTouch = false,
			CastShadow = false,
			Material = Enum.Material.Concrete,
		}, parent or folders.Colliders)
	end

	-- box given in Blender metres inside an asset's frame (base at z0)
	local function box(name: string, base: CFrame, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, parent: Instance?)
		local cf = base * L((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		return collider(name, cf, Vector3.new((x1 - x0) * S, (z1 - z0) * S, (y1 - y0) * S), parent)
	end

	-- a swinging leaf: a Model whose pivot is the hinge, holding the mesh and (optionally) its own collider
	local function hinge(owner: Model, mesh: BasePart, at: CFrame, openAngle: number, size: Vector3?, offset: CFrame?): Model
		local m = new("Model", { Name = mesh.Name })
		mesh.Parent = m
		if size and offset then
			local c = collider("LeafCollider", at * offset, size, m)
			c:SetAttribute("LeafCollider", true)
		end
		m.WorldPivot = at
		m:SetAttribute("ClosedCF", at)
		m:SetAttribute("OpenAngle", openAngle)
		m.Parent = owner
		return m
	end

	local function sign(parent: Instance, cf: CFrame, size: Vector3, big: string, small: string)
		local p = new("Part", {
			Name = "Sign",
			Size = Vector3.new(size.X, size.Y, 0.05),
			CFrame = cf,
			Anchored = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			Transparency = 1,
		}, parent)
		local g = new("SurfaceGui", { Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 60, LightInfluence = 1, Brightness = 1 }, p)
		new("TextLabel", {
			Size = UDim2.fromScale(0.96, 0.6), Position = UDim2.fromScale(0.02, 0.04), BackgroundTransparency = 1, Text = big,
			FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold), TextScaled = true, TextColor3 = Color3.fromRGB(122, 30, 26),
		}, g)
		new("TextLabel", {
			Size = UDim2.fromScale(0.96, 0.3), Position = UDim2.fromScale(0.02, 0.64), BackgroundTransparency = 1, Text = small,
			FontFace = Font.new("rbxasset://fonts/families/Oswald.json"), TextScaled = true, TextColor3 = Color3.fromRGB(60, 56, 50),
		}, g)
	end

	local function lampOn(p: BasePart, props: { [string]: any }): Light
		local l = new(props.Class or "PointLight", { Name = props.Name or "Light" })
		props.Class, props.Name = nil, nil
		for k, v in props do
			(l :: any)[k] = v
		end
		l.Parent = p
		return l
	end

	-- =========================================================== Main Electrical Room (right of the store)
	local merCF = CFrame.new(42, GROUND, 36)
	local mer = place("ElectricalRoom", merCF, "Rooms", "ElectricalRoom")
	do
		local W, D, H = 2.5, 2.0, 2.9
		local t = 0.16
		box("MER_Floor", merCF, -W, W, -D, D, 0, 0.1)
		box("MER_FrontL", merCF, -W, -0.6, -D, -D + t, 0, H)
		box("MER_FrontR", merCF, 0.6, W, -D, -D + t, 0, H)
		box("MER_Lintel", merCF, -0.6, 0.6, -D, -D + t, 2.3, H)
		box("MER_Back", merCF, -W, W, D - t, D, 0, H)
		box("MER_SideA", merCF, -W, -W + t, -D, D, 0, H)
		box("MER_SideB", merCF, W - t, W, -D, D, 0, H)
		box("MER_Roof", merCF, -W - 0.35, W + 0.35, -D - 0.5, D + 0.3, H, H + 0.16)
		local doorMesh = mer:FindFirstChild("ElectricalRoom_Door") :: BasePart
		hinge(mer, doorMesh, merCF * L(-0.56, -1.96, 0.12), 100, Vector3.new(1.1 * S, 2.1 * S, 0.3), CFrame.new(-0.56 * S, 1.06 * S, 0))
		sign(mer, merCF * L(0, -2.052, 2.59), Vector3.new(1.42 * S, 0.28 * S, 0), "MAIN ELECTRICAL ROOM", "MAG-INGAT · MATAAS NA BOLTAHE")
		local tube = mer:FindFirstChild("ElectricalRoom_Tube_GlowWhite") :: BasePart
		lampOn(tube, { Name = "RoomLight", Range = 20, Brightness = 0.9, Color = Color3.fromRGB(205, 224, 220), Shadows = true })
		local bulb = mer:FindFirstChild("ElectricalRoom_Bulb_GlowWarm") :: BasePart
		lampOn(bulb, { Name = "DoorLight", Range = 16, Brightness = 0.8, Color = Color3.fromRGB(255, 196, 120) })
		local em = new("Part", { Name = "EmergencyLamp", Size = Vector3.new(0.7, 0.35, 0.35), CFrame = merCF * L(1.2, 1.78, 2.45), Anchored = true, CanCollide = false, Color = Color3.fromRGB(70, 20, 16), Material = Enum.Material.SmoothPlastic }, mer)
		lampOn(em, { Name = "EmergencyLight", Range = 18, Brightness = 1.1, Color = Color3.fromRGB(255, 70, 50), Enabled = false })
	end
	place("FuseboxA", merCF * L(-0.75, 1.84, 1.5), "Electrical", "FuseboxA")
	place("BreakerPanel", merCF * L(2.34, 0.35, 1.55) * yaw(-90), "Electrical", "BreakerPanel_Main")
	place("StorageCabinet", merCF * L(-2.06, -0.2, 0.1) * yaw(90), "Equipment", "StorageCabinet")
	place("FuseCarton", merCF * L(1.7, 1.5, 0.1) * yaw(20), "Equipment", "FuseCarton_Prop")
	place("MaintenanceGear", merCF * L(1.3, 1.55, 0.1), "Equipment", "MaintenanceGear_Prop")

	-- =========================================================== Rear Generator Room
	local genCF = CFrame.new(-30, GROUND, 56)
	local gen = place("GeneratorRoom", genCF, "Rooms", "GeneratorRoom")
	do
		local W, D = 3.2, 2.4
		local t = 0.16
		box("GEN_Floor", genCF, -W, W, -D, D, 0, 0.1)
		box("GEN_FrontL", genCF, -W, 0.88, -D, -D + t, 0, 2.8)
		box("GEN_FrontR", genCF, 2.32, W, -D, -D + t, 0, 2.8)
		box("GEN_Back", genCF, -W, W, D - t, D, 0, 2.6)
		box("GEN_SideA", genCF, -W, -W + t, -D, D, 0, 2.7)
		box("GEN_SideB", genCF, W - t, W, -D, D, 0, 2.7)
		box("GEN_Roof", genCF, -W - 0.1, W + 0.1, -D - 0.45, D + 0.4, 2.85, 2.98)
		local doorMesh = gen:FindFirstChild("GeneratorRoom_Door") :: BasePart
		hinge(gen, doorMesh, genCF * L(0.92, -2.32, 0.14), 100, Vector3.new(1.36 * S, 2.3 * S, 0.3), CFrame.new(-0.69 * S, 1.15 * S, 0))
		sign(gen, genCF * L(-1.2, -2.442, 2.37), Vector3.new(1.42 * S, 0.28 * S, 0), "GENERATOR ROOM", "BAWAL PUMASOK · GUARD LANG")
		local bulb = gen:FindFirstChild("GeneratorRoom_Bulb_GlowWarm") :: BasePart
		lampOn(bulb, { Name = "RoomLight", Range = 22, Brightness = 0.9, Color = Color3.fromRGB(255, 190, 112), Shadows = true })
		local em = new("Part", { Name = "EmergencyLamp", Size = Vector3.new(0.7, 0.35, 0.35), CFrame = genCF * L(0.6, 2.2, 2.35), Anchored = true, CanCollide = false, Color = Color3.fromRGB(70, 20, 16), Material = Enum.Material.SmoothPlastic }, gen)
		lampOn(em, { Name = "EmergencyLight", Range = 18, Brightness = 1.1, Color = Color3.fromRGB(255, 70, 50), Enabled = false })
	end
	place("FuseboxB", genCF * L(1.75, 2.24, 1.5), "Electrical", "FuseboxB")
	local generator = place("Generator", genCF * L(-1.0, 0.15, 0.1), "Electrical", "Generator")
	do
		local g = generator:GetPivot()
		box("GEN_Set", g, -1.25, 1.25, -0.45, 0.45, 0, 1.2)
		box("GEN_Tank", g, 0.84, 1.3, -0.04, 0.48, 1.2, 1.6)
		local ex = new("Attachment", { Name = "Exhaust" }, generator:FindFirstChild("Generator"))
		ex.WorldCFrame = g * L(0.2, 0.3, 2.15)
		new("ParticleEmitter", {
			Name = "Smoke", Enabled = false, Rate = 9, Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(2, 3.5),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 2.4) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
			Color = ColorSequence.new(Color3.fromRGB(58, 56, 54)), LightInfluence = 1, SpreadAngle = Vector2.new(12, 12),
		}, ex)
		generator:FindFirstChild("Generator_CableLoose").Transparency = 1
		generator:FindFirstChild("Generator_LampFault_GlowRed").Transparency = 1
	end
	local tankCF = CFrame.new(-14, GROUND, 58)
	place("FuelTank", tankCF, "Equipment", "FuelTank")
	box("FuelTank", tankCF, -0.95, 0.95, -0.5, 0.5, 0, 1.45)
	place("JerryCan", tankCF * L(0.5, -0.75, 0) * yaw(25), "Equipment", "JerryCan")

	-- =========================================================== sub panels
	place("BreakerPanel", CFrame.new(21.44, 5.0, 19) * yaw(-90), "Electrical", "BreakerPanel_Canopy")
	place("BreakerPanel", CFrame.new(-65.44, 5.0, 0.9) * yaw(-90), "Electrical", "BreakerPanel_CR")

	-- =========================================================== perimeter lights
	for _, d in {
		{ "Light_Entrance", 30, -80, 180 },
		{ "Light_Left", -52, -22, -90 },
		{ "Light_Right", 60, 14, 90 },
		{ "Light_Parking", 72, -12, 0 },
		{ "Light_RearStorage", -6, 46, 0 },
		{ "Light_Fence", 62, 66, 0 },
	} do
		local cf = CFrame.new(d[2], GROUND, d[3]) * yaw(d[4])
		local m = place("LightPost", cf, "PerimeterLights", d[1])
		collider(d[1], cf * CFrame.new(0, 9, 0), Vector3.new(1.1, 18, 1.1))
		local mesh = m:FindFirstChild("LightPost_Door") :: BasePart
		hinge(m, mesh, cf * L(-0.18, -0.32, 1.41), -115)
		local lamp = m:FindFirstChild("LightPost_Lamp_GlowWarm") :: BasePart
		-- a down-facing cone plus a soft fill so the box on the post can be read
		local at = new("Attachment", { Name = "LampPoint" }, lamp)
		at.WorldCFrame = cf * L(0, -1.05, 5.75) * CFrame.Angles(math.rad(-90), 0, 0)
		lampOn(at, { Class = "SpotLight", Name = "Cone", Range = 46, Angle = 105, Brightness = 2.2, Color = Color3.fromRGB(255, 208, 146), Face = Enum.NormalId.Front, Shadows = true })
		lampOn(lamp, { Name = "Fill", Range = 18, Brightness = 0.5, Color = Color3.fromRGB(255, 208, 146) })
	end

	-- =========================================================== side fences (chain link with two GI-sheet patches each)
	for side, x in { Left = -109, Right = 109 } do
		local out = side == "Left" and 90 or -90 -- the barbed arms lean outwards
		for i = 0, 12 do
			local z = 68.9 - i * 9.9
			local cf = CFrame.new(x, GROUND, z) * yaw(out)
			local sheet = i == 4 or i == 9
			local id = string.format("Fence_%s_%02d", side, i + 1)
			local good = place(sheet and "SheetPanel" or "FencePanel", cf, "Fence", id)
			if sheet or i == 2 or i == 7 then
				good:SetAttribute("Repairable", sheet and "sheet" or "mesh")
				local bad = place(sheet and "SheetPanelLoose" or "FencePanelLoose", cf, "Fence", id .. "_Loose")
				for _, p in bad:GetDescendants() do
					if p:IsA("BasePart") then
						p.Transparency = 1
					end
				end
			end
		end
		collider("Fence_" .. side, CFrame.new(x, 4.2, 9.5), Vector3.new(0.6, 8, 128.8))
	end

	-- =========================================================== rear gate (the gap in the rear block fence)
	local gateFolder = new("Model", { Name = "RearGate" }, folders.Gate)
	gateFolder:SetAttribute("GuardId", "RearGate")
	for _, d in { { "PostL", -10.6 }, { "PostR", 8.6 } } do
		local p = place("GatePost", CFrame.new(d[2], GROUND, 74), "Gate", d[1])
		p.Parent = gateFolder
		collider("GatePost", CFrame.new(d[2], GROUND + 3.9, 74), Vector3.new(0.9, 7.8, 0.9))
	end
	-- leaf A hangs on the left post and runs towards +X (the asset's +x is Roblox -X, so it is turned round)
	for _, d in { { "LeafA", -10.1, 180, 85 }, { "LeafB", 8.1, 0, 85 } } do
		local at = CFrame.new(d[2], GROUND, 74) * yaw(d[3])
		local m = place("GateLeaf", at, "Gate", d[1])
		local mesh = m:FindFirstChild("GateLeaf") :: BasePart
		hinge(gateFolder, mesh, at, d[1] == "LeafA" and -d[4] or d[4], Vector3.new(9, 7, 0.4), CFrame.new(-4.6, 3.6, 0)).Name = d[1]
		m:Destroy()
	end
	local lock = place("Padlock", CFrame.new(-1, GROUND + 3.4, 73.75), "Gate", "Padlock")
	lock.Parent = gateFolder

	-- =========================================================== cameras and junction boxes
	place("OutdoorCamera", CFrame.new(-2, 10.3, 27.75) * yaw(180), "Cameras", "Camera_7")
	place("OutdoorCamera", CFrame.new(21.5, 10.3, 13) * yaw(-90), "Cameras", "Camera_8")
	for _, d in {
		{ 2, CFrame.new(21.44, 4.6, 1.6) * yaw(-90) },
		{ 3, CFrame.new(-18.95, 4.6, -35) * yaw(90) },
		{ 5, CFrame.new(21.44, 4.6, 23) * yaw(-90) },
		{ 7, CFrame.new(3, 4.6, 27.7) * yaw(180) },
		{ 8, CFrame.new(21.44, 4.6, 15) * yaw(-90) },
	} do
		local j = place("JunctionBox", d[2], "Cameras", "Junction_" .. d[1])
		j:SetAttribute("Cam", d[1])
		j:FindFirstChild("JunctionBox_LampFault_GlowRed").Transparency = 1
	end
	local views = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("CCTVViews")
	if views then
		for _, d in {
			{ "CAM7", Vector3.new(-2, 10.6, 30), Vector3.new(-9, 1, 68) },
			{ "CAM8", Vector3.new(23.6, 10.6, 13), Vector3.new(74, 0, -20) },
		} do
			local v = views:FindFirstChild(d[1])
			if not v then
				v = (views:FindFirstChild("CAM5") :: BasePart):Clone()
				v.Name = d[1]
				v.Parent = views
			end
			v.CFrame = CFrame.lookAt(d[2], d[3])
		end
	end

	for _, m in folders.Electrical:GetChildren() do
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and string.find(p.Name, "_Door") then
				-- cabinet doors swing on their own origin (a model per door, pivot on the hinge)
				local info = {
					FuseboxA = { L(-0.55, -0.43, -0.08), -115 },
					FuseboxB = { L(0.6, -0.43, 0), 115 },
					BreakerPanel = { L(-0.35, -0.25, -0.04), -115 },
				}
				local def = info[m:GetAttribute("Asset")]
				if def then
					hinge(m, p, m:GetPivot() * def[1], def[2])
				end
			elseif p:IsA("BasePart") and string.find(p.Name, "LampFault") then
				p.Transparency = 1
			end
		end
	end
	local cab = folders.Equipment.StorageCabinet
	hinge(cab, cab:FindFirstChild("StorageCabinet_DoorL"), cab:GetPivot() * L(-0.6, -0.25, 0.08), -100)
	hinge(cab, cab:FindFirstChild("StorageCabinet_DoorR"), cab:GetPivot() * L(0.6, -0.25, 0.08), 100)
	collider("StorageCabinet", cab:GetPivot() * CFrame.new(0, 3.2, 0), Vector3.new(4, 6.4, 1.7))

	root.Parent = workspace

	-- templates the game spawns at run time
	local rt = ServerStorage:FindFirstChild("GuardAssets")
	if rt then
		rt:Destroy()
	end
	rt = new("Folder", { Name = "GuardAssets" })
	for _, n in { "SedanCream", "SedanBlue", "Footprint", "ScratchMarks", "Toolbox", "WalkieTalkie", "KeyRing", "FuseCarton", "MaintenanceGear", "LostFlashlight", "JerryCan" } do
		local m = (T:FindFirstChild(n) :: Model):Clone()
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanTouch = false
				p.Material = Enum.Material.SmoothPlastic
				if string.find(p.Name, "_Glass") then
					p.Material = Enum.Material.Glass
					p.Color = Color3.fromRGB(36, 46, 46)
					p.Transparency = 0.55
					if p:IsA("MeshPart") then
						p.TextureID = ""
					end
				end
			end
		end
		m.Parent = rt
	end
	rt.Parent = ServerStorage
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return B
