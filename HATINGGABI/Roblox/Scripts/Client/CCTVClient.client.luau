-- HATINGGABI - CCTV viewer (StarterPlayerScripts.CCTVClient)
-- Scriptable camera through Map.CCTVViews.CAM1..CAM4 with a VHS-style overlay.
-- While viewing: anything tagged HG_NoCCTV disappears (the customer who isn't there),
-- and sometimes the camera shows a figure that isn't there in the real world.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Util = require(Modules.Util)
local Lines = require(Modules.HorrorLines)
local CCTVRE = Util.remote("CCTVState")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local rng = Random.new()

local viewing = false
local camIndex = 1
local fakeFigure: Model? = nil
local hidden: { [BasePart]: number } = {}
local gui: ScreenGui? = nil
local label: TextLabel? = nil
local stamp: TextLabel? = nil
local cc: ColorCorrectionEffect? = nil
local savedType: Enum.CameraType = Enum.CameraType.Custom
local savedFov = 70
local timesViewed = 0

local CAM_NAMES = { "CAM 1  LOOB NG TINDAHAN", "CAM 2  HARAPAN", "CAM 3  CR / GILID", "CAM 4  HIGHWAY", "CAM 5  SULOK NG TINDAHAN",
	"CAM 6  KAHERA", "CAM 7  LIKOD / GENERATOR", "CAM 8  PARADAHAN" }

local function views(): { BasePart }
	local map = workspace:FindFirstChild("Map")
	local f = map and map:FindFirstChild("CCTVViews")
	local list = {}
	for i = 1, 12 do
		local p = f and f:FindFirstChild("CAM" .. i)
		if p then
			table.insert(list, p :: BasePart)
		else
			break
		end
	end
	return list
end

local function buildGui()
	local g = Instance.new("ScreenGui")
	g.Name = "HG_CCTV"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 20
	g.Enabled = false

	-- Guard: shown while this camera is broken or the station has no power
	local dead = Instance.new("TextLabel")
	dead.Name = "NoSignal"
	dead.Size = UDim2.fromScale(1, 1)
	dead.BackgroundColor3 = Color3.fromRGB(8, 10, 9)
	dead.BorderSizePixel = 0
	dead.Font = Enum.Font.Code
	dead.TextSize = 34
	dead.TextColor3 = Color3.fromRGB(196, 214, 196)
	dead.Visible = false
	dead.Parent = g

	local border = Instance.new("Frame")
	border.Name = "Border"
	border.BackgroundTransparency = 1
	border.Size = UDim2.fromScale(1, 1)
	border.Parent = g
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(200, 220, 200)
	stroke.Thickness = 2
	stroke.Transparency = 0.5
	stroke.Parent = border
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 24)
	pad.PaddingLeft = UDim.new(0, 28)
	pad.PaddingRight = UDim.new(0, 28)
	pad.PaddingBottom = UDim.new(0, 24)
	pad.Parent = border

	local function text(name: string, pos: UDim2, anchor: Vector2, align: Enum.TextXAlignment, size: number): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Position = pos
		t.AnchorPoint = anchor
		t.Size = UDim2.new(0.6, 0, 0, size + 6)
		t.Font = Enum.Font.Code
		t.TextSize = size
		t.TextColor3 = Color3.fromRGB(225, 240, 225)
		t.TextStrokeTransparency = 0.6
		t.TextXAlignment = align
		t.Parent = border
		return t
	end
	label = text("Cam", UDim2.fromScale(0, 0), Vector2.new(0, 0), Enum.TextXAlignment.Left, 22)
	local rec = text("Rec", UDim2.fromScale(1, 0), Vector2.new(1, 0), Enum.TextXAlignment.Right, 22)
	rec.Text = "● REC"
	rec.TextColor3 = Color3.fromRGB(230, 60, 50)
	stamp = text("Stamp", UDim2.fromScale(1, 1), Vector2.new(1, 1), Enum.TextXAlignment.Right, 20)
	local hint = text("Hint", UDim2.fromScale(0, 1), Vector2.new(0, 1), Enum.TextXAlignment.Left, 16)
	hint.Text = "[A/D] palit ng camera   [Q] lumabas"

	local function button(txt: string, pos: UDim2, cb: () -> ())
		local b = Instance.new("TextButton")
		b.Text = txt
		b.Font = Enum.Font.Code
		b.TextSize = 22
		b.TextColor3 = Color3.new(1, 1, 1)
		b.BackgroundColor3 = Color3.fromRGB(20, 25, 20)
		b.BackgroundTransparency = 0.35
		b.Size = UDim2.fromOffset(78, 48)
		b.AnchorPoint = Vector2.new(0.5, 1)
		b.Position = pos
		b.Parent = border
		b.Activated:Connect(cb)
	end
	button("◀", UDim2.new(0.5, -96, 1, 0), function()
		camIndex = (camIndex - 2) % math.max(#views(), 1) + 1
	end)
	button("✕", UDim2.new(0.5, 0, 1, 0), function()
		_G.HG_CloseCCTV()
	end)
	button("▶", UDim2.new(0.5, 96, 1, 0), function()
		camIndex = camIndex % math.max(#views(), 1) + 1
	end)

	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
end

local function hideNoCCTV(hide: boolean)
	if hide then
		for _, m in CollectionService:GetTagged("HG_NoCCTV") do
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and not hidden[d] then
					hidden[d] = d.Transparency
					d.Transparency = 1
				end
			end
		end
	else
		for p, t in hidden do
			if p.Parent then
				p.Transparency = t
			end
		end
		table.clear(hidden)
	end
end

local function spawnFake()
	-- a figure that exists only on the monitor
	local stage = workspace:GetAttribute("HG_Stage") or 0
	if stage < 1 or rng:NextNumber() > 0.45 then
		return
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local t = assets and assets:FindFirstChild("HorrorProps") and assets.HorrorProps:FindFirstChild("Silhouette")
	local anchors = workspace:FindFirstChild("HorrorObjects") and workspace.HorrorObjects:FindFirstChild("Anchors")
	if not t or not anchors then
		return
	end
	-- behind the counter = right behind the player sitting at the monitor
	local spot = rng:NextNumber() < 0.6 and anchors:FindFirstChild("BehindCounter") or anchors:FindFirstChild("CoconutPerson")
	if not spot then
		return
	end
	local m = (t :: Model):Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.Anchored = true
			d.Transparency = 1
		end
	end
	m:PivotTo((spot :: BasePart).CFrame)
	m.Parent = workspace
	fakeFigure = m
end

local function setFakeVisible(on: boolean)
	if fakeFigure then
		for _, d in fakeFigure:GetDescendants() do
			if d:IsA("BasePart") then
				d.Transparency = on and 0 or 1
			end
		end
	end
end

local function open()
	if viewing then
		return
	end
	if not gui then
		buildGui()
	end
	viewing = true
	timesViewed += 1
	player:SetAttribute("HG_Frozen", true)
	player:SetAttribute("HG_InCCTV", true)
	savedType = camera.CameraType
	savedFov = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 78
	cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "HG_CCTVGrade"
	cc.Saturation = -0.85
	cc.Contrast = 0.25
	cc.Brightness = 0.04
	cc.TintColor = Color3.fromRGB(200, 235, 205)
	cc.Parent = camera
	hideNoCCTV(true)
	spawnFake()
	if player:GetAttribute("HG_CustomerPresent") then
		task.delay(2.5, function()
			local b = player.PlayerGui:FindFirstChild("GameUI") and player.PlayerGui.GameUI:FindFirstChild("LocalSubtitle")
			if b and viewing then
				(b :: BindableEvent):Fire(Lines.Thoughts.CCTVMissing, 5)
			end
		end)
	end
	gui.Enabled = true
	ContextActionService:BindActionAtPriority("HG_CCTV", function(_, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Sink
		end
		local k = input.KeyCode
		if k == Enum.KeyCode.A or k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft then
			camIndex = (camIndex - 2) % math.max(#views(), 1) + 1
		elseif k == Enum.KeyCode.D or k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadRight then
			camIndex = camIndex % math.max(#views(), 1) + 1
		elseif k == Enum.KeyCode.Q or k == Enum.KeyCode.Escape or k == Enum.KeyCode.ButtonB or k == Enum.KeyCode.Backspace then
			_G.HG_CloseCCTV()
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.A, Enum.KeyCode.D, Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Q,
		Enum.KeyCode.Backspace, Enum.KeyCode.ButtonB, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight, Enum.KeyCode.W, Enum.KeyCode.S)
end

local function close()
	if not viewing then
		return
	end
	viewing = false
	ContextActionService:UnbindAction("HG_CCTV")
	if gui then
		gui.Enabled = false
	end
	if cc then
		cc:Destroy()
		cc = nil
	end
	hideNoCCTV(false)
	if fakeFigure then
		fakeFigure:Destroy()
		fakeFigure = nil
	end
	camera.CameraType = savedType
	camera.FieldOfView = savedFov
	player:SetAttribute("HG_Frozen", false)
	player:SetAttribute("HG_InCCTV", false)
	player:SetAttribute("J_Cam", nil)
end
_G.HG_CloseCCTV = close

CCTVRE.OnClientEvent:Connect(function(on: boolean)
	if on then
		open()
	else
		close()
	end
end)

local t = 0
RunService.RenderStepped:Connect(function(dt)
	if not viewing then
		return
	end
	t += dt
	local list = views()
	local v = list[camIndex]
	if v then
		-- slow security-camera pan
		local pan = math.sin(t * 0.25) * math.rad(9)
		camera.CFrame = v.CFrame * CFrame.Angles(0, pan, 0)
	end
	local off = workspace:GetAttribute("J_CCTVOff") == true
	local fault = off or (v ~= nil and v:GetAttribute("J_CamFault") == true)
	local dead = gui and gui:FindFirstChild("NoSignal") :: TextLabel?
	if dead then
		dead.Visible = fault
		dead.Text = off and "WALANG KURYENTE\n[NO POWER]" or "WALANG SIGNAL\n[CAMERA FAULT]"
	end
	player:SetAttribute("J_Cam", fault and 0 or camIndex) -- GuardClient reports it (camera check tasks)
	-- the fake figure only shows up on CAM1 / CAM3 depending on where it was put
	setFakeVisible(fakeFigure ~= nil and (camIndex == 1 or camIndex == 3) and math.floor(t * 8) % 23 ~= 0)
	hideNoCCTV(true)
	if label then
		label.Text = CAM_NAMES[camIndex] or ("CAM " .. camIndex)
	end
	if stamp then
		local mins = workspace:GetAttribute("HG_Minutes") or 150
		local secs = math.floor((workspace:GetAttribute("HG_Elapsed") or 0) * 7.5) % 60
		stamp.Text = string.format("12-07-1998  %s  :%02d", Util.formatClock(mins), secs)
	end
	if cc then
		cc.Brightness = (player:GetAttribute("HG_ReduceFlashing") == true) and 0.045 or (0.03 + math.random() * 0.03)
	end
end)

-- exit if the character dies
player.CharacterAdded:Connect(close)
local _ = UserInputService
local _l = Lighting
