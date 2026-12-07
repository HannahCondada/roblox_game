-- HATINGGABI - main HUD (StarterGui.GameUI.Controller)
-- VHS overlay (grain, scanlines, vignette, tracking band, timestamp), subtitles,
-- task list, stamina, intro + dawn ending. Exposes LocalSubtitle / LocalFX BindableEvents.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Util = require(Modules.Util)

local player = Players.LocalPlayer
local gui = script.Parent :: ScreenGui
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

for _, c in gui:GetChildren() do
	if c ~= script then
		c:Destroy()
	end
end

local localSub = Instance.new("BindableEvent")
localSub.Name = "LocalSubtitle"
localSub.Parent = gui
local localFX = Instance.new("BindableEvent")
localFX.Name = "LocalFX"
localFX.Parent = gui

local rng = Random.new()
local VHS_FONT = Enum.Font.Code

local function frame(name: string, props: { [string]: any }, parent: Instance?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent or gui
	return f
end

local function label(name: string, props: { [string]: any }, parent: Instance?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Font = VHS_FONT
	t.TextColor3 = Color3.fromRGB(235, 235, 225)
	t.TextStrokeTransparency = 0.55
	for k, v in props do
		(t :: any)[k] = v
	end
	t.Parent = parent or gui
	return t
end

local function image(name: string, id: string, props: { [string]: any }, parent: Instance?): ImageLabel?
	if id == "" then
		return nil
	end
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.BackgroundTransparency = 1
	i.Image = id
	i.Size = UDim2.fromScale(1, 1)
	for k, v in props do
		(i :: any)[k] = v
	end
	i.Parent = parent or gui
	return i
end

-- ---------------------------------------------------------------- overlay
local overlay = frame("Overlay", { Size = UDim2.fromScale(1, 1), ZIndex = 50 })
local grainIds = { Config.image("grain_a"), Config.image("grain_b"), Config.image("grain_c") }
local grain = image("Grain", grainIds[1], {
	ScaleType = Enum.ScaleType.Tile,
	TileSize = UDim2.fromOffset(256, 256),
	ImageTransparency = 0.86,
	Size = UDim2.new(1, 256, 1, 256),
	ZIndex = 50,
}, overlay)
image("Scanlines", Config.image("scanlines"), {
	ScaleType = Enum.ScaleType.Tile,
	TileSize = UDim2.fromOffset(4, 4),
	ImageTransparency = 0.82,
	ZIndex = 51,
}, overlay)
local vignette = image("Vignette", Config.image("vignette"), { ImageTransparency = 0.05, ZIndex = 52 }, overlay)
if not vignette then
	-- fallback vignette from gradients if the image isn't uploaded yet
	for _, side in { { 0, 0, 1, 0.22, 90 }, { 0, 0.78, 1, 0.22, -90 }, { 0, 0, 0.16, 1, 0 }, { 0.84, 0, 0.16, 1, 180 } } do
		local f = frame("Vig", {
			Position = UDim2.fromScale(side[1], side[2]),
			Size = UDim2.fromScale(side[3], side[4]),
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.new(0, 0, 0),
			ZIndex = 52,
		}, overlay)
		local g = Instance.new("UIGradient")
		g.Rotation = side[5]
		g.Transparency = NumberSequence.new(0.15, 1)
		g.Parent = f
	end
end

local band = frame("TrackingBand", {
	Size = UDim2.new(1, 0, 0, 26),
	BackgroundTransparency = 0.88,
	BackgroundColor3 = Color3.fromRGB(220, 220, 220),
	ZIndex = 53,
	Visible = false,
}, overlay)

local glitch = frame("Glitch", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BackgroundTransparency = 1,
	ZIndex = 54,
}, overlay)

local blackout = frame("Blackout", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	ZIndex = 90,
})

-- VHS texts
local playText = label("Play", {
	Text = "▶ PLAY",
	Position = UDim2.fromOffset(36, 28),
	Size = UDim2.fromOffset(200, 30),
	TextSize = 26,
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 55,
})
local spText = label("SP", {
	Text = "SP",
	Position = UDim2.new(1, -36, 0, 28),
	AnchorPoint = Vector2.new(1, 0),
	Size = UDim2.fromOffset(100, 30),
	TextSize = 26,
	TextXAlignment = Enum.TextXAlignment.Right,
	ZIndex = 55,
})
local stampText = label("Stamp", {
	Position = UDim2.new(1, -36, 1, -30),
	AnchorPoint = Vector2.new(1, 1),
	Size = UDim2.fromOffset(420, 52),
	TextSize = 22,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextYAlignment = Enum.TextYAlignment.Bottom,
	ZIndex = 55,
})

-- ---------------------------------------------------------------- subtitles
local subFrame = frame("Subtitles", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -110),
	Size = UDim2.new(0.7, 0, 0, 90),
	ZIndex = 60,
})
local subText = label("Text", {
	Size = UDim2.fromScale(1, 1),
	Font = Enum.Font.GothamMedium,
	TextSize = 20,
	TextWrapped = true,
	RichText = true,
	TextYAlignment = Enum.TextYAlignment.Bottom,
	TextStrokeTransparency = 0.2,
	Text = "",
	ZIndex = 60,
}, subFrame)
local subToken = 0

local function subtitle(text: string, duration: number?)
	subToken += 1
	local my = subToken
	-- Filipino line bright, English translation dimmer
	local fil, eng = string.match(text, "^(.-)%s*%[(.-)%]%s*$")
	if fil and eng then
		subText.Text = string.format('%s\n<font color="#a9b0a4" size="16"><i>%s</i></font>', fil, eng)
	else
		subText.Text = text
	end
	subText.TextTransparency = 1
	subText.TextStrokeTransparency = 1
	TweenService:Create(subText, TweenInfo.new(0.3), { TextTransparency = 0, TextStrokeTransparency = 0.2 }):Play()
	task.delay(duration or 5, function()
		if my == subToken then
			TweenService:Create(subText, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end
localSub.Event:Connect(subtitle)
Util.remote("Subtitle").OnClientEvent:Connect(subtitle)

-- ---------------------------------------------------------------- tasks
local taskFrame = frame("Tasks", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -36, 0, 74),
	Size = UDim2.fromOffset(360, 220),
	ZIndex = 58,
})
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = taskFrame

local function renderTasks(list: { any }, highlight: string?)
	for _, c in taskFrame:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	local header = label("Header", {
		Text = "GAWAIN NGAYONG GABI",
		Size = UDim2.new(1, 0, 0, 20),
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(190, 190, 170),
		LayoutOrder = 0,
		ZIndex = 58,
	}, taskFrame)
	local _ = header
	for i, t in list do
		local txt = t.text
		if t.count > 1 then
			txt ..= string.format("  %d/%d", t.progress, t.count)
		end
		local l = label("Task" .. i, {
			Text = (t.done and "✓ " or "□ ") .. txt,
			Size = UDim2.new(1, 0, 0, 20),
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = t.done and Color3.fromRGB(120, 130, 115) or Color3.fromRGB(235, 235, 220),
			LayoutOrder = i,
			ZIndex = 58,
		}, taskFrame)
		if highlight == t.id then
			l.TextColor3 = Color3.fromRGB(255, 240, 160)
			TweenService:Create(l, TweenInfo.new(2.5), { TextColor3 = t.done and Color3.fromRGB(120, 130, 115) or Color3.fromRGB(235, 235, 220) }):Play()
		end
	end
end
Util.remote("TaskUpdate").OnClientEvent:Connect(renderTasks)

-- ---------------------------------------------------------------- stamina
local stamBack = frame("Stamina", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -64),
	Size = UDim2.fromOffset(180, 4),
	BackgroundTransparency = 0.7,
	BackgroundColor3 = Color3.new(0, 0, 0),
	ZIndex = 58,
	Visible = false,
})
local stamFill = frame("Fill", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 0.2,
	BackgroundColor3 = Color3.fromRGB(220, 220, 200),
	ZIndex = 59,
}, stamBack)

-- ---------------------------------------------------------------- fx
local shakeUntil = 0
local function doGlitch(dur: number)
	local t0 = os.clock()
	band.Visible = true
	while os.clock() - t0 < dur do
		glitch.BackgroundTransparency = rng:NextNumber(0.75, 0.95)
		glitch.BackgroundColor3 = rng:NextNumber() < 0.5 and Color3.new(1, 1, 1) or Color3.fromRGB(40, 255, 120)
		band.Position = UDim2.fromScale(0, rng:NextNumber())
		band.Size = UDim2.new(1, 0, 0, rng:NextInteger(10, 80))
		task.wait(0.03)
	end
	glitch.BackgroundTransparency = 1
	band.Visible = false
end

local function dawn()
	blackout.BackgroundColor3 = Color3.fromRGB(255, 240, 220)
	TweenService:Create(blackout, TweenInfo.new(6), { BackgroundTransparency = 0 }):Play()
	task.wait(6.5)
	local title = label("Ending", {
		Text = "UMAGA NA.",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(0.8, 0.1),
		TextScaled = true,
		TextColor3 = Color3.fromRGB(40, 35, 30),
		TextStrokeTransparency = 1,
		TextTransparency = 1,
		ZIndex = 95,
	})
	local sub = label("EndingSub", {
		Text = "5:30 AM — Km 47\nNakaligtas ka sa isang gabi. Pero bukas, night shift ka ulit.\n[You survived one night. Tomorrow you're on the night shift again.]",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0.16),
		TextScaled = true,
		TextColor3 = Color3.fromRGB(70, 60, 50),
		TextStrokeTransparency = 1,
		TextTransparency = 1,
		ZIndex = 95,
	})
	TweenService:Create(title, TweenInfo.new(3), { TextTransparency = 0 }):Play()
	task.wait(2)
	TweenService:Create(sub, TweenInfo.new(3), { TextTransparency = 0 }):Play()
end

localFX.Event:Connect(function(kind: string, a: any)
	if kind == "Glitch" then
		task.spawn(doGlitch, a or 0.3)
	elseif kind == "Shake" then
		shakeUntil = os.clock() + (a or 0.3)
	elseif kind == "Blackout" then
		blackout.BackgroundTransparency = 0
		task.delay(a or 0.5, function()
			TweenService:Create(blackout, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		end)
	end
end)
Util.remote("ScreenFX").OnClientEvent:Connect(function(kind: string, a: any)
	if kind == "Dawn" then
		task.spawn(dawn)
	else
		localFX:Fire(kind, a)
	end
end)
-- horror events that only need a screen reaction
Util.remote("Horror").OnClientEvent:Connect(function(name: string)
	if name == "RestroomKnock" or name == "TricycleLights" then
		task.spawn(doGlitch, 0.12)
	end
end)

-- ---------------------------------------------------------------- intro
task.spawn(function()
	blackout.BackgroundTransparency = 0
	local title = label("Title", {
		Text = "HATINGGABI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromScale(0.7, 0.12),
		TextScaled = true,
		TextColor3 = Color3.fromRGB(220, 215, 200),
		TextTransparency = 1,
		ZIndex = 95,
	})
	local sub = label("Sub", {
		Text = "Km 47, Sta. Lucia — 2:30 ng madaling-araw",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.53),
		Size = UDim2.fromScale(0.7, 0.04),
		TextScaled = true,
		TextColor3 = Color3.fromRGB(160, 160, 150),
		TextTransparency = 1,
		ZIndex = 95,
	})
	TweenService:Create(title, TweenInfo.new(2), { TextTransparency = 0 }):Play()
	task.wait(1.2)
	TweenService:Create(sub, TweenInfo.new(2), { TextTransparency = 0 }):Play()
	task.wait(3.5)
	TweenService:Create(title, TweenInfo.new(1.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	TweenService:Create(sub, TweenInfo.new(1.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	TweenService:Create(blackout, TweenInfo.new(3), { BackgroundTransparency = 1 }):Play()
	task.wait(3)
	title:Destroy()
	sub:Destroy()
end)

-- ---------------------------------------------------------------- per-frame
local t = 0
local nextBand = 4
local nextGrain = 0
local camera = workspace.CurrentCamera
RunService.RenderStepped:Connect(function(dt)
	t += dt
	-- grain jitter
	if grain and t > nextGrain then
		nextGrain = t + 0.05
		grain.Image = grainIds[rng:NextInteger(1, 3)] ~= "" and grainIds[rng:NextInteger(1, 3)] or grain.Image
		grain.Position = UDim2.fromOffset(-rng:NextInteger(0, 255), -rng:NextInteger(0, 255))
	end
	-- occasional tracking band drifting down
	if t > nextBand and not band.Visible then
		nextBand = t + rng:NextNumber(8, 20)
		task.spawn(function()
			band.Visible = true
			band.Size = UDim2.new(1, 0, 0, rng:NextInteger(14, 34))
			local y = -0.05
			while y < 1.05 do
				y += 0.012
				band.Position = UDim2.fromScale(0, y)
				RunService.RenderStepped:Wait()
			end
			band.Visible = false
		end)
	end
	-- timestamp
	local minutes = workspace:GetAttribute("HG_Minutes") or Config.START_MINUTES
	local secs = math.floor((workspace:GetAttribute("HG_Elapsed") or 0) * 7.5) % 60
	stampText.Text = string.format("%s :%02d\nDIS. 07 1998", Util.formatClock(minutes), secs)
	playText.TextTransparency = (math.floor(t * 1.2) % 2 == 0) and 0 or 0.35
	spText.TextTransparency = 0.1

	-- stamina
	local s = player:GetAttribute("Stamina") or 1
	stamBack.Visible = s < 0.98
	stamFill.Size = UDim2.fromScale(s, 1)

	-- hide HUD bits while looking at CCTV (it has its own overlay)
	local inCCTV = player:GetAttribute("HG_InCCTV") == true
	taskFrame.Visible = not inCCTV
	playText.Visible = not inCCTV
	spText.Visible = not inCCTV
	stampText.Visible = not inCCTV

	-- screen shake
	if os.clock() < shakeUntil then
		camera.CFrame = camera.CFrame * CFrame.Angles(rng:NextNumber(-1, 1) * 0.01, rng:NextNumber(-1, 1) * 0.01, 0)
	end
end)
