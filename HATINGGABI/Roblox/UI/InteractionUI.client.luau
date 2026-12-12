-- HATINGGABI - interaction UI (StarterGui.InteractionUI.Controller)
-- crosshair dot, custom ProximityPrompt rendering (keyboard / gamepad / touch),
-- dialogue box with choices (BindableFunction ShowDialogue(speaker, text, choices) -> index).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local gui = script.Parent :: ScreenGui
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 12

for _, c in gui:GetChildren() do
	if c ~= script then
		c:Destroy()
	end
end

-- ---------------------------------------------------------------- crosshair
local dot = Instance.new("Frame")
dot.Name = "Crosshair"
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.Size = UDim2.fromOffset(4, 4)
dot.BackgroundColor3 = Color3.fromRGB(235, 235, 225)
dot.BackgroundTransparency = 0.35
dot.BorderSizePixel = 0
dot.Visible = false -- no dot in the middle of the screen
dot.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = dot

-- ---------------------------------------------------------------- prompt
local promptBox = Instance.new("TextButton")
promptBox.Name = "Prompt"
promptBox.AutoButtonColor = false
promptBox.Text = ""
promptBox.AnchorPoint = Vector2.new(0.5, 0)
promptBox.Position = UDim2.new(0.5, 0, 0.5, 26)
promptBox.Size = UDim2.fromOffset(320, 46)
promptBox.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
promptBox.BackgroundTransparency = 0.45
promptBox.BorderSizePixel = 0
promptBox.Visible = false
promptBox.Parent = gui
local pc = Instance.new("UICorner")
pc.CornerRadius = UDim.new(0, 4)
pc.Parent = promptBox

local keyLabel = Instance.new("TextLabel")
keyLabel.BackgroundColor3 = Color3.fromRGB(230, 230, 220)
keyLabel.TextColor3 = Color3.fromRGB(15, 15, 15)
keyLabel.Font = Enum.Font.Code
keyLabel.TextSize = 18
keyLabel.Size = UDim2.fromOffset(30, 30)
keyLabel.Position = UDim2.fromOffset(8, 8)
keyLabel.Parent = promptBox
local kc = Instance.new("UICorner")
kc.CornerRadius = UDim.new(0, 4)
kc.Parent = keyLabel

local actionLabel = Instance.new("TextLabel")
actionLabel.BackgroundTransparency = 1
actionLabel.Font = Enum.Font.GothamMedium
actionLabel.TextColor3 = Color3.fromRGB(240, 240, 230)
actionLabel.TextSize = 16
actionLabel.TextXAlignment = Enum.TextXAlignment.Left
actionLabel.Position = UDim2.fromOffset(48, 4)
actionLabel.Size = UDim2.new(1, -56, 0, 22)
actionLabel.Parent = promptBox

local objectLabel = actionLabel:Clone()
objectLabel.Font = Enum.Font.Gotham
objectLabel.TextSize = 13
objectLabel.TextColor3 = Color3.fromRGB(170, 170, 160)
objectLabel.Position = UDim2.fromOffset(48, 24)
objectLabel.Size = UDim2.new(1, -56, 0, 18)
objectLabel.Parent = promptBox

local holdBar = Instance.new("Frame")
holdBar.BackgroundColor3 = Color3.fromRGB(230, 230, 220)
holdBar.BorderSizePixel = 0
holdBar.Position = UDim2.new(0, 0, 1, -3)
holdBar.Size = UDim2.new(0, 0, 0, 3)
holdBar.Parent = promptBox

local current: ProximityPrompt? = nil
local holdTween: Tween? = nil

local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "☝"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return "X"
	end
	return UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
end

ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
		return
	end
	current = prompt
	keyLabel.Text = keyText(prompt, inputType)
	actionLabel.Text = prompt.ActionText
	objectLabel.Text = prompt.ObjectText
	holdBar.Size = UDim2.new(0, 0, 0, 3)
	promptBox.Visible = true
	dot.BackgroundTransparency = 0
	local conn
	conn = prompt.Changed:Connect(function()
		if current == prompt then
			actionLabel.Text = prompt.ActionText
			objectLabel.Text = prompt.ObjectText
		end
	end)
	prompt.PromptHidden:Once(function()
		conn:Disconnect()
		if current == prompt then
			current = nil
			promptBox.Visible = false
			dot.BackgroundTransparency = 0.35
		end
	end)
end)

ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
	if prompt == current and prompt.HoldDuration > 0 then
		holdTween = TweenService:Create(holdBar, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.new(1, 0, 0, 3) })
		holdTween:Play()
	end
end)
ProximityPromptService.PromptButtonHoldEnded:Connect(function(prompt)
	if prompt == current then
		if holdTween then
			holdTween:Cancel()
		end
		holdBar.Size = UDim2.new(0, 0, 0, 3)
	end
end)
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt == current then
		-- small tap feedback
		promptBox.BackgroundTransparency = 0.2
		TweenService:Create(promptBox, TweenInfo.new(0.25), { BackgroundTransparency = 0.45 }):Play()
	end
end)

-- touch / mouse click on the box triggers the prompt
promptBox.InputBegan:Connect(function(input)
	if current and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
		current:InputHoldBegin()
	end
end)
promptBox.InputEnded:Connect(function(input)
	if current and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
		current:InputHoldEnd()
	end
end)

-- ---------------------------------------------------------------- dialogue
local dlg = Instance.new("Frame")
dlg.Name = "Dialogue"
dlg.AnchorPoint = Vector2.new(0.5, 1)
dlg.Position = UDim2.new(0.5, 0, 1, -40)
dlg.Size = UDim2.new(0.62, 0, 0, 170)
dlg.BackgroundColor3 = Color3.fromRGB(6, 6, 6)
dlg.BackgroundTransparency = 0.25
dlg.BorderSizePixel = 0
dlg.Visible = false
dlg.ZIndex = 70
dlg.Parent = gui
local dpad = Instance.new("UIPadding")
dpad.PaddingLeft = UDim.new(0, 18)
dpad.PaddingRight = UDim.new(0, 18)
dpad.PaddingTop = UDim.new(0, 12)
dpad.Parent = dlg

local speaker = Instance.new("TextLabel")
speaker.BackgroundTransparency = 1
speaker.Font = Enum.Font.Code
speaker.TextSize = 16
speaker.TextColor3 = Color3.fromRGB(200, 170, 120)
speaker.TextXAlignment = Enum.TextXAlignment.Left
speaker.Size = UDim2.new(1, 0, 0, 20)
speaker.ZIndex = 71
speaker.Parent = dlg

local body = Instance.new("TextLabel")
body.BackgroundTransparency = 1
body.Font = Enum.Font.GothamMedium
body.TextSize = 19
body.TextWrapped = true
body.RichText = true
body.TextColor3 = Color3.fromRGB(235, 235, 225)
body.TextXAlignment = Enum.TextXAlignment.Left
body.TextYAlignment = Enum.TextYAlignment.Top
body.Position = UDim2.fromOffset(0, 26)
body.Size = UDim2.new(1, 0, 0, 70)
body.ZIndex = 71
body.Parent = dlg

local choicesFrame = Instance.new("Frame")
choicesFrame.BackgroundTransparency = 1
choicesFrame.Position = UDim2.fromOffset(0, 104)
choicesFrame.Size = UDim2.new(1, 0, 0, 50)
choicesFrame.ZIndex = 71
choicesFrame.Parent = dlg
local cl = Instance.new("UIListLayout")
cl.FillDirection = Enum.FillDirection.Horizontal
cl.Padding = UDim.new(0, 10)
cl.Parent = choicesFrame

local function format(text: string): string
	local fil, eng = string.match(text, "^(.-)%s*%[(.-)%]%s*$")
	if fil and eng then
		return string.format('%s <font color="#9da496" size="15"><i>[%s]</i></font>', fil, eng)
	end
	return text
end

local busy = false
local function showDialogue(who: string, text: string, choices: { string }?): number
	while busy do
		task.wait(0.1)
	end
	busy = true
	for _, c in choicesFrame:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	speaker.Text = who
	body.Text = format(text)
	body.MaxVisibleGraphemes = 0
	dlg.Visible = true
	player:SetAttribute("HG_Frozen", true)
	local prevMouse = UserInputService.MouseBehavior
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true

	-- typewriter
	local total = utf8.len(body.ContentText) or 200
	for i = 1, total do
		body.MaxVisibleGraphemes = i
		task.wait(0.025)
	end
	body.MaxVisibleGraphemes = -1

	local chosen = Instance.new("BindableEvent")
	local list = choices or { "..." }
	for i, c in list do
		local b = Instance.new("TextButton")
		b.AutoButtonColor = true
		b.BackgroundColor3 = Color3.fromRGB(30, 30, 28)
		b.BorderSizePixel = 0
		b.Font = Enum.Font.GothamMedium
		b.TextSize = 15
		b.TextColor3 = Color3.fromRGB(235, 235, 220)
		b.RichText = true
		b.Text = string.format("%d. %s", i, format(c))
		b.AutomaticSize = Enum.AutomaticSize.X
		b.Size = UDim2.fromOffset(120, 40)
		b.ZIndex = 72
		local p = Instance.new("UIPadding")
		p.PaddingLeft = UDim.new(0, 12)
		p.PaddingRight = UDim.new(0, 12)
		p.Parent = b
		b.Parent = choicesFrame
		b.Activated:Connect(function()
			chosen:Fire(i)
		end)
	end
	local keyConn = UserInputService.InputBegan:Connect(function(input)
		local n = ({ [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 })[input.KeyCode]
		if n and n <= #list then
			chosen:Fire(n)
		elseif input.KeyCode == Enum.KeyCode.ButtonA then
			chosen:Fire(1)
		elseif input.KeyCode == Enum.KeyCode.ButtonB and #list >= 2 then
			chosen:Fire(2)
		end
	end)
	local result = chosen.Event:Wait()
	keyConn:Disconnect()
	chosen:Destroy()
	dlg.Visible = false
	player:SetAttribute("HG_Frozen", false)
	UserInputService.MouseBehavior = prevMouse
	busy = false
	return result
end

local fn = Instance.new("BindableFunction")
fn.Name = "ShowDialogue"
fn.OnInvoke = showDialogue
fn.Parent = gui

-- Keep the mouse cursor visible for PC/laptop players. Other scripts may
-- briefly hide it (e.g. closing a menu); this puts it straight back.
local function keepCursorVisible()
	if UserInputService.MouseEnabled and not UserInputService.MouseIconEnabled and player:GetAttribute("J_MouseLocked") ~= true then
		UserInputService.MouseIconEnabled = true
	end
end
UserInputService:GetPropertyChangedSignal("MouseIconEnabled"):Connect(keepCursorVisible)
UserInputService.LastInputTypeChanged:Connect(keepCursorVisible)
keepCursorVisible()
