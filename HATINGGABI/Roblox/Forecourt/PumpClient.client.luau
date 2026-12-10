-- JATOT - pump client (StarterPlayer.StarterPlayerScripts.PumpClient)
--  * Pump / tank prompts: the server creates them disabled; here they are switched on only for the player who
--    holds the Pumper role (and, once a pump is in use, only for its operator). The server checks again.
--  * Fuel panel: Unleaded / Premium / Regular buttons when the server says "choose" (JUI terminal style,
--    ReplicatedStorage.Modules.JUI). A wrong pick flashes the header red and tears the panel once.
--  * Hoses: every hose beam sags between the pump and its nozzle, wherever the nozzle is.
--  * Fuelling readout at the bottom of the screen while your pump is running, and the squeeze: fuel flows only
--    while the Pumper holds it (InputContext "PumpContext": left mouse, gamepad RT, touch button PUMPIGA).
-- Works with StreamingEnabled: pumps and bikes are picked up through CollectionService as they stream in.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules")
local FuelTypes = require(Modules:WaitForChild("FuelTypes"))
local Fuel = ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild(FuelTypes.REMOTE) :: RemoteEvent

local function isPumper(): boolean
	return player:GetAttribute("J_Role") == FuelTypes.PUMPER_ROLE and player:GetAttribute("J_InRun") == true
end

-- ---------------------------------------------------------------- prompts
local function applyPrompt(pp: Instance)
	if not pp:IsA("ProximityPrompt") then
		return
	end
	local op = pp:GetAttribute("OperatorId") or 0
	pp.Enabled = pp:GetAttribute("J_Show") == true and isPumper() and (op == 0 or op == player.UserId)
end

local function watchPrompt(pp: Instance)
	applyPrompt(pp)
	pp:GetAttributeChangedSignal("J_Show"):Connect(function()
		applyPrompt(pp)
	end)
	pp:GetAttributeChangedSignal("OperatorId"):Connect(function()
		applyPrompt(pp)
	end)
end
for _, pp in CollectionService:GetTagged("J_PumpPrompt") do
	watchPrompt(pp)
end
CollectionService:GetInstanceAddedSignal("J_PumpPrompt"):Connect(watchPrompt)
local function applyAll()
	for _, pp in CollectionService:GetTagged("J_PumpPrompt") do
		applyPrompt(pp)
	end
end
player:GetAttributeChangedSignal("J_Role"):Connect(applyAll)
player:GetAttributeChangedSignal("J_InRun"):Connect(applyAll)

-- ---------------------------------------------------------------- hoses
local DOWN = Vector3.new(0, -1, 0)
RunService.RenderStepped:Connect(function()
	for _, beam in CollectionService:GetTagged("J_Hose") do
		local b = beam :: Beam
		local a0, a1 = b.Attachment0, b.Attachment1
		if a0 and a1 and a0.Parent and a1.Parent then
			local p0, p1 = a0.WorldPosition, a1.WorldPosition
			local d = (p1 - p0).Magnitude
			-- both control points hang below their ends (P1 = A0 + A0.X*c0, P2 = A1 - A1.X*c1)
			local floorRoom = (math.min(p0.Y, p1.Y) - 0.35) / 0.75
			local sag = math.clamp(0.35 + d * 0.32, 0.35, math.max(0.35, floorRoom))
			if a0.WorldAxis ~= DOWN then
				a0.WorldAxis = DOWN
			end
			a1.WorldAxis = DOWN
			b.CurveSize0 = sag
			b.CurveSize1 = -sag
		end
	end
end)

-- ---------------------------------------------------------------- fuel panel (JUI terminal style)
local JUI = require(Modules:WaitForChild("JUI"))
local C = JUI.C

local gui = JUI.mount("PumpUI", 20)

local sel = JUI.panel(gui, {
	name = "FuelPanel",
	size = UDim2.fromOffset(470, 210),
	position = UDim2.new(0.5, 0, 1, -96),
	title = "BOMBA",
	serial = "JATOT · GASOLINAHAN",
	closable = true,
})
local close = JUI.headButton(sel, "X")
close.Name = "Cancel"

local waitLamp = JUI.lamp(sel.body, {
	position = UDim2.fromOffset(5, 11),
	size = 10,
	color = C.Amber,
	on = true,
})
JUI.text(sel.body, "JText", "Piliin ang gasolinang hiningi ng customer.", {
	Name = "Instruction",
	Position = UDim2.fromOffset(18, 0),
	Size = UDim2.new(1, -18, 0, 22),
})
JUI.text(sel.body, "JDim", "[Pick the fuel the customer asked for.]", {
	Name = "InstructionEn",
	Position = UDim2.fromOffset(18, 21),
	Size = UDim2.new(1, -18, 0, 16),
})

local row = JUI.new("Frame", {
	Name = "Grades",
	Position = UDim2.fromOffset(0, 46),
	Size = UDim2.new(1, 0, 0, 104),
	BackgroundTransparency = 1,
	ZIndex = 2,
}, sel.body)
JUI.new("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 10),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, row)

local currentPump: number? = nil
local pickedGrade: { [number]: string } = {} -- the last grade this player chose per pump (for the readout)
for i, id in FuelTypes.list do
	local def = FuelTypes.def[id]
	local b = JUI.button(row, {
		name = id,
		label = def.label,
		sub = string.format("₱%.2f / L", def.price),
		cap = JUI.Grade[id] or def.color,
		size = UDim2.new(1 / 3, -7, 1, 0),
		order = i,
	})
	b.Activated:Connect(function()
		if currentPump then
			pickedGrade[currentPump] = id
			Fuel:FireServer("select", currentPump, id)
		end
	end)
end

local function hidePanel()
	JUI.hide(sel.root)
	currentPump = nil
end

close.Activated:Connect(function()
	if currentPump then
		Fuel:FireServer("cancel", currentPump)
	end
	hidePanel()
end)

-- a wrong pick: the header flashes oxide red, the panel tears once, the lamp stutters red
local function wrongPick()
	JUI.alarm(sel)
	waitLamp:set(true, C.Oxide)
	waitLamp:blink(3)
	task.delay(1.2, function()
		waitLamp:set(true, C.Amber)
	end)
end

Fuel.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "choose" then
		currentPump = data.pump
		sel.title.Text = string.format("BOMBA %d  ·  PUMP %d", data.pump, data.pump)
		waitLamp:set(true, C.Amber)
		JUI.show(sel.root)
	elseif kind == "wrong" then
		if data and pickedGrade[data.pump] then
			pickedGrade[data.pump] = nil
		end
		if currentPump == data.pump then
			wrongPick()
		end
	elseif kind == "close" then
		if currentPump == data.pump then
			hidePanel()
		end
	end
end)

-- the panel never outlives the shift or the role
local function checkPanel()
	if not isPumper() then
		hidePanel()
	end
end
player:GetAttributeChangedSignal("J_Role"):Connect(checkPanel)
player:GetAttributeChangedSignal("J_InRun"):Connect(checkPanel)

-- ---------------------------------------------------------------- fuelling readout + manual squeeze
-- R2: fuel flows only while the squeeze is held (mouse button, gamepad RT, or the touch button).
-- The readout shows the request, the tank and the live meter from the pump's attributes.
-- R3 replaces this panel with the full fuelling HUD (dial, tank sight glass, patience, slip).
local UserInputService = game:GetService("UserInputService")

local rd = JUI.panel(gui, {
	name = "FuelReadout",
	size = UDim2.fromOffset(430, 176),
	position = UDim2.new(0.5, 0, 1, -96),
	title = "NAGKAKARGA  ·  FUELING",
	serial = "BOMBA",
})
local gradeCap = JUI.new("Frame", {
	Name = "GradeCap",
	Size = UDim2.fromOffset(6, 44),
	BackgroundColor3 = C.Concrete,
	BorderSizePixel = 0,
	ZIndex = 3,
}, rd.body)
local gradeLabel = JUI.text(rd.body, "JTitle", "—", {
	Name = "Grade",
	Position = UDim2.fromOffset(14, -2),
	Size = UDim2.new(0.5, -14, 0, 26),
	ZIndex = 3,
})
local gradePrice = JUI.text(rd.body, "JDim", "", {
	Name = "Price",
	Position = UDim2.fromOffset(14, 24),
	Size = UDim2.new(0.5, -14, 0, 16),
	ZIndex = 3,
})
local pesoLabel = JUI.text(rd.body, "JNum", "₱ 0.00", {
	Name = "Pesos",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, -4),
	Size = UDim2.new(0.55, 0, 0, 30),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = 28,
	ZIndex = 3,
})
local litreLabel = JUI.text(rd.body, "JNum", "0.000 L", {
	Name = "Litres",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 26),
	Size = UDim2.new(0.55, 0, 0, 16),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = C.Cream,
	TextSize = 14,
	ZIndex = 3,
})
local reqLabel = JUI.text(rd.body, "JText", "", {
	Name = "Request",
	Position = UDim2.fromOffset(0, 50),
	Size = UDim2.new(0.55, 0, 0, 18),
	TextSize = 15,
	ZIndex = 3,
})
local tankLabel = JUI.text(rd.body, "JDim", "", {
	Name = "Tank",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 51),
	Size = UDim2.new(0.45, 0, 0, 16),
	TextXAlignment = Enum.TextXAlignment.Right,
	ZIndex = 3,
})
-- the bar runs to 125 % of the request: the mustard line is the target, the hatched end is too much
local SCALE = 1.25
local bar = JUI.bar(rd.body, {
	name = "Progress",
	position = UDim2.fromOffset(0, 76),
	size = UDim2.new(1, 0, 0, 14),
	color = C.Amber,
})
bar:zone((1 + 0.02) / SCALE, 1, C.Oxide)
bar:marker(1 / SCALE, C.Mustard)
local flowLamp = JUI.lamp(rd.body, {
	name = "FlowLamp",
	position = UDim2.fromOffset(5, 111),
	size = 10,
	color = C.Fluoro,
})
local hint = JUI.text(rd.body, "JDim", "", {
	Name = "Hint",
	Position = UDim2.fromOffset(18, 103),
	Size = UDim2.new(1, -18, 0, 16),
	ZIndex = 3,
})

-- touch: a big push button beside the readout (shown only on touch screens while pumping)
local pumpButton = JUI.button(gui, {
	name = "PumpButton",
	label = "PUMPIGA",
	sub = "HOLD",
	cap = C.Mustard,
	size = UDim2.fromOffset(132, 92),
	modal = false,
})
pumpButton.AnchorPoint = Vector2.new(1, 1)
pumpButton.Position = UDim2.new(1, -24, 1, -110)
pumpButton.Visible = false
JUI.scaled(pumpButton)

-- the squeeze action (Input Action System). The context is enabled only while this player's pump is pumping;
-- it sinks the left mouse button so nothing else fires while the nozzle is held.
local inputs = ReplicatedStorage:FindFirstChild("Inputs")
if not inputs then
	inputs = Instance.new("Folder")
	inputs.Name = "Inputs"
	inputs.Parent = ReplicatedStorage -- a local copy on this client
end
local ctx = Instance.new("InputContext")
ctx.Name = "PumpContext"
ctx.Priority = 2000
ctx.Sink = true
ctx.Enabled = false
local squeeze = Instance.new("InputAction")
squeeze.Name = "Squeeze"
squeeze.Type = Enum.InputActionType.Bool
squeeze.Parent = ctx
local function binding(name: string, props: { [string]: any })
	local b = Instance.new("InputBinding")
	b.Name = name
	for k, v in props do
		(b :: any)[k] = v
	end
	b.Parent = squeeze
end
binding("Mouse", { KeyCode = Enum.KeyCode.MouseLeftButton })
binding("Gamepad", { KeyCode = Enum.KeyCode.ButtonR2 })
binding("Touch", { UIButton = pumpButton })
ctx.Parent = inputs

local holdingPump: number? = nil -- the pump index the server currently thinks we squeeze
local function sendHold(idx: number?, on: boolean)
	if on and idx then
		if holdingPump ~= idx then
			holdingPump = idx
			Fuel:FireServer("hold", idx, true)
		end
	elseif holdingPump then
		Fuel:FireServer("hold", holdingPump, false)
		holdingPump = nil
	end
end

local pumpingIdx: number? = nil
squeeze.StateChanged:Connect(function(v)
	sendHold(pumpingIdx, v == true)
end)

local function controlsHint(): string
	local pref = UserInputService.PreferredInput
	if pref == Enum.PreferredInput.Gamepad then
		return "Pindutin nang matagal: RT  ·  Tapos: X   [Hold RT to pump · X when done]"
	elseif pref == Enum.PreferredInput.Touch then
		return "Pindutin nang matagal ang PUMPIGA  ·  Tapos: tangke   [Hold PUMPIGA · tap the tank when done]"
	end
	return "Pindutin nang matagal: Left Click  ·  Tapos: E   [Hold to pump · E when done]"
end

local shownPump: Instance? = nil
local warned = false
task.spawn(function()
	while true do
		task.wait(0.05)
		local mine: Instance? = nil
		if isPumper() then
			for _, m in CollectionService:GetTagged("J_FuelPump") do
				if m:GetAttribute("OperatorId") == player.UserId and m:GetAttribute("PumpState") == FuelTypes.State.Fueling then
					mine = m
					break
				end
			end
		end
		local pumping = mine ~= nil and mine:GetAttribute("PumpStage") == "pumping"
		local idx = mine and (mine:GetAttribute("PumpIndex") or 0) or nil
		pumpingIdx = pumping and idx or nil
		if ctx.Enabled ~= pumping then
			ctx.Enabled = pumping
			if pumping then
				sendHold(idx, squeeze:GetState() == true)
			else
				sendHold(nil, false)
			end
		end
		pumpButton.Visible = pumping and UserInputService.PreferredInput == Enum.PreferredInput.Touch
		if mine then
			local m = mine :: Instance
			if shownPump ~= m then
				shownPump = m
				warned = false
				local gid = m:GetAttribute("ReqFuel") or pickedGrade[idx :: number]
				local def = gid and FuelTypes.get(gid)
				rd.serial.Text = string.format("BOMBA %d", idx :: number)
				gradeLabel.Text = def and def.label or "GASOLINA"
				gradePrice.Text = def and string.format("₱%.2f bawat litro [per litre]", def.price) or ""
				gradeCap.BackgroundColor3 = (gid and JUI.Grade[gid]) or C.Concrete
				bar:set(0, true)
				JUI.show(rd.root)
			end
			local full = m:GetAttribute("ReqFull") == true
			local reqL = m:GetAttribute("ReqLitres") or 0
			local reqP = m:GetAttribute("ReqPesos") or 0
			local cap = m:GetAttribute("TankCap") or 0
			local level = m:GetAttribute("TankLevel") or 0
			local litres = m:GetAttribute("FuelLitres") or 0
			local pesos = m:GetAttribute("FuelPesos") or 0
			local spilled = m:GetAttribute("Spilled") or 0
			local flow = m:GetAttribute("Flow") or 0
			local k = m:GetAttribute("FuelProgress") or 0
			reqLabel.Text = full and string.format("HININGI: FULL TANK  (%.2f L)", reqL)
				or string.format("HININGI: ₱%d  (%.2f L)", reqP, reqL)
			tankLabel.Text = string.format("TANGKE %.1f L · %s · laman %.2f L", cap, tostring(m:GetAttribute("BikeKind") or ""), level)
			pesoLabel.Text = string.format("₱ %.2f", pesos)
			litreLabel.Text = string.format("%.3f L", litres)
			bar:set(k / SCALE)
			-- the bar warms toward the target, turns oxide past it
			if spilled > 0 or k > 1.02 then
				bar:color(C.Oxide)
			elseif k > 0.92 then
				bar:color(C.Mustard)
			else
				bar:color(C.Amber)
			end
			flowLamp:set(flow > 0)
			if spilled > 0 then
				hint.Text = string.format("UMAAPAW! %.2f L natapon. [OVERFLOWING! %.2f L spilled.]", spilled, spilled)
				hint.TextColor3 = C.Oxide
				if not warned then
					warned = true
					JUI.alarm(rd)
				end
			elseif pumping then
				hint.Text = controlsHint()
				hint.TextColor3 = C.Concrete
			else
				hint.Text = "Lumapit sa tangke. [Move to the tank.]"
				hint.TextColor3 = C.Concrete
			end
		elseif shownPump then
			shownPump = nil
			flowLamp:set(false)
			JUI.hide(rd.root)
		end
	end
end)
