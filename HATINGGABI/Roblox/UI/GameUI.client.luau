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
	-- Settings: Subtitles OFF hides dialogue lines
	if player:GetAttribute("HG_Subtitles") == false then
		return
	end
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
	-- Settings: Reduce Flashing -> no strobing colour flashes, only the slow tracking band
	local calm = player:GetAttribute("HG_ReduceFlashing") == true
	band.Visible = true
	while os.clock() - t0 < dur do
		if calm then
			band.Position = UDim2.fromScale(0, (os.clock() - t0) / dur)
			task.wait(0.03)
			continue
		end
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

-- ---------------------------------------------------------------- intro (cinematic v2)
-- Gas station + store establishing sequence: crane shot, low dolly under the canopy, pump close-up,
-- storefront push-in, approach to the window. Colour grade, depth of field, haze and an eerie
-- soundscape (sounds come from Config.Sounds). Press Space / click / tap to skip.
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

task.spawn(function()
	local camera = workspace.CurrentCamera
	local wasFrozen = player:GetAttribute("HG_Frozen") == true
	player:SetAttribute("HG_Frozen", true)
	blackout.BackgroundTransparency = 0

	local skip = false
	local skipConn = UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			skip = true
		end
	end)
	local function at(delay: number, fn: () -> ())
		task.delay(delay, function()
			if not skip then
				fn()
			end
		end)
	end

	-- ------------------------------------------------------------ sound design
	local introSounds: { Sound } = {}
	local function mkSound(name: string, vol: number, looped: boolean?, speed: number?): Sound?
		local id = if string.sub(name, 1, 13) == "rbxassetid://" then name else Config.sound(name)
		if id == "" then
			return nil
		end
		local snd = Instance.new("Sound")
		snd.Name = "HG_Intro_" .. name
		snd.SoundId = id
		snd.Volume = vol
		snd.Looped = looped or false
		snd.PlaybackSpeed = speed or 1
		snd.Parent = SoundService
		table.insert(introSounds, snd)
		return snd
	end
	local function fadeSound(snd: Sound?, vol: number, dur: number)
		if snd then
			TweenService:Create(snd, TweenInfo.new(dur), { Volume = vol }):Play()
		end
	end
	local function loopIn(name: string, vol: number, fade: number, speed: number?): Sound?
		local snd = mkSound(name, 0, true, speed)
		if snd then
			snd:Play()
			fadeSound(snd, vol, fade)
		end
		return snd
	end
	local function oneShot(name: string, vol: number, speed: number?)
		local snd = mkSound(name, vol, false, speed)
		if snd then
			snd:Play()
			snd.Ended:Once(function()
				snd:Destroy()
			end)
		end
	end

	-- ------------------------------------------------------------ cinematic look
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "HG_IntroGrade"
	cc.Parent = camera
	TweenService:Create(cc, TweenInfo.new(3), {
		Saturation = -0.35, Contrast = 0.14, Brightness = -0.06, TintColor = Color3.fromRGB(176, 196, 214),
	}):Play()
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "HG_IntroDOF"
	dof.FarIntensity = 0.5
	dof.NearIntensity = 0.35
	dof.FocusDistance = 90
	dof.InFocusRadius = 60
	dof.Parent = camera
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local createdAtmo = false
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Density, atmo.Offset, atmo.Haze, atmo.Glare = 0, 0, 0, 0
		atmo.Color = Color3.fromRGB(170, 185, 200)
		atmo.Decay = Color3.fromRGB(110, 120, 140)
		atmo.Parent = Lighting
		createdAtmo = true
	end
	local atmoOrig = { Density = atmo.Density, Haze = atmo.Haze }
	TweenService:Create(atmo, TweenInfo.new(4), { Density = math.max(atmo.Density, 0.36), Haze = math.max(atmo.Haze, 1.8) }):Play()

	-- ------------------------------------------------------------ letterbox + captions
	local BAR = 0.12
	local function bar(name: string, anchorY: number, posY: number): Frame
		return frame(name, {
			AnchorPoint = Vector2.new(0, anchorY),
			Position = UDim2.fromScale(0, posY),
			Size = UDim2.fromScale(1, 0),
			BackgroundTransparency = 0,
			BackgroundColor3 = Color3.new(0, 0, 0),
			ZIndex = 96,
		})
	end
	local topBar = bar("BarTop", 0, 0)
	local botBar = bar("BarBottom", 1, 1)
	local barInfo = TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(topBar, barInfo, { Size = UDim2.fromScale(1, BAR) }):Play()
	TweenService:Create(botBar, barInfo, { Size = UDim2.fromScale(1, BAR) }):Play()

	local cap1 = label("Cap1", {
		Text = "", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.06, 0, 0.84, 0),
		Size = UDim2.fromOffset(520, 26), TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(225, 228, 220), ZIndex = 97,
	})
	local cap2 = label("Cap2", {
		Text = "", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.06, 0, 0.84, 28),
		Size = UDim2.fromOffset(520, 22), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(170, 175, 165), ZIndex = 97,
	})
	local function typeText(l: TextLabel, text: string, delay: number)
		task.spawn(function()
			for i = 1, #text do
				if skip then
					return
				end
				l.Text = string.sub(text, 1, i)
				task.wait(delay)
			end
		end)
	end

	local title = label("Title", {
		Text = "HATINGGABI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.52, 0.12),
		TextScaled = true,
		TextColor3 = Color3.fromRGB(232, 226, 210),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		ZIndex = 97,
	})
	local hint = label("SkipHint", {
		Text = "[SPACE] Laktawan",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -10),
		Size = UDim2.fromOffset(200, 18),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTransparency = 0.5,
		ZIndex = 97,
	})

	-- ------------------------------------------------------------ shots
	camera.CameraType = Enum.CameraType.Scriptable
	local V = Vector3.new
	local shots = {
		{ -- 1: crane over the lot, gas station + store in frame
			p0 = V(-55, 20, -105), p1 = V(-34, 12, -86), l0 = V(0, 7, -25), l1 = V(0, 6.5, -26),
			f0 = 62, f1 = 52, d0 = 110, d1 = 90, radius = 80, dur = 8, style = Enum.EasingStyle.Quart, sway = 0.03,
		},
		{ -- 2: low dolly under the canopy between the pumps
			p0 = V(3, 2.4, -66), p1 = V(1, 2.1, -46), l0 = V(0, 5.5, -5), l1 = V(0, 5.8, -5),
			f0 = 58, f1 = 50, d0 = 48, d1 = 38, radius = 28, dur = 6.5, style = Enum.EasingStyle.Quad, sway = 0.05,
		},
		{ -- 3: low angle on the fuel pump, slightly tilted
			p0 = V(-9, 1.6, -55), p1 = V(-11.5, 1.7, -50), l0 = V(-18, 4.5, -40), l1 = V(-18, 4.8, -40),
			f0 = 40, f1 = 34, d0 = 15, d1 = 12.5, radius = 4, dur = 5.5, style = Enum.EasingStyle.Quad, sway = 0.04, r0 = -2, r1 = 3,
		},
		{ -- 4: slow push-in on the storefront sign
			p0 = V(-16, 2, -46), p1 = V(-7, 3.5, -31), l0 = V(-6, 7, -0.7), l1 = V(-1, 10.5, -0.7),
			f0 = 55, f1 = 42, d0 = 48, d1 = 34, radius = 22, dur = 6.5, style = Enum.EasingStyle.Quart, sway = 0.05,
		},
		{ -- 5: drifting up to the window, focus pulls to the dark interior
			p0 = V(-4, 3.4, -20), p1 = V(6, 4.0, -4), l0 = V(4, 4.5, 10), l1 = V(8, 4.4, 14),
			f0 = 50, f1 = 40, d0 = 34, d1 = 16, radius = 10, dur = 5.5, style = Enum.EasingStyle.Sine, sway = 0.06,
		},
	}
	local function setLook(s: any)
		camera.CFrame = CFrame.lookAt(s.p0, s.l0) * CFrame.Angles(0, 0, math.rad(s.r0 or 0))
		camera.FieldOfView = s.f0
		dof.FocusDistance = s.d0
		dof.InFocusRadius = s.radius
	end
	local function play(s: any)
		local t0 = os.clock()
		while not skip do
			local a = math.clamp((os.clock() - t0) / s.dur, 0, 1)
			local k = TweenService:GetValue(a, s.style, Enum.EasingDirection.Out) -- decelerates: slow-motion feel
			local now = os.clock()
			local sw = s.sway or 0.05
			local sway = Vector3.new(math.sin(now * 0.7) * sw, math.sin(now * 0.9) * sw * 0.6, 0)
			local roll = math.rad((s.r0 or 0) + ((s.r1 or 0) - (s.r0 or 0)) * k)
			camera.CFrame = CFrame.lookAt(s.p0:Lerp(s.p1, k) + sway, s.l0:Lerp(s.l1, k)) * CFrame.Angles(0, 0, roll)
			camera.FieldOfView = s.f0 + (s.f1 - s.f0) * k
			dof.FocusDistance = s.d0 + (s.d1 - s.d0) * k
			if a >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
	end
	local function fadeTo(transparency: number, dur: number)
		TweenService:Create(blackout, TweenInfo.new(dur), { BackgroundTransparency = transparency }):Play()
		local t0 = os.clock()
		while os.clock() - t0 < dur and not skip do
			task.wait()
		end
	end
	local function cutTo(s: any)
		fadeTo(0, 0.3)
		if skip then
			return
		end
		setLook(s)
		TweenService:Create(blackout, TweenInfo.new(0.7), { BackgroundTransparency = 1 }):Play()
	end

	local drone, wind, buzz, hum

	-- ---- shot 1
	setLook(shots[1])
	TweenService:Create(blackout, TweenInfo.new(3), { BackgroundTransparency = 1 }):Play()
	drone = loopIn("rbxassetid://140021816582186", 0.75, 5, 0.92) -- creepy music-box lullaby
	wind = loopIn("wind_trees_loop", 0.18, 4)
	loopIn("crickets_loop", 0.08, 5)
	at(1.5, function() typeText(cap1, "KM 47 - STA. LUCIA", 0.06) end)
	at(3.6, function() typeText(cap2, "2:30 NG MADALING-ARAW", 0.045) end)
		at(6.8, function()
		TweenService:Create(cap1, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(cap2, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	play(shots[1])

	-- ---- shot 2
	if not skip then
		cutTo(shots[2])
				play(shots[2])
	end

	-- ---- shot 3
	if not skip then
		cutTo(shots[3])
		buzz = nil
		play(shots[3])
		fadeSound(buzz, 0, 1.2)
	end

	-- ---- shot 4 (title)
	if not skip then
		cutTo(shots[4])
		at(0.8, function() oneShot("stinger_soft", 0.45) end)
		at(1.2, function()
			TweenService:Create(title, TweenInfo.new(2.2), { TextTransparency = 0, TextStrokeTransparency = 0.5 }):Play()
			TweenService:Create(title, TweenInfo.new(6, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0.56, 0.13) }):Play()
		end)
		at(5, function()
			TweenService:Create(title, TweenInfo.new(1.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end)
		play(shots[4])
	end

	-- ---- shot 5
	if not skip then
		cutTo(shots[5])
		hum = loopIn("fluorescent_hum_loop", 0.12, 2)
		play(shots[5])
	end

	-- ---- hand over to the player's first-person view
	skipConn:Disconnect()
	hint:Destroy()
	for _, snd in introSounds do
		if snd.Parent then
			fadeSound(snd, 0, 2)
		end
	end
	TweenService:Create(blackout, TweenInfo.new(1.2), { BackgroundTransparency = 0 }):Play()
	task.wait(1.3)
	title:Destroy()
	cap1:Destroy()
	cap2:Destroy()

	local char = player.Character or player.CharacterAdded:Wait()
	local hum2 = char:WaitForChild("Humanoid", 10)
	camera.CameraSubject = hum2
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = Config.FIELD_OF_VIEW
	task.wait(0.3)
	TweenService:Create(blackout, TweenInfo.new(2.5), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(topBar, TweenInfo.new(1.2), { Size = UDim2.fromScale(1, 0) }):Play()
	TweenService:Create(botBar, TweenInfo.new(1.2), { Size = UDim2.fromScale(1, 0) }):Play()
	-- release the look
	TweenService:Create(cc, TweenInfo.new(2.5), { Saturation = 0, Contrast = 0, Brightness = 0, TintColor = Color3.new(1, 1, 1) }):Play()
	TweenService:Create(dof, TweenInfo.new(1.5), { FarIntensity = 0, NearIntensity = 0 }):Play()
	if createdAtmo then
		TweenService:Create(atmo, TweenInfo.new(2.5), { Density = 0, Haze = 0 }):Play()
	else
		TweenService:Create(atmo, TweenInfo.new(2.5), atmoOrig):Play()
	end
	if not wasFrozen then
		player:SetAttribute("HG_Frozen", false)
	end
	task.wait(2.7)
	cc:Destroy()
	dof:Destroy()
	if createdAtmo then
		atmo:Destroy()
	end
	for _, snd in introSounds do
		if snd.Parent then
			snd:Destroy()
		end
	end
	topBar:Destroy()
	botBar:Destroy()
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
	if os.clock() < shakeUntil and player:GetAttribute("HG_CameraShake") ~= false then
		camera.CFrame = camera.CFrame * CFrame.Angles(rng:NextNumber(-1, 1) * 0.01, rng:NextNumber(-1, 1) * 0.01, 0)
	end
end)
