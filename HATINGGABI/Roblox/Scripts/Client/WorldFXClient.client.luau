-- HATINGGABI - local world effects (StarterPlayerScripts.WorldFXClient)
-- ambient loops, clock hands, ceiling fans, candle + broken-light flicker, TV screen,
-- CCTV monitor screen, the Santo Niño that turns when nobody is looking, lights surge.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Util = require(Modules.Util)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local rng = Random.new()

local function partNamed(m: Instance, suffix: string): BasePart?
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == m.Name .. "_" .. suffix or d.Name == suffix) then
			return d
		end
	end
	return nil
end

local function frontFace(p: BasePart, front: Vector3): Enum.NormalId
	local best, bestDot = Enum.NormalId.Front, -2
	for _, n in Enum.NormalId:GetEnumItems() do
		local w = p.CFrame:VectorToWorldSpace(Vector3.FromNormalId(n))
		local d = w:Dot(front)
		if d > bestDot then
			best, bestDot = n, d
		end
	end
	return best
end

-- ---------------------------------------------------------------- ambient loops
local SERVER_CONTROLLED = { radio_static_loop = true, tv_static_loop = true, radio_voice = true }
local function tryLoop(s: Instance)
	if s:IsA("Sound") and s.Looped and s.SoundId ~= "" and not SERVER_CONTROLLED[s.Name] and not s.IsPlaying then
		s:Play()
	end
end
local function scanLoops(root: Instance)
	for _, d in root:GetDescendants() do
		tryLoop(d)
	end
	root.DescendantAdded:Connect(function(d)
		task.defer(tryLoop, d)
	end)
end
for _, n in { "AmbientSounds", "EnvironmentalAudio" } do
	local f = SoundService:FindFirstChild(n)
	if f then
		for _, s in f:GetChildren() do
			tryLoop(s)
		end
	end
end
scanLoops(workspace:WaitForChild("Map", 30) or workspace)
for _, n in { "GasStation", "ConvenienceStore", "Environment", "Decorations", "HorrorObjects" } do
	local f = workspace:FindFirstChild(n)
	if f then
		scanLoops(f)
	end
end

-- the drone swells as the night goes on
local drone = SoundService:FindFirstChild("AmbientSounds") and SoundService.AmbientSounds:FindFirstChild("horror_drone_loop") :: Sound?

-- ---------------------------------------------------------------- registries (models may stream in later)
local clocks: { { hour: BasePart, minute: BasePart, center: Vector3, axis: Vector3, h0: CFrame, m0: CFrame } } = {}
local fans: { { part: BasePart, base: CFrame, speed: number } } = {}
local candles: { { light: Light, base: number } } = {}
local flickers: { { light: Light, base: number, part: BasePart? } } = {}
local tvs: { [Model]: { gui: SurfaceGui, noise: Frame, msg: TextLabel } } = {}
local monitors: { { gui: SurfaceGui, text: TextLabel } } = {}
local santo: Model? = nil
local santoBase: CFrame? = nil

local function registerModel(m: Instance)
	if not m:IsA("Model") then
		return
	end
	if m:GetAttribute("Clock") then
		local h, mi = partNamed(m, "HourHand"), partNamed(m, "MinuteHand")
		if h and mi then
			local cf = m:GetBoundingBox()
			table.insert(clocks, { hour = h, minute = mi, center = cf.Position, axis = m:GetPivot().LookVector, h0 = h.CFrame, m0 = mi.CFrame })
		end
	elseif m:GetAttribute("Fan") then
		local b = partNamed(m, "Blades")
		if b then
			table.insert(fans, { part = b, base = b.CFrame, speed = rng:NextNumber(4.5, 6.5) })
		end
	elseif m.Name == "OldTV" and m:GetAttribute("Interact") then
		local s = partNamed(m, "Screen")
		if s then
			local g = Instance.new("SurfaceGui")
			g.Name = "TVGui"
			g.Face = frontFace(s, m:GetPivot().LookVector)
			g.LightInfluence = 0
			g.Brightness = 2
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = 30
			g.ClipsDescendants = true
			g.Parent = s
			local noise = Instance.new("Frame")
			noise.Size = UDim2.fromScale(1, 1)
			noise.BackgroundColor3 = Color3.fromRGB(120, 120, 120)
			noise.Visible = false
			noise.Parent = g
			local grainId = Config.image("grain_a")
			if grainId ~= "" then
				local img = Instance.new("ImageLabel")
				img.Name = "Grain"
				img.Size = UDim2.fromScale(1, 1)
				img.BackgroundTransparency = 1
				img.Image = grainId
				img.ScaleType = Enum.ScaleType.Tile
				img.TileSize = UDim2.fromOffset(64, 64)
				img.Parent = noise
			end
			local msg = Instance.new("TextLabel")
			msg.Size = UDim2.fromScale(1, 1)
			msg.BackgroundTransparency = 1
			msg.TextScaled = true
			msg.Font = Enum.Font.Code
			msg.TextColor3 = Color3.fromRGB(240, 240, 240)
			msg.TextStrokeTransparency = 0.3
			msg.Text = ""
			msg.Parent = noise
			tvs[m] = { gui = g, noise = noise, msg = msg }
		end
	elseif m.Name == "CCTVMonitor" and m:GetAttribute("Interact") then
		local s = partNamed(m, "Screen")
		if s then
			local g = Instance.new("SurfaceGui")
			g.Face = frontFace(s, m:GetPivot().LookVector)
			g.LightInfluence = 0
			g.Brightness = 1.6
			g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			g.PixelsPerStud = 40
			g.Parent = s
			local bg = Instance.new("Frame")
			bg.Size = UDim2.fromScale(1, 1)
			bg.BackgroundColor3 = Color3.fromRGB(16, 30, 20)
			bg.Parent = g
			local grid = Instance.new("UIGridLayout")
			grid.CellSize = UDim2.fromScale(0.48, 0.46)
			grid.CellPadding = UDim2.fromScale(0.02, 0.04)
			grid.Parent = bg
			for i = 1, 4 do
				local c = Instance.new("TextLabel")
				c.BackgroundColor3 = Color3.fromRGB(38, 58, 42)
				c.TextColor3 = Color3.fromRGB(190, 230, 190)
				c.Font = Enum.Font.Code
				c.TextScaled = true
				c.Text = "CAM " .. i
				c.TextYAlignment = Enum.TextYAlignment.Top
				c.TextXAlignment = Enum.TextXAlignment.Left
				c.Parent = bg
			end
			local stamp = Instance.new("TextLabel")
			stamp.Size = UDim2.new(1, 0, 0.14, 0)
			stamp.Position = UDim2.fromScale(0, 0.86)
			stamp.BackgroundTransparency = 1
			stamp.TextColor3 = Color3.fromRGB(220, 240, 220)
			stamp.Font = Enum.Font.Code
			stamp.TextScaled = true
			stamp.ZIndex = 3
			stamp.Parent = g
			table.insert(monitors, { gui = g, text = stamp })
		end
	elseif m.Name == "SantoNino" and m:GetAttribute("Interact") then
		santo = m
		santoBase = m:GetPivot()
	end
end

local function registerTagged()
	table.clear(candles)
	for _, l in CollectionService:GetTagged("HG_Candle") do
		if l:IsA("Light") then
			table.insert(candles, { light = l, base = l.Brightness })
		end
	end
	table.clear(flickers)
	for _, l in CollectionService:GetTagged("HG_Flicker") do
		if l:IsA("Light") then
			table.insert(flickers, { light = l, base = l.Brightness, part = l.Parent and l.Parent:IsA("BasePart") and l.Parent or nil })
		end
	end
end

for _, d in workspace:GetDescendants() do
	registerModel(d)
end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("Model") then
		task.defer(registerModel, d)
	end
end)
registerTagged()
CollectionService:GetInstanceAddedSignal("HG_Candle"):Connect(registerTagged)
CollectionService:GetInstanceAddedSignal("HG_Flicker"):Connect(registerTagged)

-- ---------------------------------------------------------------- lights surge (local)
local surgeUntil = 0
local function lightsSurge(dur: number)
	surgeUntil = os.clock() + dur
end
task.spawn(function()
	local gui = player:WaitForChild("PlayerGui"):WaitForChild("GameUI", 30)
	local fxBus = gui and gui:WaitForChild("LocalFX", 30) :: BindableEvent?
	if fxBus then
		fxBus.Event:Connect(function(kind, dur)
			if kind == "LightsSurge" then
				lightsSurge(dur or 3)
			end
		end)
	end
end)

local surgeLights: { [Light]: number } = {}
local function applySurge(active: boolean)
	if active then
		for _, tag in { "HG_StoreLight", "HG_CanopyLight", "HG_CRLight" } do
			for _, l in CollectionService:GetTagged(tag) do
				if l:IsA("Light") then
					if not surgeLights[l] then
						surgeLights[l] = l.Brightness
					end
					if player:GetAttribute("HG_ReduceFlashing") == true then
						l.Brightness = surgeLights[l] * 0.45 -- steady dim instead of strobing
					else
						l.Brightness = surgeLights[l] * (rng:NextNumber() < 0.45 and 0.02 or rng:NextNumber(0.6, 1.6))
					end
				end
			end
		end
	else
		for l, b in surgeLights do
			if l.Parent then
				l.Brightness = b
			end
		end
		table.clear(surgeLights)
	end
end

-- ---------------------------------------------------------------- per-frame
local t = 0
local flickerNext = 0
local flickerOff: { [Light]: number } = {}

RunService.Heartbeat:Connect(function(dt)
	t += dt
	local minutes = workspace:GetAttribute("HG_Minutes") or Config.START_MINUTES

	-- clocks (hands modelled pointing at 12)
	for _, c in clocks do
		if c.hour.Parent then
			local hA = -((minutes / 60) % 12) / 12 * math.pi * 2
			local mA = -(minutes % 60) / 60 * math.pi * 2
			local rotH = CFrame.new(c.center) * CFrame.fromAxisAngle(c.axis, -hA) * CFrame.new(-c.center)
			local rotM = CFrame.new(c.center) * CFrame.fromAxisAngle(c.axis, -mA) * CFrame.new(-c.center)
			c.hour.CFrame = rotH * c.h0
			c.minute.CFrame = rotM * c.m0
		end
	end

	-- fans: spin only while the store lights are on
	local power = workspace:GetAttribute("StoreLightsOn") ~= false
	for _, f in fans do
		if f.part.Parent then
			if power then
				f.part.CFrame = f.part.CFrame * CFrame.Angles(0, f.speed * dt, 0)
			end
		end
	end

	-- candles
	for _, c in candles do
		if c.light.Parent then
			c.light.Brightness = c.base * (0.75 + math.noise(t * 3, c.base * 10) * 0.6 + rng:NextNumber() * 0.12)
		end
	end

	-- broken fluorescent / streetlight flicker
	if t > flickerNext and #flickers > 0 and player:GetAttribute("HG_ReduceFlashing") ~= true then
		flickerNext = t + rng:NextNumber(0.8, 4)
		local f = flickers[rng:NextInteger(1, #flickers)]
		if f.light.Parent and not flickerOff[f.light] then
			flickerOff[f.light] = t + rng:NextNumber(0.05, 0.4)
			f.light.Brightness = f.base * 0.05
		end
	end
	for l, untilT in flickerOff do
		if t > untilT then
			flickerOff[l] = nil
			for _, f in flickers do
				if f.light == l then
					l.Brightness = f.base
				end
			end
		end
	end

	-- surge
	if os.clock() < surgeUntil then
		applySurge(true)
	elseif next(surgeLights) then
		applySurge(false)
	end

	-- TV
	for m, tv in tvs do
		if not m.Parent then
			tvs[m] = nil
			continue
		end
		local on = m:GetAttribute("On") == true
		tv.noise.Visible = on
		if on then
			local msg = m:GetAttribute("Message")
			local g = rng:NextInteger(70, 170)
			tv.noise.BackgroundColor3 = Color3.fromRGB(g, g, g)
			local grain = tv.noise:FindFirstChild("Grain") :: ImageLabel?
			if grain then
				grain.Position = UDim2.fromOffset(rng:NextInteger(-32, 0), rng:NextInteger(-32, 0))
			end
			if msg then
				tv.noise.BackgroundColor3 = Color3.fromRGB(20, 0, 0)
				tv.msg.Text = (math.floor(t * 6) % 9 == 0) and "" or msg
			else
				tv.msg.Text = ""
			end
		end
	end

	-- CCTV monitor stamp
	for _, mo in monitors do
		mo.text.Text = Util.formatClock(minutes) .. "  ● REC"
	end

	-- Santo Niño: once Turned, it rotates the moment you aren't looking at it
	if santo and santoBase and santo.Parent and santo:GetAttribute("Turned") and not santo:GetAttribute("HG_LocalTurned") then
		local p = santo:GetPivot().Position
		if Util.lookAngle(camera, p) > 70 or not Util.canSee(camera, p + Vector3.new(0, 0.5, 0), { santo, player.Character :: Instance }) then
			santo:PivotTo(santoBase * CFrame.Angles(0, math.rad(150), 0))
			santo:SetAttribute("HG_LocalTurned", true)
		end
	end

	-- drone gets louder with the stage
	if drone then
		local stage = workspace:GetAttribute("HG_Stage") or 0
		drone.Volume = 0.05 + stage * 0.05
	end
end)
