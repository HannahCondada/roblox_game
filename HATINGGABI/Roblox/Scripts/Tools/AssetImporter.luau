-- HATINGGABI - turns an inserted Blender GLB (one category) into clean asset templates.
-- (ServerStorage.HG_Tools.AssetImporter, edit-time only)
--
-- Every category GLB contains 4 marker cubes (M0/MX/MY/MZ_<Category>) at Blender (0,0,0), (2,0,0),
-- (0,2,0), (0,0,2) metres. From them we recover the importer's scale, rotation and offset exactly,
-- rescale to Config.STUDS_PER_M, then build one Model per asset with its pivot at the Blender
-- origin (ground centre, front = -Z) and store it in ReplicatedStorage.Assets.<Category>.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Modules.Config)
local S = Config.STUDS_PER_M
local MANIFEST_URL = "http://127.0.0.1:8765/Blender/Exports/manifest.json"

local Importer = {}

local function findPart(root: Instance, name: string): BasePart?
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Name == name then
			return d
		end
	end
	-- importer sometimes appends suffixes; fall back to prefix match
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

local function measure(model: Instance, category: string)
	local m0 = assert(findPart(model, "M0_" .. category), "marker M0 missing")
	local mx = assert(findPart(model, "MX_" .. category), "marker MX missing")
	local my = assert(findPart(model, "MY_" .. category), "marker MY missing")
	local mz = assert(findPart(model, "MZ_" .. category), "marker MZ missing")
	return m0, mx, my, mz
end

function Importer.process(inserted: Model, category: string)
	local manifest = HttpService:JSONDecode(HttpService:GetAsync(MANIFEST_URL))
	local entries = manifest.categories[category]
	assert(entries, "unknown category " .. category)

	-- 1. scale so that 2 m (marker spacing) = 2 * S studs
	local m0, mx = measure(inserted, category)
	local cur = (mx.Position - m0.Position).Magnitude
	inserted:ScaleTo(inserted:GetScale() * (2 * S) / cur)

	-- 2. recover axes
	local _m0, _mx, _my, _mz = measure(inserted, category)
	local o = _m0.Position
	local ex = (_mx.Position - o).Unit
	local ey = (_my.Position - o).Unit
	local ez = (_mz.Position - o).Unit
	local handed = ex:Cross(ey):Dot(ez)
	local function map(v: { number }): Vector3
		return o + (ex * v[1] + ey * v[2] + ez * v[3]) * S
	end

	-- 3. one Model per asset
	local assetsRoot = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
	assetsRoot.Name = "Assets"
	assetsRoot.Parent = ReplicatedStorage
	local catFolder = assetsRoot:FindFirstChild(category) or Instance.new("Folder")
	catFolder.Name = category
	catFolder.Parent = assetsRoot

	local report = { category = category, scaleFrom = cur, handedness = handed, assets = 0, missing = {}, untextured = {} }
	for assetName, info in entries do
		local old = catFolder:FindFirstChild(assetName)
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
				if p:IsA("MeshPart") and not objName:match("_Glow") and not objName:match("_Glass") then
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
			local origin = map(info.origin)
			-- pivot: right = -Blender X, up = Blender Z, back = Blender Y  (front/LookVector = Blender -Y)
			m.WorldPivot = CFrame.fromMatrix(origin, -ex, ez, ey)
			m:PivotTo(CFrame.new())
			m.Parent = catFolder
			report.assets += 1
		else
			m:Destroy()
		end
	end
	inserted:Destroy()
	return report
end

return Importer
