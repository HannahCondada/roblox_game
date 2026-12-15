-- JATOT - pump client (StarterPlayer.StarterPlayerScripts.PumpClient)
--  * Pump / tank prompts: the server creates them disabled; here they are switched on only for the player who
--    holds the Pumper role (and, once a pump is in use, only for its operator). The server checks again.
--  * Fuel panel: Unleaded / Premium / Regular buttons when the server says "choose" (JUI terminal style,
--    ReplicatedStorage.Modules.JUI). A wrong pick flashes the header red and tears the panel once.
--  * Hoses: every hose beam sags between the pump and its nozzle, wherever the nozzle is.
--  * R3: waiting tickets (top right), the fuelling HUD (bottom centre: dial, tank sight glass, FULL lamp, patience,
--    estimated pay, the rider's lines, warnings) and the printed transaction slip (left).
--  * The squeeze: fuel flows only while the Pumper holds it (InputContext "PumpContext": left mouse, gamepad RT,
--    touch button PUMPIGA).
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
local readable = require(Modules:WaitForChild("GuardConfig")).readable -- keeps the text legible in a small window

local function heading(p: any)
	p.title.TextSize = 18
	p.serial.TextSize = 14
	p.serial.TextTransparency = 0.1
end

local gui = JUI.mount("PumpUI", 20)

local sel = JUI.panel(gui, {
	name = "FuelPanel",
	size = UDim2.fromOffset(600, 256),
	position = UDim2.new(0.5, 0, 1, -96),
	title = "BOMBA",
	serial = "JATOT · GASOLINAHAN",
	closable = true,
})
readable(sel.root, nil, 0.6)
heading(sel)
local close = JUI.headButton(sel, "X")
close.Name = "Cancel"

local waitLamp = JUI.lamp(sel.body, {
	position = UDim2.fromOffset(6, 13),
	size = 12,
	color = C.Amber,
	on = true,
})
JUI.text(sel.body, "JText", "Piliin ang gasolinang hiningi ng customer.", {
	Name = "Instruction",
	Position = UDim2.fromOffset(22, 0),
	Size = UDim2.new(1, -22, 0, 26),
	TextSize = 21,
})
JUI.text(sel.body, "JDim", "[Pick the fuel the customer asked for.]", {
	Name = "InstructionEn",
	Position = UDim2.fromOffset(22, 27),
	Size = UDim2.new(1, -22, 0, 22),
	TextSize = 17,
})

local row = JUI.new("Frame", {
	Name = "Grades",
	Position = UDim2.fromOffset(0, 60),
	Size = UDim2.new(1, 0, 0, 144),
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
	local label = b:FindFirstChild("Label") :: TextLabel
	label.TextSize = 27
	label.Position = UDim2.fromOffset(8, 26)
	label.Size = UDim2.new(1, -16, 0, 34)
	local tile = b:FindFirstChild("Tile") :: Frame
	tile.Size = UDim2.new(1, -20, 0, 36);
	(tile:FindFirstChild("Price") :: TextLabel).TextSize = 21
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

-- ---------------------------------------------------------------- R3: fuelling HUD, waiting tickets, transaction slip
-- * Waiting tickets (top right): one per pump with a customer waiting: the request, the rider's mood, the patience
--   bar (green -> yellow -> orange -> red, pulsing below 15 %) and what the rider last said.
-- * Fuelling HUD (bottom centre) while this player runs a fill: the dial (litres pumped, mustard target index,
--   oxide overfill arc), the tank sight glass (level, starting level, target line, hatched overfill zone), the
--   FULL lamp, patience, estimated pay, the rider's lines and warnings.
-- * Transaction slip (left): printed when the fill is graded ("result") or torn off when the customer gives up
--   ("left"). Stamps: SALAMAT, KULANG, SOBRA, UMAPAW, UMALIS.
-- Glitches only when something is wrong (over, spilling, patience critical), at most once every 6-10 s per panel.
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local TOL = 0.02 -- the server's PumpStation.CFG.TOLERANCE (±2 % counts as perfect)
local PAPER_MUSTARD = Color3.fromRGB(150, 104, 20) -- mustard dark enough to read on the slip paper

local MOOD = {
	calm = { "Kalmado [Calm]", C.Fluoro },
	annoyed = { "Inis [Annoyed]", C.Mustard },
	angry = { "Galit [Angry]", C.Oxide },
}

local function fuelDef(id: any): any
	return typeof(id) == "string" and FuelTypes.get(id) or nil
end

local function peso(x: number): string
	return string.format("₱%.2f", x)
end

-- the rider's last line, if it was said in the last few seconds
local function recentLine(m: Instance, within: number): string?
	local line = m:GetAttribute("CustomerLine")
	local at = m:GetAttribute("CustomerLineAt")
	if typeof(line) == "string" and typeof(at) == "number" and workspace:GetServerTimeNow() - at < within then
		return line
	end
	return nil
end

-- 0..1, one slow breath every 1.2 s (critical patience)
local function breath(): number
	return 0.5 + 0.5 * math.sin(os.clock() * 2 * math.pi / 1.2)
end

-- a glitch only while something is wrong, then a 6-10 s rest
local nextGlitch: { [Instance]: number } = {}
local function maybeGlitch(root: CanvasGroup)
	local now = os.clock()
	if now < (nextGlitch[root] or 0) then
		return
	end
	nextGlitch[root] = now + 6 + math.random() * 4
	JUI.glitch(root, true)
end

-- ---------------------------------------------------------------- fuelling HUD
local hud = JUI.panel(gui, {
	name = "FuelHUD",
	size = UDim2.fromOffset(680, 350),
	position = UDim2.new(0.5, 0, 1, -96),
	title = "NAGKAKARGA  ·  FUELING",
	serial = "BOMBA",
})
readable(hud.root, nil, 0.46)
heading(hud)

-- left: the dial and the sight glass (rebuilt for every fill, since their scales depend on the request)
local gauges = JUI.new("Frame", {
	Name = "Gauges",
	Size = UDim2.fromOffset(244, 192),
	BackgroundTransparency = 1,
	ZIndex = 2,
}, hud.body)
JUI.text(hud.body, "JDim", "NAKARGA [PUMPED]", {
	Name = "DialLabel",
	Position = UDim2.fromOffset(0, 194),
	Size = UDim2.fromOffset(180, 20),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextSize = 16,
	ZIndex = 3,
})
JUI.text(hud.body, "JDim", "TANGKE", {
	Name = "GlassLabel",
	Position = UDim2.fromOffset(182, 194),
	Size = UDim2.fromOffset(68, 20),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextSize = 16,
	ZIndex = 3,
})
local fullLamp = JUI.lamp(hud.body, {
	name = "FullLamp",
	position = UDim2.fromOffset(134, 234),
	size = 13,
	color = C.Amber,
})
JUI.text(hud.body, "JDim", "PUNO [FULL]", {
	Name = "FullLabel",
	Position = UDim2.fromOffset(148, 224),
	Size = UDim2.fromOffset(96, 20),
	TextSize = 16,
	ZIndex = 3,
})

-- right: the readouts
local info = JUI.new("Frame", {
	Name = "Info",
	Position = UDim2.fromOffset(264, 0),
	Size = UDim2.new(1, -264, 1, 0),
	BackgroundTransparency = 1,
	ZIndex = 2,
}, hud.body)
local gradeCap = JUI.new("Frame", {
	Name = "GradeCap",
	Size = UDim2.fromOffset(6, 50),
	BackgroundColor3 = C.Concrete,
	BorderSizePixel = 0,
	ZIndex = 3,
}, info)
local gradeLabel = JUI.text(info, "JTitle", "—", {
	Name = "Grade",
	Position = UDim2.fromOffset(14, -2),
	Size = UDim2.new(0.5, -14, 0, 30),
	TextSize = 25,
	ZIndex = 3,
})
local gradePrice = JUI.text(info, "JDim", "", {
	Name = "Price",
	Position = UDim2.fromOffset(14, 29),
	Size = UDim2.new(0.6, -14, 0, 20),
	TextSize = 16,
	ZIndex = 3,
})
local pesoLabel = JUI.text(info, "JNum", "₱ 0.00", {
	Name = "Pesos",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, -4),
	Size = UDim2.new(0.5, 0, 0, 34),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = 32,
	ZIndex = 3,
})
local litreLabel = JUI.text(info, "JNum", "0.000 L", {
	Name = "Litres",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 30),
	Size = UDim2.new(0.4, 0, 0, 20),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = C.Cream,
	TextSize = 17,
	ZIndex = 3,
})
local reqLabel = JUI.text(info, "JText", "", {
	Name = "Request",
	Position = UDim2.fromOffset(0, 56),
	Size = UDim2.new(0.68, 0, 0, 24),
	TextSize = 18,
	ZIndex = 3,
})
local tankLabel = JUI.text(info, "JDim", "", {
	Name = "Tank",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 58),
	Size = UDim2.new(0.32, 0, 0, 20),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = 15,
	ZIndex = 3,
})
local estLabel = JUI.text(info, "JDim", "", {
	Name = "Estimate",
	Position = UDim2.fromOffset(0, 81),
	Size = UDim2.new(1, 0, 0, 20),
	TextSize = 17,
	ZIndex = 3,
})
JUI.text(info, "JDim", "PASENSYA [PATIENCE]", {
	Name = "PatienceLabel",
	Position = UDim2.fromOffset(0, 107),
	Size = UDim2.new(0.55, 0, 0, 20),
	TextSize = 16,
	ZIndex = 3,
})
local moodLabel = JUI.text(info, "JDim", "", {
	Name = "Mood",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 107),
	Size = UDim2.new(0.45, 0, 0, 20),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = 16,
	ZIndex = 3,
})
local patienceBar = JUI.bar(info, {
	name = "Patience",
	position = UDim2.fromOffset(0, 130),
	size = UDim2.new(1, 0, 0, 14),
	color = JUI.patienceColor(1),
})
local quoteLabel = JUI.text(info, "JText", "", {
	Name = "Quote",
	Position = UDim2.fromOffset(0, 150),
	Size = UDim2.new(1, 0, 0, 46),
	TextSize = 18,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextTruncate = Enum.TextTruncate.AtEnd,
	ZIndex = 3,
})
local warnLabel = JUI.text(info, "JText", "", {
	Name = "Warning",
	Position = UDim2.fromOffset(0, 200),
	Size = UDim2.new(1, 0, 0, 46),
	TextSize = 18,
	TextTruncate = Enum.TextTruncate.AtEnd,
	TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 3,
})
local flowLamp = JUI.lamp(info, {
	name = "FlowLamp",
	position = UDim2.fromOffset(6, 263),
	size = 12,
	color = C.Fluoro,
})
local hint = JUI.text(info, "JDim", "", {
	Name = "Hint",
	Position = UDim2.fromOffset(22, 252),
	Size = UDim2.new(1, -22, 0, 46),
	TextYAlignment = Enum.TextYAlignment.Top,
	TextSize = 17,
	ZIndex = 3,
})

local dial: any = nil
local glass: any = nil
local builtFor: string? = nil

-- a round dial scale a little past the request: max litres and the number of numbered ticks
local function niceMax(v: number): (number, number)
	for _, s in { { 2, 4 }, { 3, 3 }, { 4, 4 }, { 5, 5 }, { 6, 6 }, { 8, 4 }, { 10, 5 }, { 12, 6 }, { 15, 5 }, { 20, 4 }, { 25, 5 }, { 30, 6 } } do
		if v <= s[1] then
			return s[1], s[2]
		end
	end
	return math.ceil(v / 10) * 10, 5
end

local function buildGauges(target: number, start: number, cap: number, full: boolean)
	gauges:ClearAllChildren()
	local max, majors = niceMax(math.max(target * (full and 1.1 or 1.3), 1))
	dial = JUI.dial(gauges, {
		name = "Dial",
		position = UDim2.fromOffset(0, 6),
		size = 180,
		max = max,
		majors = majors,
		caption = "LITRO",
		format = "%.3f",
	})
	if not full then
		dial:zone(target * (1 + TOL), max, C.Oxide)
	end
	dial:marker(target, C.Mustard)
	glass = JUI.sightGlass(gauges, {
		name = "Tank",
		position = UDim2.fromOffset(198, 6),
		size = UDim2.fromOffset(36, 180),
	})
	if cap > 0 then
		if not full then
			local over = (start + target * (1 + TOL)) / cap
			if over < 1 then
				glass:zone(over, 1, C.Oxide)
			end
		end
		glass:marker(start / cap, C.Concrete) -- what was already in the tank
		glass:marker(math.min(1, (start + target) / cap), C.Mustard) -- where the request ends
		glass:set(start / cap, true)
	end
end

-- ---------------------------------------------------------------- waiting tickets
local tickets: { [Instance]: any } = {}

local function ticketFor(m: Instance): any
	local t = tickets[m]
	if t then
		return t
	end
	local idx = m:GetAttribute("PumpIndex") or 1
	local p = JUI.panel(gui, {
		name = "Ticket" .. idx,
		size = UDim2.fromOffset(370, 150),
		anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -20, 0, 70),
		title = string.format("BOMBA %d", idx),
		serial = "NAGHIHINTAY · WAITING",
		seed = idx,
	})
	heading(p)
	local scale = readable(p.root, nil, 0.25)
	local function stack() -- one under the other, whatever the size
		local at = UDim2.new(1, -20, 0, 70 + (math.max(1, idx) - 1) * (150 * scale.Scale + 10))
		p.root:SetAttribute("JBase", at)
		p.root.Position = at
	end
	stack()
	scale:GetPropertyChangedSignal("Scale"):Connect(stack)
	t = {
		panel = p,
		cap = JUI.new("Frame", {
			Name = "GradeCap",
			Size = UDim2.fromOffset(6, 26),
			BackgroundColor3 = C.Concrete,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, p.body),
		req = JUI.text(p.body, "JText", "", {
			Name = "Request",
			Position = UDim2.fromOffset(14, 0),
			Size = UDim2.new(0.66, -14, 0, 26),
			TextSize = 21,
			ZIndex = 3,
		}),
		mood = JUI.text(p.body, "JDim", "", {
			Name = "Mood",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 3),
			Size = UDim2.new(0.34, 0, 0, 20),
			TextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 3,
		}),
		bar = JUI.bar(p.body, {
			name = "Patience",
			position = UDim2.fromOffset(0, 33),
			size = UDim2.new(1, 0, 0, 13),
			color = JUI.patienceColor(1),
		}),
		quote = JUI.text(p.body, "JDim", "", {
			Name = "Quote",
			Position = UDim2.fromOffset(0, 52),
			Size = UDim2.new(1, 0, 0, 46),
			TextSize = 18,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
		}),
	}
	tickets[m] = t
	return t
end

local function setPatience(bar: any, k: number)
	bar:set(k)
	bar:color(JUI.patienceColor(k))
	bar.fill.BackgroundTransparency = k < 0.15 and 0.6 * breath() or 0
end

local function moodText(m: Instance): (string, Color3)
	local md = MOOD[m:GetAttribute("CustomerMood") or "calm"] or MOOD.calm
	return md[1], md[2]
end

local function updateTicket(m: Instance, show: boolean)
	local t = tickets[m]
	if not show then
		if t then
			JUI.hide(t.panel.root)
		end
		return
	end
	t = ticketFor(m)
	local gid = m:GetAttribute("WaitFuel")
	local def = fuelDef(gid)
	local name = def and def.label or string.upper(tostring(gid or "?"))
	t.req.Text = m:GetAttribute("WaitFull") == true and string.format("%s · FULL TANK", name)
		or string.format("%s · ₱%d", name, m:GetAttribute("WaitPesos") or 0)
	t.cap.BackgroundColor3 = (gid and JUI.Grade[gid]) or C.Concrete
	local mt, mc = moodText(m)
	t.mood.Text = mt
	t.mood.TextColor3 = mc
	local k = m:GetAttribute("CustomerPatience") or 1
	setPatience(t.bar, k)
	local line = recentLine(m, 8)
	local op = m:GetAttribute("OperatorId") or 0
	if line then
		t.quote.Text = "<i>“" .. line .. "”</i>"
		t.quote.TextColor3 = C.Cream
	elseif op ~= 0 then
		t.quote.Text = "Sinisilbihan na. [Being served.]"
		t.quote.TextColor3 = C.Concrete
	else
		t.quote.Text = string.format("%s · naghihintay [waiting]", tostring(m:GetAttribute("WaitBike") or "Motor"))
		t.quote.TextColor3 = C.Concrete
	end
	JUI.show(t.panel.root)
	if k < 0.15 and op == 0 then
		maybeGlitch(t.panel.root)
	end
end

-- ---------------------------------------------------------------- transaction slip
local slip = JUI.slip(gui, {
	name = "Slip",
	width = 320,
	height = 430,
	anchor = Vector2.new(0, 0.5), -- on the left: the waiting tickets fill the right side
	position = UDim2.new(0, 20, 0.5, 14),
})
readable(slip.root, 1, 0.26)
local slipToken = 0

local function showSlip(lines: { any }, stamp: { [string]: any }, torn: boolean, glitch: boolean)
	slipToken += 1
	local my = slipToken
	local root = slip.root
	local base = root:GetAttribute("JBase") or root.Position
	root.Rotation = 0
	JUI.show(root)
	slip:print(lines, stamp)
	local printed = #lines * 0.09 + 0.45 -- the printer feed plus the stamp
	if glitch then
		task.delay(printed + 0.15, function()
			if slipToken == my then
				JUI.glitch(root, true)
			end
		end)
	end
	if torn then
		-- the slip is ripped off the printer and dropped
		task.delay(printed + 1.6, function()
			if slipToken ~= my then
				return
			end
			root:SetAttribute("JShown", false)
			local tw = TweenService:Create(root, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Rotation = 9,
				Position = base + UDim2.fromOffset(18, 90),
				GroupTransparency = 1,
			})
			tw.Completed:Connect(function()
				if slipToken == my then
					root.Visible = false
					root.Rotation = 0
					root.Position = base
				end
			end)
			tw:Play()
		end)
	else
		task.delay(printed + 6, function()
			if slipToken == my then
				JUI.hide(root)
			end
		end)
	end
end

local STAMP = {
	perfect = { text = "SALAMAT", color = JUI.Grade.Unleaded },
	under = { text = "KULANG", color = PAPER_MUSTARD },
	over = { text = "SOBRA", color = C.Oxide },
	overflow = { text = "UMAPAW", color = C.Oxide },
}

local function satisfaction(r: any): string
	local mood = r.mood or "calm"
	if r.grade == "overflow" then
		mood = "angry"
	elseif (r.grade == "under" or r.grade == "over") and mood == "calm" then
		mood = "annoyed"
	end
	if mood == "angry" then
		return "Galit [Angry]"
	elseif mood == "annoyed" then
		return "Inis [Annoyed]"
	elseif (r.patience or 1) > 0.5 then
		return "Masaya [Happy]"
	end
	return "Ayos [Fine]"
end

local function slipHeader(pumpIdx: number, fuel: any, price: number, bike: any): { any }
	local def = fuelDef(fuel)
	return {
		{ "JATOT GASOLINAHAN", string.format("BOMBA %d", pumpIdx), bold = true },
		{ "URI [GRADE]", def and def.label or string.upper(tostring(fuel or "?")) },
		{ "PRESYO/L", peso(price or 0) },
		{ "MOTOR", tostring(bike or "Motor") },
		{ "-" },
	}
end

local function resultSlip(r: any)
	local lines = slipHeader(r.pump, r.fuel, r.price, r.bike)
	table.insert(lines, { "HININGI [ASKED]", r.full and "FULL TANK" or peso(r.requestedPesos) })
	table.insert(lines, { "  litro [litres]", string.format("%.3f L", r.requestedLitres) })
	table.insert(lines, { "NAKARGA [PUMPED]", string.format("%.3f L", r.dispensedLitres) })
	if r.overLitres > 0.0005 then
		table.insert(lines, { "SOBRA [OVER]", string.format("+%.3f L", r.overLitres), color = C.Oxide })
	elseif r.underLitres > 0.0005 then
		table.insert(lines, { "KULANG [SHORT]", string.format("-%.3f L", r.underLitres), color = PAPER_MUSTARD })
	end
	if r.spilledLitres > 0 then
		table.insert(lines, { "NATAPON [SPILT]", string.format("%.2f L", r.spilledLitres), color = C.Oxide })
	end
	table.insert(lines, { "-" })
	table.insert(lines, { "BAYAD [PAID]", peso(r.paid) })
	local free = (r.dispensedPesos or 0) - (r.paid or 0)
	if r.grade ~= "perfect" and not r.full and free > 0.005 then
		table.insert(lines, { "LIBRE [FREE]", "-" .. peso(free), color = C.Oxide }) -- the fuel given away
	end
	if (r.tip or 0) > 0 then
		table.insert(lines, { "TIP", "+" .. peso(r.tip), color = JUI.Grade.Unleaded })
	end
	table.insert(lines, { "BAWAS [DEDUCT]", peso(r.deduction or 0) })
	table.insert(lines, { "-" })
	table.insert(lines, { "KABUUAN [TOTAL]", peso(r.earned), bold = true })
	table.insert(lines, { "CUSTOMER", satisfaction(r) })
	table.insert(lines, { "SHIFT", peso(player:GetAttribute("J_ShiftPesos") or 0) })
	local stamp = STAMP[r.grade] or STAMP.perfect
	showSlip(lines, stamp, false, r.grade == "over" or r.grade == "overflow")
end

local function leftSlip(d: any)
	local lines = slipHeader(d.pump, d.fuel, d.price, d.bike)
	table.insert(lines, { "HININGI [ASKED]", d.full and "FULL TANK" or peso(d.requestedPesos) })
	table.insert(lines, { "NAKARGA [PUMPED]", "0.000 L" })
	table.insert(lines, { "-" })
	table.insert(lines, { "KABUUAN [TOTAL]", peso(0), bold = true })
	table.insert(lines, { "CUSTOMER", "Umalis [Left]", color = C.Oxide })
	table.insert(lines, { "- - - PUNIT [TORN] - - -", "" })
	showSlip(lines, { text = "UMALIS", color = C.Oxide }, true, true)
end

Fuel.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "result" and typeof(data) == "table" then
		resultSlip(data)
	elseif kind == "left" and typeof(data) == "table" then
		leftSlip(data)
	end
end)

-- ---------------------------------------------------------------- the squeeze
-- touch: a big push button beside the HUD (shown only on touch screens while pumping)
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
readable(pumpButton, 1)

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

-- ---------------------------------------------------------------- HUD update
local shownPump: Instance? = nil
local warnedSpill, warnedOver = false, false
local lastPatience = 1
local nextFlicker = 0

local function updateHud(m: Instance, idx: number, pumping: boolean)
	if shownPump ~= m then
		shownPump = m
		builtFor = nil
		dial, glass = nil, nil
		gauges:ClearAllChildren()
		warnedSpill, warnedOver = false, false
		lastPatience = m:GetAttribute("CustomerPatience") or 1
		hud.serial.Text = string.format("BOMBA %d", idx)
		patienceBar:set(lastPatience, true)
		JUI.show(hud.root)
	end
	local gid = m:GetAttribute("ReqFuel") or m:GetAttribute("WaitFuel") or pickedGrade[idx]
	local def = fuelDef(gid)
	local price = def and def.price or 0
	gradeLabel.Text = def and def.label or "GASOLINA"
	gradePrice.Text = def and string.format("₱%.2f bawat litro [per litre]", def.price) or ""
	gradeCap.BackgroundColor3 = (gid and JUI.Grade[gid]) or C.Concrete

	local full = m:GetAttribute("ReqFull") == true
	local reqL = m:GetAttribute("ReqLitres") or 0
	local reqP = m:GetAttribute("ReqPesos") or 0
	local cap = m:GetAttribute("TankCap") or 0
	local start = m:GetAttribute("TankStart") or 0
	local level = m:GetAttribute("TankLevel") or start
	local litres = m:GetAttribute("FuelLitres") or 0
	local pesos = m:GetAttribute("FuelPesos") or 0
	local spilled = m:GetAttribute("Spilled") or 0
	local flow = m:GetAttribute("Flow") or 0
	local k = m:GetAttribute("FuelProgress") or 0
	local patience = m:GetAttribute("CustomerPatience")
	if typeof(patience) == "number" then
		lastPatience = patience
	end

	-- gauges
	local key = string.format("%.3f|%.2f|%.3f|%s", reqL, cap, start, tostring(full))
	if reqL > 0 and builtFor ~= key then
		builtFor = key
		buildGauges(reqL, start, cap, full)
	end
	if dial then
		dial:set(litres)
	end
	if glass and cap > 0 then
		glass:set(level / cap)
		glass:color(spilled > 0 and C.Oxide or C.Amber)
	end
	local brim = cap > 0 and level >= cap - 0.005
	fullLamp:set(brim, spilled > 0 and C.Oxide or C.Amber)
	flowLamp:set(flow > 0)

	-- numbers
	pesoLabel.Text = string.format("₱ %.2f", pesos)
	litreLabel.Text = string.format("%.3f L", litres)
	if reqL > 0 then
		reqLabel.Text = full and string.format("HININGI: FULL TANK  (%.2f L)", reqL)
			or string.format("HININGI: ₱%d  (%.2f L)", reqP, reqL)
	else
		reqLabel.Text = "HININGI: —"
	end
	tankLabel.Text = cap > 0 and string.format("%s · %.1f L", tostring(m:GetAttribute("BikeKind") or "Motor"), cap) or ""
	local est
	if full then
		est = math.max(0, math.min(level, cap) - start) * price
	else
		est = math.min(math.min(litres, reqL) * price, reqP)
		if k >= 1 - TOL and k <= 1 + TOL and spilled <= 0 then
			est = reqP -- within tolerance they pay the round amount
		end
	end
	estLabel.Text = string.format("TANTYA [EST.] %s  ·  SHIFT %s", peso(est), peso(player:GetAttribute("J_ShiftPesos") or 0))

	-- patience and mood
	setPatience(patienceBar, lastPatience)
	local mt, mc = moodText(m)
	moodLabel.Text = mt
	moodLabel.TextColor3 = mc
	local line = recentLine(m, 6)
	quoteLabel.Text = line and ("<i>“" .. line .. "”</i>") or ""

	-- warnings, most urgent first
	local text, color, wrong = "", C.Concrete, false
	if spilled > 0 then
		text = string.format("UMAAPAW! %.2f L natapon. Bitawan! [OVERFLOWING! %.2f L spilled. Let go!]", spilled, spilled)
		color, wrong = C.Oxide, true
		if not warnedSpill then
			warnedSpill = true
			JUI.alarm(hud)
			nextGlitch[hud.root] = os.clock() + 6 + math.random() * 4
		end
	elseif not full and k > 1 + TOL then
		text, color, wrong = "SOBRA NA! Bitawan! [OVER! Let go!]", C.Oxide, true
		if not warnedOver then
			warnedOver = true
			JUI.alarm(hud)
			nextGlitch[hud.root] = os.clock() + 6 + math.random() * 4
		end
	elseif full and reqL > 0 and level - start >= reqL * (1 - TOL) then
		text, color = "Puno na. Tapos na? [Full. Done?]", C.Fluoro
	elseif cap > 0 and level >= cap * 0.96 then
		text, color = "Malapit nang umapaw! [About to overflow!]", C.Mustard
	elseif not full and k >= 1 - TOL then
		text, color = "Sakto na. Tapos na? [Spot on. Done?]", C.Fluoro
	elseif not full and k > 0.9 then
		text, color = "Malapit na. Dahan-dahan. [Nearly there. Easy.]", C.Mustard
	elseif lastPatience < 0.35 then
		text, color = "Naiinip na ang customer. [The customer is getting impatient.]", JUI.patienceColor(lastPatience)
	end
	warnLabel.Text = text
	warnLabel.TextColor3 = color

	-- critical patience: the dial glass stutters now and then
	if lastPatience < 0.15 then
		wrong = true
		if dial and os.clock() >= nextFlicker then
			nextFlicker = os.clock() + 1.5 + math.random() * 2
			JUI.flicker(dial.face, "BackgroundTransparency", 0, 0.6)
		end
	end
	if wrong then
		maybeGlitch(hud.root)
	end

	if pumping then
		hint.Text = controlsHint()
	else
		hint.Text = "Lumapit sa tangke. [Move to the tank.]"
	end
end

task.spawn(function()
	while true do
		task.wait(0.05)
		local pumper = isPumper()
		local mine: Instance? = nil
		if pumper then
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
			updateHud(mine, idx :: number, pumping)
		elseif shownPump then
			shownPump = nil
			flowLamp:set(false)
			fullLamp:set(false)
			JUI.hide(hud.root)
		end

		-- a ticket for every other pump with a customer waiting at it
		for _, m in CollectionService:GetTagged("J_FuelPump") do
			updateTicket(m, pumper and m ~= mine and m:GetAttribute("CustomerPatience") ~= nil)
		end
	end
end)
