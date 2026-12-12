-- GASOLINAHAN Lobby - turns the inserted LB_Lobby.glb model into clean asset templates.
-- (ServerStorage.LobbyTools.LobbyAssetImporter, edit-time only, lobby place only)
--
-- Same method as HATINGGABI's AssetImporter: the GLB has 4 marker cubes (M0/MX/MY/MZ_Lobby) at Blender
-- (0,0,0), (2,0,0), (0,2,0), (0,0,2) metres. They give the importer's scale, rotation and offset exactly.
-- Each asset becomes one Model in ServerStorage.LobbyAssets with its pivot at the Blender origin
-- (ground centre, front = -Z / LookVector). Blender notes become Vector3 attributes "N_<name>" in
-- pivot-local studs, so LobbyBuilder can place lights, prompts and text without guessing.

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")

local STUDS_PER_M = 3.3 -- same as the gas station (Config.STUDS_PER_M)
local MANIFEST_URL = "http://127.0.0.1:8765/Blender/Exports/manifest.json" -- the only port the Assistant allows
local CATEGORY = "Lobby"

local GLOW = {
	GlowWhite = Color3.fromRGB(235, 245, 255),
	GlowWarm = Color3.fromRGB(255, 170, 90),
	GlowOrange = Color3.fromRGB(255, 120, 30),
	GlowRed = Color3.fromRGB(230, 30, 20),
	GlowYellow = Color3.fromRGB(255, 215, 110),
	GlowGreen = Color3.fromRGB(80, 240, 120),
	GlowCyan = Color3.fromRGB(120, 230, 255),
}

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

-- manifestJson is optional. Without it: ServerStorage.LobbyTools.Manifest (a StringValue), else the local server.
function Importer.process(inserted: Instance, manifestJson: string?)
	assert(game.PlaceId ~= 128144342912033, "This is the gas station place. Run the lobby importer in the lobby place only.")
	local stored = script.Parent and script.Parent:FindFirstChild("Manifest")
	local json = manifestJson or (stored and stored:IsA("StringValue") and stored.Value) or HttpService:GetAsync(MANIFEST_URL)
	local manifest = HttpService:JSONDecode(json)
	local entries = assert(manifest.categories[CATEGORY], "manifest has no Lobby category")
	local S = STUDS_PER_M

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

	local root = ServerStorage:FindFirstChild("LobbyAssets") or Instance.new("Folder")
	root.Name = "LobbyAssets"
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
				p.CanCollide = not objName:match("_Glow") and not objName:match("Flames")
				p.CastShadow = not objName:match("_Glow")
				p.Parent = m
				count += 1
				local glow = objName:match("_(Glow%a+)$")
				if glow and GLOW[glow] then
					p.Material = Enum.Material.Neon
					p.Color = GLOW[glow]
					if p:IsA("MeshPart") then
						p.TextureID = ""
					end
					local sa = p:FindFirstChildWhichIsA("SurfaceAppearance")
					if sa then
						sa:Destroy()
					end
				elseif p:IsA("MeshPart") and not objName:match("_Glass") then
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
				local world = map({ originV[1] + v[1], originV[2] + v[2], originV[3] + v[3] })
				m:SetAttribute("N_" .. noteName, pivot:PointToObjectSpace(world))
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
