-- HATINGGABI - settings menu (StarterPlayerScripts.SettingsMenu)
-- Press [T] (or the gear button) to open. Every option is a player attribute that the
-- game scripts read live:
--   HG_Brightness     0..1  -> screen brightness (ColorCorrection in Lighting)
--   HG_CameraShake    bool  -> GameUI screen shake on scares
--   HG_HeadBob        bool  -> FirstPersonController walking bob
-- Changes are sent to ServerScriptService.SettingsStore, which saves them in a DataStore.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local DEFAULTS = {
	HG_Brightness = 0.5,
	HG_CameraShake = true,
	HG_HeadBob = true,
}
for k, v in DEFAULTS do
	if player:GetAttribute(k) == nil then
		player:SetAttribute(k, v)
	end
end

-- ---------------------------------------------------------------- palette (minimal PSX horror)
local WHITE = Color3.fromRGB(235, 235, 230)
local BLACK = Color3.fromRGB(0, 0, 0)
local FONT = Enum.Font.Code
local HOVER_T = 0.93 -- row highlight transparency

-- ---------------------------------------------------------------- brightness effect
local bright = Lighting:FindFirstChild("HG_UserBrightness") :: ColorCorrectionEffect?
if not bright then
	bright = Instance.new("ColorCorrectionEffect")
	bright.Name = "HG_UserBrightness"
	bright.Parent = Lighting
end
local MIN_B, MAX_B = -0.15, 0.3
local function applyBrightness()
	local v = player:GetAttribute("HG_Brightness") or 0.5
	-- 0.5 = game default (no change)
	if v >= 0.5 then
		bright.Brightness = (v - 0.5) * 2 * MAX_B
	else
		bright.Brightness = (0.5 - v) * 2 * MIN_B
	end
end
applyBrightness()
player:GetAttributeChangedSignal("HG_Brightness"):Connect(applyBrightness)

-- ---------------------------------------------------------------- save to server
local remote = ReplicatedStorage:WaitForChild("HG_SettingsSave", 10) :: RemoteEvent?
local pending = false
local function pushSave()
	if not remote or pending then
		return
	end
	pending = true
	task.delay(0.6, function()
		pending = false
		local data = {}
		for k in DEFAULTS do
			data[k] = player:GetAttribute(k)
		end
		remote:FireServer(data)
	end)
end

-- ---------------------------------------------------------------- gui helpers
local gui = Instance.new("ScreenGui")
gui.Name = "HG_Settings"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 40
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end
local function stroke(o: Instance, transparency: number)
	return make("UIStroke", {
		Color = WHITE,
		Thickness = 1,
		Transparency = transparency,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, o)
end
local function text(props: { [string]: any }, parent: Instance): TextLabel
	props.BackgroundTransparency = 1
	props.Font = props.Font or FONT
	props.TextColor3 = props.TextColor3 or WHITE
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return make("TextLabel", props, parent)
end
-- subtle highlight on hover (instant, no tween)
local function hover(target: GuiObject, highlight: GuiObject, onT: number, offT: number)
	target.MouseEnter:Connect(function()
		highlight.BackgroundTransparency = onT
	end)
	target.MouseLeave:Connect(function()
		highlight.BackgroundTransparency = offT
	end)
end

-- small settings button (bottom-left)
local gear = make("TextButton", {
	Name = "Gear",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 18, 1, -18),
	Size = UDim2.fromOffset(176, 28),
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
	Font = FONT,
	TextSize = 14,
	TextColor3 = WHITE,
	Text = "⚙  SETTINGS  [T]",
	AutoButtonColor = false,
}, gui)
stroke(gear, 0.7)
hover(gear, gear, 0.25, 0.5)

-- dim the game behind the panel (still visible)
local shade = make("Frame", {
	Name = "Shade",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.6,
	BorderSizePixel = 0,
	Visible = false,
}, gui)

local PW, PH = 480, 344
local panel = make("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(PW, PH),
	BackgroundColor3 = BLACK,
	BackgroundTransparency = 0.22,
	BorderSizePixel = 0,
	Visible = false,
}, gui)
stroke(panel, 0.55)
-- shrink to fit small screens
local scale = make("UIScale", {}, panel)
local function fit()
	local vp = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.min(1, (vp.Y - 40) / PH, (vp.X - 30) / PW)
end
fit()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

-- header
text({
	Name = "Title",
	Position = UDim2.fromOffset(0, 22),
	Size = UDim2.new(1, 0, 0, 30),
	TextSize = 24,
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "SETTINGS",
}, panel)
make("Frame", {
	Name = "Rule",
	Position = UDim2.fromOffset(24, 64),
	Size = UDim2.new(1, -48, 0, 1),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 0.6,
	BorderSizePixel = 0,
}, panel)

local list = make("Frame", {
	Name = "List",
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(24, 76),
	Size = UDim2.new(1, -48, 0, 196),
}, panel)
make("UIListLayout", { Padding = UDim.new(0, 0), SortOrder = Enum.SortOrder.LayoutOrder }, list)

-- CLOSE button (bottom)
local closeBtn = make("TextButton", {
	Name = "Close",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -22),
	Size = UDim2.fromOffset(150, 32),
	BackgroundColor3 = WHITE,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Font = FONT,
	TextSize = 16,
	TextColor3 = WHITE,
	Text = "CLOSE",
	AutoButtonColor = false,
	Modal = true, -- frees the mouse in first person while the menu is open
}, panel)
stroke(closeBtn, 0.4)
hover(closeBtn, closeBtn, 0.85, 1)

local function row(order: number, title: string, desc: string, height: number): Frame
	local r = make("Frame", {
		Name = title,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, list)
	-- thin separator under each row
	make("Frame", {
		Name = "Line",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
	}, r)
	-- marker bar shown on hover
	local marker = make("Frame", {
		Name = "Marker",
		Position = UDim2.fromOffset(0, 8),
		Size = UDim2.new(0, 2, 1, -16),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		Visible = false,
	}, r)
	r.MouseEnter:Connect(function()
		r.BackgroundTransparency = HOVER_T
		marker.Visible = true
	end)
	r.MouseLeave:Connect(function()
		r.BackgroundTransparency = 1
		marker.Visible = false
	end)
	text({
		Name = "Title",
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -150, 0, 20),
		TextSize = 17,
		Text = title,
	}, r)
	text({
		Name = "Desc",
		Position = UDim2.fromOffset(14, 32),
		Size = UDim2.new(1, -150, 0, 14),
		TextSize = 12,
		TextTransparency = 0.5,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = desc,
	}, r)
	return r
end

-- ON/OFF switch (the whole row is clickable)
local function toggleRow(order: number, attr: string, title: string, desc: string)
	local r = row(order, title, desc, 58)
	local track = make("Frame", {
		Name = "Switch",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(44, 20),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
	}, r)
	local trackStroke = stroke(track, 0)
	local knob = make("Frame", {
		Name = "Knob",
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
	}, track)
	local state = text({
		Name = "State",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -70, 0.5, 0),
		Size = UDim2.fromOffset(40, 20),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, r)
	local function refresh()
		local on = player:GetAttribute(attr) == true
		track.BackgroundTransparency = on and 0.82 or 1
		trackStroke.Transparency = on and 0 or 0.5
		knob.Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
		knob.BackgroundTransparency = on and 0 or 0.55
		state.Text = on and "ON" or "OFF"
		state.TextTransparency = on and 0 or 0.5
	end
	refresh()
	player:GetAttributeChangedSignal(attr):Connect(refresh)
	local hit = make("TextButton", {
		Name = "Hit",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		ZIndex = 3,
	}, r)
	hit.Activated:Connect(function()
		player:SetAttribute(attr, not (player:GetAttribute(attr) == true))
		pushSave()
	end)
end

-- slider
local function sliderRow(order: number, attr: string, title: string, desc: string)
	local r = row(order, title, desc, 80)
	local value = text({
		Name = "Value",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 10),
		Size = UDim2.fromOffset(60, 20),
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, r)
	text({
		Position = UDim2.new(0, 14, 0, 52), Size = UDim2.fromOffset(50, 16),
		TextSize = 11, TextTransparency = 0.5, Text = "DARK",
	}, r)
	text({
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 52), Size = UDim2.fromOffset(56, 16),
		TextSize = 11, TextTransparency = 0.5, TextXAlignment = Enum.TextXAlignment.Right, Text = "BRIGHT",
	}, r)
	-- invisible hit area around the thin line
	local bar = make("TextButton", {
		Name = "Bar",
		Position = UDim2.new(0, 64, 0, 50),
		Size = UDim2.new(1, -134, 0, 20),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
	}, r)
	make("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.7,
		BorderSizePixel = 0,
	}, bar)
	local fill = make("Frame", {
		Name = "Fill",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
	}, bar)
	local handle = make("Frame", {
		Name = "Handle",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(6, 16),
		BackgroundColor3 = WHITE,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, bar)
	local function refresh()
		local v = player:GetAttribute(attr) or 0.5
		fill.Size = UDim2.new(v, 0, 0, 2)
		handle.Position = UDim2.fromScale(v, 0.5)
		value.Text = string.format("%d%%", math.floor(v * 100 + 0.5))
	end
	refresh()
	player:GetAttributeChangedSignal(attr):Connect(refresh)
	local dragging = false
	local function setFromX(x: number)
		local p = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		p = math.floor(p * 20 + 0.5) / 20 -- 5% steps
		player:SetAttribute(attr, p)
	end
	bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			pushSave()
		end
	end)
end

sliderRow(1, "HG_Brightness", "Brightness", "Adjust screen brightness (50% = default).")
toggleRow(2, "HG_CameraShake", "Camera Shake", "Screen shakes during scares and impacts.")
toggleRow(3, "HG_HeadBob", "Head Bobbing", "Camera moves gently while walking.")

-- ---------------------------------------------------------------- open / close
local function setOpen(open: boolean)
	if open == panel.Visible then
		return
	end
	panel.Visible = open
	shade.Visible = open
	gear.Visible = not open
	UserInputService.MouseIconEnabled = true
end
closeBtn.Activated:Connect(function()
	setOpen(false)
end)
gear.Activated:Connect(function()
	setOpen(not panel.Visible)
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode ~= Enum.KeyCode.T or UserInputService:GetFocusedTextBox() then
		return
	end
	local _ = processed
	setOpen(not panel.Visible)
end)
-- hide the hint button while the CCTV overlay is up
player:GetAttributeChangedSignal("HG_InCCTV"):Connect(function()
	gear.Visible = not panel.Visible and player:GetAttribute("HG_InCCTV") ~= true
end)
