-- JATOT R4 - turns the inserted RF_Retrofit.glb model into clean templates (edit-time only).
-- (ServerStorage.HG_Tools.RetrofitImporter)
--
-- Same method as HG_Tools.AssetImporter: the GLB has 4 marker cubes (M0/MX/MY/MZ_Retrofit) at Blender (0,0,0),
-- (2,0,0), (0,2,0), (0,0,2) metres, which give the importer's scale, rotation and offset exactly. Each asset
-- becomes one Model in ServerStorage.JATOT_Retrofit with its pivot at the Blender origin, which for these assets
-- is the STORE's origin (see HATINGGABI/Blender/Retrofit/retrofit_assets.py). Blender notes become Vector3
-- attributes "N_<name>" in pivot-local studs ("*_size" notes are sizes in studs, X = width, Y = height).
--
--   require(game.ServerStorage.HG_Tools.RetrofitImporter).process(<inserted model>, <manifest json string>)
--   R5: process(<inserted RF5_Interior model>, <manifest_interior.json>, "Interior") -> ServerStorage.JATOT_Interior
--   (the R5 props are modelled in their own frames, so each pivot is the prop's own origin, not the store's)

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Modules.Config)

local S = Config.STUDS_PER_M

local Importer = {}

local function findPart(root: Instance, name: string): BasePart?
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Name == name then
			return d
		end
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, #name) == name then
			local rest = string.sub(d.Name, #name + 1)
			if rest == "" or rest:match("^[%._%-]?%d*$") or rest:match("^_mesh") or rest:match("^%.%d+$") then
				return d
			end
		end
	end
	return nil
end

function Importer.process(inserted: Instance, manifestJson: string, category: string?)
	local CATEGORY = category or "Retrofit"
	local manifest = game:GetService("HttpService"):JSONDecode(manifestJson)
	local entries = assert(manifest.categories[CATEGORY], "manifest has no " .. CATEGORY .. " category")

	local function marker(tag: string): BasePart
		return assert(findPart(inserted, tag .. "_" .. CATEGORY), "marker " .. tag .. " missing")
	end
	-- 1. scale: marker spacing 2 m = 2 * S studs
	local cur = (marker("MX").Position - marker("M0").Position).Magnitude
	if inserted:IsA("Model") then
		inserted:ScaleTo(inserted:GetScale() * (2 * S) / cur)
	end
	-- 2. axes
	local o = marker("M0").Position
	local ex = (marker("MX").Position - o).Unit
	local ey = (marker("MY").Position - o).Unit
	local ez = (marker("MZ").Position - o).Unit
	local function map(v: { number }): Vector3
		return o + (ex * v[1] + ey * v[2] + ez * v[3]) * S
	end

	local folderName = "JATOT_" .. CATEGORY
	local root = ServerStorage:FindFirstChild(folderName) or Instance.new("Folder")
	root.Name = folderName
	root.Parent = ServerStorage

	local report = { scaleFrom = cur, handedness = ex:Cross(ey):Dot(ez), assets = 0, missing = {}, untextured = {} }
	for assetName, info in entries do
		local old = root:FindFirstChild(assetName)
		if old then
			old:Destroy()
		end
		local m = Instance.new("Model")
		m.Name = assetName
		local count = 0
		for _, objName in info.objects do
			local p = findPart(inserted, objName)
			if p then
				p.Name = objName
				p.Anchored = true
				p.Parent = m
				count += 1
				if p:IsA("MeshPart") then
					local sa = p:FindFirstChildWhichIsA("SurfaceAppearance")
					if p.TextureID == "" and not (sa and sa.ColorMap ~= "") then
						table.insert(report.untextured, objName)
					end
				end
			else
				table.insert(report.missing, objName)
			end
		end
		if count > 0 then
			local originV = info.origin
			local pivot = CFrame.fromMatrix(map(originV), -ex, ez, ey) -- LookVector = Blender -Y
			m.WorldPivot = pivot
			for noteName, v in info.notes or {} do
				if string.sub(noteName, -5) == "_size" then
					m:SetAttribute("N_" .. noteName, Vector3.new(v[1], v[2], v[3]) * S)
				else
					local world = map({ originV[1] + v[1], originV[2] + v[2], originV[3] + v[3] })
					m:SetAttribute("N_" .. noteName, pivot:PointToObjectSpace(world))
				end
			end
			m:PivotTo(CFrame.new())
			m.Parent = root
			report.assets += 1
		else
			m:Destroy()
		end
	end
	inserted:Destroy()
	return report
end

return Importer
