-- GASOLINAHAN station loading screen (ReplicatedFirst.StationLoading, LocalScript)
-- Shown from the moment a group starts until the player is in the shift:
--   1. "loading"   the station picture, GASOLINAHAN large in the middle, then small at the lower right
--                  beside a fuel pump that fills with the real loading progress
--   2. "jobs"      steps aside for CHOOSE YOUR JOB (JobSelect); the sound carries on, quieter
--   3. "finishing" returns, the pump fills up, then it lifts off the station while the sound fades out
-- Lives in ReplicatedFirst so a player arriving in a run server sees it before anything else.
-- Sound uses the Audio API (AudioPlayer), so StationQuiet does not mute it.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ================================================================ SETTINGS
-- the station at night with its lamps dying and someone standing on the forecourt. Made by
-- UI/Textures/build_loading_bg.py from loading_station.png, cut into four 1024 x 576 tiles (row by row) to stay sharp.
local PICTURE_TILES = { "rbxassetid://139063982728999", "rbxassetid://128451156321929", "rbxassetid://136077474060524", "rbxassetid://132011148135654" }
local VIGNETTE = "rbxassetid://81028993726355"
local GRAIN = { "rbxassetid://106132882300877", "rbxassetid://134969727330611", "rbxassetid://116252472670328" }
-- "GASOLINAHAN" in Bloodie Curse (Glotta Studio, SIL Open Font License), dark red. Roblox cannot load
-- custom fonts, so it is a picture made by UI/Textures/render_title.ps1. Uploads are shrunk to 1024 px,
-- so it is two tiles, left and right, to stay sharp on large screens.
local TITLE_TILES = { "rbxassetid://79785852294178", "rbxassetid://79545858452181" }
local TITLE_SIZE = Vector2.new(600, 135) -- same shape as the whole picture (2048 x 460)
local TEXT_FONT = Font.fromEnum(Enum.Font.SpecialElite)
local IVORY = Color3.fromRGB(222, 212, 188)

local BIG_HOLD = 2.8 -- seconds the title stays large in the middle
local SHRINK = 1.4 -- seconds to travel to the corner
local FILL_SECONDS = 2 -- fastest the pump may fill, so it can be seen on a fast machine
local GIVE_UP = 30 -- seconds in "finishing" before the screen lets go anyway
local STUCK = 120 -- seconds in any phase before the screen lets go anyway
local AUDIO_OUT = 5 -- seconds the sound takes to fade into gameplay

local BEDS = { -- looping
	{ id = "rbxassetid://78619803957041", volume = 0.7 }, -- low drone
	{ id = "rbxassetid://87262034507169", volume = 0.35 }, -- wind in the trees
	{ id = "rbxassetid://72146017833135", volume = 0.06 }, -- far radio static
}
local WHISPER = "rbxassetid://113939742434684"
local STINGER = "rbxassetid://74207254964553"
local KNOCK = "rbxassetid://121408217998959"

-- ================================================================ SMALL HELPERS
local function new(class: string, props: { [string]: any }): any
	local i = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			(i :: any)[k] = v
		end
	end
	i.Parent = props.Parent
	return i
end

-- a set of transparencies faded together (CanvasGroup would blur a full screen picture)
local function fader()
	local items: { { any } } = {}
	local value = new("NumberValue", { Value = 1 }) -- 0 = fully shown, 1 = hidden
	local tween: Tween? = nil
	local function apply()
		local a = value.Value
		for _, it in items do
			it[1][it[2]] = it[3] + (1 - it[3]) * a
		end
	end
	value.Changed:Connect(apply)
	return {
		add = function(object: any, property: string)
			table.insert(items, { object, property, object[property] })
			object[property] = 1
		end,
		to = function(alpha: number, seconds: number)
			if tween then
				tween:Cancel()
			end
			if seconds <= 0 then
				value.Value = alpha
				apply()
				return
			end
			tween = TweenService:Create(value, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Value = alpha })
			tween:Play()
		end,
	}
end

-- ================================================================ SCREEN
local bgGui = new("ScreenGui", { Name = "StationLoading", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
bgGui.ScreenInsets = Enum.ScreenInsets.None
local hudGui = new("ScreenGui", { Name = "StationLoadingText", ResetOnSpawn = false, DisplayOrder = 1001, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
hudGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- keep text clear of notches

local screen = new("TextButton", { Name = "Screen", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.fromScale(1, 1), Visible = false, ClipsDescendants = true, Parent = bgGui })
local function pictureTiles(parent: Instance): { ImageLabel }
	local tiles = {}
	for i, id in PICTURE_TILES do
		local column, row = (i - 1) % 2, (i - 1) // 2
		tiles[i] = new("ImageLabel", { BackgroundTransparency = 1, BorderSizePixel = 0, Image = id, Position = UDim2.fromScale(column / 2, row / 2), Size = UDim2.fromScale(0.5, 0.5), ZIndex = 1, Parent = parent })
	end
	return tiles
end
-- 16:9, always covering the screen; the anchor keeps the figure in view when the sides are cropped
local function coverSize(area: Vector2, zoom: number): UDim2
	local s = math.max(area.X / 16, area.Y / 9) * zoom
	return UDim2.fromOffset(math.ceil(16 * s), math.ceil(9 * s))
end
local picture = new("Frame", { Name = "Picture", BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.65, 0.5), Position = UDim2.fromScale(0.65, 0.5), Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = screen })
local pictureParts = pictureTiles(picture)
local dim = new("Frame", { Name = "Flicker", BorderSizePixel = 0, BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = screen })
local grain = new("ImageLabel", { Name = "Grain", BackgroundTransparency = 1, Image = GRAIN[1], ImageTransparency = 0.86, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(256, 256), Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = screen })
local vignette = new("ImageLabel", { Name = "Vignette", BackgroundTransparency = 1, Image = VIGNETTE, ImageTransparency = 0.1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = screen })

local hud = new("Frame", { Name = "Hud", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, Parent = hudGui })

-- title: a fixed base size, resized with a UIScale, which scales around the AnchorPoint
local titleHolder = new("Frame", { Name = "Title", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(TITLE_SIZE.X, TITLE_SIZE.Y), Parent = hud })
local titleScale = new("UIScale", { Parent = titleHolder })
local function titleTiles(parent: Instance): { ImageLabel }
	local tiles = {}
	for i, id in TITLE_TILES do
		tiles[i] = new("ImageLabel", { BackgroundTransparency = 1, BorderSizePixel = 0, Image = id, Position = UDim2.fromScale((i - 1) / 2, 0), Size = UDim2.fromScale(0.5, 1), Parent = parent })
	end
	return tiles
end
local title = titleTiles(titleHolder)

local corner = new("Frame", { Name = "Corner", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -20), Size = UDim2.fromOffset(420, 100), Parent = hud })
local cornerScale = new("UIScale", { Parent = corner })
local loadingText = new("TextLabel", { Name = "Loading", BackgroundTransparency = 1, Text = "LOADING", FontFace = TEXT_FONT, TextSize = 20, TextColor3 = IVORY, TextXAlignment = Enum.TextXAlignment.Left, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -84, 1, -2), Size = UDim2.fromOffset(150, 24), Parent = corner })
local textEdge = new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1, Transparency = 0.4, Parent = loadingText })

-- ---------------------------------------------------------------- the fuel pump
local pump = new("Frame", { Name = "Pump", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(74, 100), Parent = corner })
local plinth = new("Frame", { BorderSizePixel = 0, BackgroundColor3 = IVORY, Position = UDim2.fromOffset(0, 94), Size = UDim2.fromOffset(52, 6), ZIndex = 3, Parent = pump })
local body = new("Frame", { Name = "Body", BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(12, 12, 12), BackgroundTransparency = 0.15, Position = UDim2.fromOffset(4, 3), Size = UDim2.fromOffset(44, 89), Parent = pump })
new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = body })
local bodyEdge = new("UIStroke", { Color = IVORY, Thickness = 2, Parent = body })
local tank = new("Frame", { Name = "Tank", BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), ClipsDescendants = true, ZIndex = 2, Parent = body })
local fuel = new("Frame", { Name = "Fuel", BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 2, Parent = tank })
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(236, 164, 44), Color3.fromRGB(128, 26, 10)), Parent = fuel })
local waves: { Frame } = {}
for i = 1, 6 do
	local w = new("Frame", { Name = "Wave", BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(236, 164, 44), AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(9, 9), Visible = false, ZIndex = 2, Parent = tank })
	new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = w })
	waves[i] = w
end
local window = new("Frame", { Name = "Window", BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(8, 12, 9), Position = UDim2.fromOffset(9, 11), Size = UDim2.fromOffset(34, 20), ZIndex = 4, Parent = pump })
local windowEdge = new("UIStroke", { Color = IVORY, Thickness = 1, Parent = window })
local digits = new("TextLabel", { Name = "Digits", BackgroundTransparency = 1, Text = "0%", FontFace = Font.fromEnum(Enum.Font.RobotoMono), TextSize = 14, TextColor3 = Color3.fromRGB(132, 236, 140), Size = UDim2.fromScale(1, 1), ZIndex = 5, Parent = window })
-- the hose is straight frame pieces: a Path2D ignores the UIScale and came loose from the pump
local hose: { Frame } = {}
local points = { { 48, 66 }, { 54, 73 }, { 61, 75 }, { 66, 70 }, { 67, 56 }, { 66, 38 }, { 62, 29 } }
for i = 1, #points - 1 do
	local a, b = points[i], points[i + 1]
	local dx, dy = b[1] - a[1], b[2] - a[2]
	local piece = new("Frame", { Name = "Hose", BorderSizePixel = 0, BackgroundColor3 = IVORY, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((a[1] + b[1]) / 2, (a[2] + b[2]) / 2), Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 2, 3), Rotation = math.deg(math.atan2(dy, dx)), ZIndex = 3, Parent = pump })
	new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = piece })
	hose[i] = piece
end
local nozzle = new("Frame", { Name = "Nozzle", BorderSizePixel = 0, BackgroundColor3 = IVORY, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(58, 24), Size = UDim2.fromOffset(16, 9), Rotation = 34, ZIndex = 3, Parent = pump })
local spout = new("Frame", { Name = "Spout", BorderSizePixel = 0, BackgroundColor3 = IVORY, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(49, 19), Size = UDim2.fromOffset(10, 4), Rotation = 34, ZIndex = 3, Parent = pump })

local bgFade, titleFade, cornerFade = fader(), fader(), fader()
bgFade.add(screen, "BackgroundTransparency")
for _, tile in pictureParts do
	bgFade.add(tile, "ImageTransparency")
end
bgFade.add(grain, "ImageTransparency")
bgFade.add(vignette, "ImageTransparency")
for _, tile in title do
	titleFade.add(tile, "ImageTransparency")
end
for _, pair in {
	{ loadingText, "TextTransparency" }, { textEdge, "Transparency" }, { plinth, "BackgroundTransparency" },
	{ body, "BackgroundTransparency" }, { bodyEdge, "Transparency" }, { fuel, "BackgroundTransparency" },
	{ window, "BackgroundTransparency" }, { windowEdge, "Transparency" }, { digits, "TextTransparency" },
	{ nozzle, "BackgroundTransparency" }, { spout, "BackgroundTransparency" },
} do
	cornerFade.add(pair[1], pair[2])
end
for _, w in waves do
	cornerFade.add(w, "BackgroundTransparency")
end
for _, piece in hose do
	cornerFade.add(piece, "BackgroundTransparency")
end

bgGui.Parent = playerGui
hudGui.Parent = playerGui

-- ================================================================ LAYOUT
local inCorner = false -- where the title is (or is heading)

local function viewport(): Vector2
	local camera = workspace.CurrentCamera
	local v = camera and camera.ViewportSize
	return (v and v.X > 1) and v or Vector2.new(1280, 720)
end
local function cornerK(): number
	local v = viewport()
	return math.clamp(math.min(v.X / 1280, v.Y / 720), 0.62, 1.3)
end
local function titleGoal(small: boolean): ({ [string]: any }, number)
	local v = viewport()
	if not small then
		local s = math.min(v.X * 0.82 / TITLE_SIZE.X, v.Y * 0.5 / TITLE_SIZE.Y)
		return { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45) }, s
	end
	local k = cornerK()
	local s = 330 * k / TITLE_SIZE.X
	-- right edge sits beside the pump, baseline above the LOADING line
	return { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -math.floor(24 + 84 * k), 1, -math.floor(20 + 36 * k)) }, s
end
local function placeTitle(small: boolean, seconds: number)
	inCorner = small
	local goal, s = titleGoal(small)
	if seconds > 0 then
		local info = TweenInfo.new(seconds, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut)
		TweenService:Create(titleHolder, info, goal):Play()
		TweenService:Create(titleScale, info, { Scale = s }):Play()
	else
		titleHolder.AnchorPoint = goal.AnchorPoint
		titleHolder.Position = goal.Position
		titleScale.Scale = s
	end
end
local function relayout()
	local k = cornerK()
	cornerScale.Scale = k
	corner.Position = UDim2.new(1, -24, 1, -20)
	placeTitle(inCorner, 0)
end
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(relayout)
	end
	relayout()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

task.spawn(function()
	pcall(function()
		ContentProvider:PreloadAsync({ picture, vignette, grain, title[1], title[2] }) -- picture: its tiles load with it
	end)
end)

-- ================================================================ SOUND (AudioPlayer -> Wire -> speakers)
local audio: Folder? = nil
local beds: { { player: AudioPlayer, volume: number } } = {}

local function sound(folder: Folder, output: AudioDeviceOutput, id: string, volume: number): AudioPlayer
	local ap = new("AudioPlayer", { Asset = id, Volume = volume, Parent = folder })
	new("Wire", { SourceInstance = ap, TargetInstance = output, Parent = ap })
	return ap
end
local function once(id: string, volume: number)
	local folder = audio
	local output = folder and folder:FindFirstChildOfClass("AudioDeviceOutput")
	if folder and output then
		local ap = sound(folder, output, id, volume)
		ap:Play()
		ap.Ended:Connect(function()
			ap:Destroy()
		end)
	end
end
local function mix(level: number, seconds: number)
	for _, bed in beds do
		TweenService:Create(bed.player, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = bed.volume * level }):Play()
	end
end
local function startAudio()
	if audio then
		audio:Destroy()
	end
	table.clear(beds)
	local folder = new("Folder", { Name = "StationLoadingAudio", Parent = SoundService })
	audio = folder
	local output = new("AudioDeviceOutput", { Parent = folder })
	for _, info in BEDS do
		local ap = sound(folder, output, info.id, 0)
		ap.Looping = true
		ap:Play()
		table.insert(beds, { player = ap, volume = info.volume })
	end
	mix(1, 2)
end
local function stopAudio(seconds: number)
	local folder = audio
	if not folder then
		return
	end
	audio = nil -- no more one-shots
	for _, d in folder:GetChildren() do
		if d:IsA("AudioPlayer") then
			TweenService:Create(d, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = 0 }):Play()
		end
	end
	table.clear(beds)
	task.delay(seconds + 0.1, function()
		folder:Destroy()
	end)
end

-- ================================================================ PHASES
local phase = "off" -- "off" | "loading" | "jobs" | "finishing"
local run = 0 -- one per appearance, so old threads stop
local phaseStarted = 0
local shown = 0 -- what the pump shows, 0..1
local loaded, total = 0, 1
local arrived = false -- true when this screen began on arrival in a run server

local function setPhase(name: string)
	phase = name
	phaseStarted = os.clock()
end

local function setPump(p: number)
	fuel.Size = UDim2.fromScale(1, p)
	digits.Text = string.format("%d%%", math.floor(p * 100 + 0.001))
	local h = tank.AbsoluteSize.Y / math.max(cornerScale.Scale, 0.01)
	local t = os.clock()
	for i, w in waves do
		w.Visible = p > 0.02 and p < 0.995
		w.Position = UDim2.new((i - 0.5) / #waves, 0, 0, h * (1 - p) + math.sin(t * 4 + i * 1.3) * 1.8 + 1)
	end
end

local preloaded = false -- the station assets have all loaded

-- station meshes and pictures to download, one entry per asset
local function stationAssets(seen: { [string]: boolean }): { Instance }
	local list = {}
	local lobby = workspace:FindFirstChild("GASOLINAHAN_Lobby")
	for _, d in workspace:GetDescendants() do
		if lobby and d:IsDescendantOf(lobby) then
			continue
		end
		local key: string? = nil
		if d:IsA("MeshPart") then
			key = d.MeshId .. d.TextureID
		elseif d:IsA("SpecialMesh") then
			key = d.MeshId .. d.TextureId
		elseif d:IsA("Decal") then
			key = d.Texture
		elseif d:IsA("SurfaceAppearance") then
			key = d.ColorMap
		end
		if key and key ~= "" and not seen[key] then
			seen[key] = true
			table.insert(list, d)
		end
	end
	return list
end

local function preload(my: number)
	loaded, total = 0, 1
	preloaded = false
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	task.wait(0.5) -- the server moves the group to the station, which then streams in
	local seen: { [string]: boolean } = {}
	local list = stationAssets(seen)
	total = math.max(1, #list)
	for i = 1, #list, 6 do
		if my ~= run then
			return
		end
		local batch = table.move(list, i, math.min(i + 5, #list), 1, {})
		pcall(function()
			ContentProvider:PreloadAsync(batch)
		end)
		loaded = math.min(total, i + 5)
	end
	loaded = total
	preloaded = true
end

local function finishNow(seconds: number)
	setPhase("off")
	run += 1
	local my = run
	stopAudio(AUDIO_OUT)
	bgFade.to(1, seconds)
	titleFade.to(1, seconds * 0.6)
	cornerFade.to(1, seconds * 0.6)
	task.delay(seconds, function()
		if my == run then
			screen.Visible = false
			hud.Visible = false
		end
	end)
end

local function drive(my: number)
	local nextFlicker = os.clock() + 2
	local nextEerie = os.clock() + 7
	local grainAt = 0
	local rng = Random.new()
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		if my ~= run then
			connection:Disconnect()
			return
		end
		local now = os.clock()
		-- a slow push towards the station
		local zoom = 1 + 0.09 * math.min(1, (now - started) / 30)
		picture.Size = coverSize(screen.AbsoluteSize, zoom)
		if now >= grainAt then
			grainAt = now + 0.08
			grain.Image = GRAIN[rng:NextInteger(1, #GRAIN)]
		end
		if now >= nextFlicker then -- a tired tube: two soft dips, never a strobe
			nextFlicker = now + rng:NextNumber(2.5, 5.5)
			task.spawn(function()
				for _, level in { 0.55, 1, 0.72, 1 } do
					dim.BackgroundTransparency = level
					task.wait(0.09)
				end
			end)
		end
		if phase ~= "jobs" and now >= nextEerie then
			nextEerie = now + rng:NextNumber(7, 11)
			if rng:NextNumber() < 0.6 then
				once(WHISPER, 0.3)
			else
				once(KNOCK, 0.25)
			end
		end

		local ready = player:GetAttribute("J_InRun") == true
		local real = 0.75 * (loaded / total) + (ready and 0.25 or 0)
		if phase == "finishing" and now - phaseStarted > GIVE_UP then
			real = 1
		end
		shown = math.max(shown, math.min(real, shown + dt / FILL_SECONDS))
		setPump(shown)
		loadingText.Text = shown >= 0.9999 and "READY" or ("LOADING" .. string.rep(".", math.floor(now * 2) % 4))

		if phase == "finishing" and shown >= 0.9999 and now - phaseStarted > 0.4 then
			connection:Disconnect()
			task.delay(0.2, function()
				if my == run then
					finishNow(1.2)
				end
			end)
		elseif now - phaseStarted > STUCK then
			connection:Disconnect()
			finishNow(1)
		end
	end)
end

local function begin(instant: boolean)
	if phase ~= "off" then
		return
	end
	run += 1
	local my = run
	setPhase("loading")
	shown = 0
	screen.Visible = true
	hud.Visible = true
	dim.BackgroundTransparency = 1
	inCorner = false
	placeTitle(false, 0)
	cornerFade.to(1, 0)
	titleFade.to(1, 0)
	bgFade.to(1, 0)
	bgFade.to(0, instant and 0 or 0.7)
	titleFade.to(0, 1.4)
	startAudio()
	task.spawn(preload, my)
	drive(my)
	task.delay(1.2, function()
		if my == run then
			once(WHISPER, 0.4)
		end
	end)
	task.delay(BIG_HOLD, function()
		if my ~= run or inCorner then
			return
		end
		once(STINGER, 0.3)
		placeTitle(true, SHRINK)
		task.wait(SHRINK * 0.8)
		if my == run and phase ~= "jobs" then
			cornerFade.to(0, 0.8)
		end
	end)
end

local function stepAside() -- CHOOSE YOUR JOB is up
	if phase ~= "loading" then
		return
	end
	setPhase("jobs")
	mix(0.55, 1.5)
	bgFade.to(1, 0.8)
	titleFade.to(1, 0.4)
	cornerFade.to(1, 0.4)
	local my = run
	task.delay(0.8, function()
		if my == run and phase == "jobs" then
			screen.Visible = false
			hud.Visible = false
		end
	end)
end

local function comeBack() -- job confirmed, or already in the shift
	if phase == "off" or phase == "finishing" then
		return
	end
	local wasAside = phase == "jobs"
	setPhase("finishing")
	screen.Visible = true
	hud.Visible = true
	if wasAside then
		placeTitle(true, 0)
		bgFade.to(0, 0.7)
		titleFade.to(0, 0.7)
		cornerFade.to(0, 0.7)
		mix(1, 1.5)
	elseif not inCorner then
		placeTitle(true, SHRINK)
		cornerFade.to(0, 1)
	end
end

local function abort()
	if phase ~= "off" then
		finishNow(0.6)
	end
end

-- ================================================================ TELEPORT COVER
-- scripts do not run during a teleport, so this is a still copy of the corner layout
local function teleportCover()
	local gui = new("ScreenGui", { Name = "StationLoadingTeleport", IgnoreGuiInset = true, DisplayOrder = 1000 })
	gui.ScreenInsets = Enum.ScreenInsets.None
	local back = new("Frame", { BorderSizePixel = 0, BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.fromScale(1, 1), Parent = gui })
	local still = new("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.65, 0.5), Position = UDim2.fromScale(0.65, 0.5), Size = coverSize(screen.AbsoluteSize, 1), Parent = back })
	pictureTiles(still)
	new("ImageLabel", { BackgroundTransparency = 1, Image = VIGNETTE, ImageTransparency = 0.1, Size = UDim2.fromScale(1, 1), Parent = back })
	local mark = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -44), Size = UDim2.fromScale(0.24, 0.2), Parent = back })
	new("UIAspectRatioConstraint", { AspectRatio = TITLE_SIZE.X / TITLE_SIZE.Y, Parent = mark })
	titleTiles(mark)
	new("TextLabel", { BackgroundTransparency = 1, Text = "LOADING...", FontFace = TEXT_FONT, TextSize = 18, TextColor3 = IVORY, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -18), Size = UDim2.fromOffset(200, 22), Parent = back })
	pcall(function()
		TeleportService:SetTeleportGui(gui)
	end)
end

-- ================================================================ TRIGGERS
-- arriving from the lobby: cover at once, before the place has finished loading
do
	local ok, fromLobby = pcall(function()
		local data = TeleportService:GetLocalPlayerTeleportData()
		local gui = TeleportService:GetArrivingTeleportGui()
		return (type(data) == "table" and data.jatot == 1) or (gui ~= nil and gui.Name == "StationLoadingTeleport")
	end)
	if ok and fromLobby then
		arrived = true
		begin(true)
		ReplicatedFirst:RemoveDefaultLoadingScreen()
	end
end

player:GetAttributeChangedSignal("J_Starting"):Connect(function()
	if player:GetAttribute("J_Starting") == true then
		begin(false)
	else
		-- cleared without a shift starting (a failed start)
		local my = run
		task.delay(2, function()
			if my == run and not arrived and player:GetAttribute("J_Starting") ~= true and player:GetAttribute("J_InRun") ~= true then
				abort()
			end
		end)
	end
end)
player:GetAttributeChangedSignal("J_InRun"):Connect(function()
	if player:GetAttribute("J_InRun") == true then
		comeBack()
	end
end)
player:GetAttributeChangedSignal("J_Role"):Connect(function()
	if player:GetAttribute("J_Role") == "Spectator" then
		abort()
	end
end)
if player:GetAttribute("J_Starting") == true then
	begin(false)
end

task.spawn(function()
	local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Remotes"))
	Remotes.get("RoleState").OnClientEvent:Connect(function(kind: any)
		if kind == "intro" then
			begin(false)
		elseif kind == "jobs" then
			stepAside()
		elseif kind == "jobsDone" then
			comeBack()
			-- tell the server this screen is loaded, so the shift starts without a fixed wait
			task.spawn(function()
				local t0 = os.clock()
				while not preloaded and os.clock() - t0 < 6 do
					task.wait(0.1)
				end
				Remotes.get("RolePick"):FireServer("ready")
			end)
		end
	end)
end)

task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild("LobbyRemotes", 30)
	local status = remotes and remotes:WaitForChild("SessionStatus", 30)
	if not status then
		return
	end
	(status :: RemoteEvent).OnClientEvent:Connect(function(kind: any)
		if kind == "loading" then
			begin(false)
			task.defer(teleportCover) -- after LobbyClient sets its plain black one
		elseif kind == "failed" or kind == "cancelled" then
			abort()
		end
	end)
end)
