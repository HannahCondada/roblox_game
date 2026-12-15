-- JATOT - turns the uploaded anomaly models into templates (ServerStorage.HG_Tools.AnomalyImporter, edit-time only)
-- require(...).run(baseUrl) reads Blender/Entities/Exports/manifest_<Kind>.json from the local file server, loads each skinned GLB
-- (ids below), scales metres to studs, adds the glowing eyes (and the Kapre's tabako) and stores it in
-- ReplicatedStorage.AnomalyAssets.<Kind>. Pivot = ground centre, front = -Z. Safe to run again.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local S = 3.3

local M = {}

M.IDS = {
	Watcher = 77490139372050,
	LampWoman = 110368802604920,
	Manananggal = 129507339510862,
	Kapre = 78063212042854,
	Tikbalang = 102492469661561,
	OtherGuard = 89974285407496,
}
local EYES = {
	Watcher = { Color3.fromRGB(240, 246, 255), 1.15, 0.8 },
	LampWoman = { Color3.fromRGB(206, 216, 214), 0, 0 }, -- white eyes, but they do not shine: they are painted on
	Manananggal = { Color3.fromRGB(246, 214, 130), 0.8, 0.5 },
	Kapre = { Color3.fromRGB(255, 132, 40), 1.1, 0.7 },
	Tikbalang = { Color3.fromRGB(255, 196, 92), 0.9, 0.5 },
	OtherGuard = { Color3.fromRGB(236, 240, 232), 0.45, 0 },
}

local function v(b: { number }): Vector3 -- Blender metres (front -Y, up Z) to studs (front -Z, up Y)
	return Vector3.new(-b[1], b[3], b[2]) * S
end

local function piece(m: Model, name: string, bone: string, at: CFrame, size: Vector3, color: Color3, mat: Enum.Material, shape: Enum.PartType): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("Glow", bone)
	p:SetAttribute("At", at)
	p.CFrame = m:GetPivot() * at
	p.Parent = m
	return p
end

local function tabako(m: Model, mouth: Vector3)
	local cf = CFrame.new(mouth) * CFrame.Angles(math.rad(-12), math.rad(24), 0)
	local lie = CFrame.Angles(0, math.rad(90), 0) -- a cylinder lies along X
	piece(m, "Tabako", "Head", cf * CFrame.new(0, 0, -0.42) * lie, Vector3.new(1.0, 0.2, 0.2), Color3.fromRGB(64, 44, 30), Enum.Material.Wood, Enum.PartType.Cylinder)
	local tip = piece(m, "Baga", "Head", cf * CFrame.new(0, 0, -0.95) * lie, Vector3.new(0.12, 0.21, 0.21), Color3.fromRGB(255, 106, 28), Enum.Material.Neon, Enum.PartType.Cylinder)
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 118, 40)
	l.Range = 9
	l.Brightness = 1.6
	l.Parent = tip
	local e = Instance.new("ParticleEmitter")
	e.Name = "Usok"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Rate = 7
	e.Lifetime = NumberRange.new(3.5, 6)
	e.Speed = NumberRange.new(0.5, 1.2)
	e.SpreadAngle = Vector2.new(22, 22)
	e.Acceleration = Vector3.new(0.15, 0.5, 0)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Rotation = NumberRange.new(0, 360)
	e.LightInfluence = 0.8
	e.LightEmission = 0.05
	e.Color = ColorSequence.new(Color3.fromRGB(148, 146, 140))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.4, 1.8), NumberSequenceKeypoint.new(1, 4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1) })
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = tip
end

function M.one(kind: string, base: string): any
	local man = HttpService:JSONDecode(HttpService:GetAsync(base .. "Blender/Entities/Exports/manifest_" .. kind .. ".json?t=" .. os.clock()))
	local got = game:GetObjects("rbxassetid://" .. M.IDS[kind])[1]
	local mesh = got:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
	local m = Instance.new("Model")
	m.Name = kind
	mesh.Name = "Body"
	mesh.Parent = m
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanQuery = false
	mesh.CanTouch = false
	mesh.DoubleSided = true -- hair, cloth and wing skin are thin
	m.PrimaryPart = mesh
	m.PrimaryPart = nil -- the pivot is the ground point, not the mesh
	m.WorldPivot = CFrame.identity
	m:ScaleTo(S)
	local low, high = man.min[3] * S, man.max[3] * S
	m:SetAttribute("Height", kind == "OtherGuard" and 5.4 or high)
	m:SetAttribute("Face", v(man.face))
	local eye = EYES[kind]
	for _, g in man.glow do
		for i, at in g.at do
			if eye[2] > 0 then
				local d = math.max(g.r * 2 * S * eye[2], 0.05)
				local p = piece(m, "Eye" .. i, "Head", CFrame.new(v(at)), Vector3.one * d, eye[1], Enum.Material.Neon, Enum.PartType.Ball)
				if i == 1 and eye[3] > 0 then
					local l = Instance.new("PointLight")
					l.Color = eye[1]
					l.Range = 5
					l.Brightness = eye[3]
					l.Shadows = false
					l.Parent = p
				end
			end
		end
	end
	if kind == "Kapre" then
		tabako(m, v(man.face) + Vector3.new(0.14, -0.34, -0.62))
	end
	local f = ReplicatedStorage:FindFirstChild("AnomalyAssets") or Instance.new("Folder")
	f.Name = "AnomalyAssets"
	f.Parent = ReplicatedStorage
	local old = f:FindFirstChild(kind)
	if old then
		old:Destroy()
	end
	m.Parent = f
	got:Destroy()
	local bones = 0
	for _, d in mesh:GetDescendants() do
		if d:IsA("Bone") then
			bones += 1
		end
	end
	local hb = mesh:FindFirstChild("Head", true) :: Bone
	return { kind = kind, size = tostring(mesh.Size), low = low, high = high, bones = bones, wanted = #man.bones, head = tostring(hb.WorldPosition), glow = #m:GetChildren() - 1 }
end

function M.run(base: string): any
	local out = {}
	for kind, id in M.IDS do
		if id ~= 0 then
			local ok, r = pcall(M.one, kind, base)
			table.insert(out, ok and r or { kind = kind, err = tostring(r) })
		end
	end
	return out
end

return M
