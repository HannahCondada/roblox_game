-- JATOT - the Guard's screen (StarterPlayerScripts.GuardClient)
--   * switches the Guard prompts on for the players they are meant for
--   * Guard only: the task list (top right), the security tablet (B), the marker on the tracked task, security alerts
--   * everybody: walkie-talkie lines, the power failure banner and the shared POWER RESTORATION STATUS
-- Nothing here decides anything: the server owns every task, repair and reward.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules")
local JUI = require(Modules:WaitForChild("JUI"))
local G = require(Modules:WaitForChild("GuardConfig"))
local Util = require(Modules:WaitForChild("Util"))
local remote = ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild(G.REMOTE) :: RemoteEvent

local C = JUI.C
local rgb = Color3.fromRGB
local GREEN, RED = rgb(104, 170, 100), rgb(206, 74, 54)

local function inRun(): boolean
	return player:GetAttribute("J_InRun") == true
end
local function isGuard(): boolean
	return inRun() and player:GetAttribute("J_Role") == G.ROLE
end

local function play(name: string, volume: number, speed: number?)
	local s = Util.makeSound(name, SoundService, { Volume = volume, PlaybackSpeed = speed or 1 })
	if s then
		s.Looped = false
		s:Play()
		Debris:AddItem(s, 3)
	end
	return s
end
local function radioClick()
	local s = play("radio_static_loop", 0.22, 1.1)
	if s then
		task.delay(0.35, function()
			s:Stop()
		end)
	end
end

-- ---------------------------------------------------------------- prompts
local function applyPrompt(pp: Instance)
	if pp:IsA("ProximityPrompt") then
		pp.Enabled = pp:GetAttribute("J_Show") == true
			and inRun()
			and player:GetAttribute("J_Repairing") ~= true
			and (pp:GetAttribute("Who") == "Any" or isGuard())
	end
end
local function applyAll()
	for _, pp in CollectionService:GetTagged(G.PROMPT_TAG) do
		applyPrompt(pp)
	end
end
local function watchPrompt(pp: Instance)
	applyPrompt(pp)
	pp:GetAttributeChangedSignal("J_Show"):Connect(function()
		applyPrompt(pp)
	end)
end
CollectionService:GetInstanceAddedSignal(G.PROMPT_TAG):Connect(watchPrompt)
for _, pp in CollectionService:GetTagged(G.PROMPT_TAG) do
	watchPrompt(pp)
end

-- ---------------------------------------------------------------- left column: power status, alerts, radio
local gui = JUI.mount("GuardUI", 14)
local column = JUI.new("Frame", {
	Name = "Column", Position = UDim2.fromOffset(20, 74), Size = UDim2.fromOffset(440, 600), BackgroundTransparency = 1,
}, gui)
JUI.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, column)

local LEVEL = {
	info = { color = C.Fluoro, tag = "SECURITY" },
	good = { color = GREEN, tag = "SECURITY" },
	warn = { color = C.Amber, tag = "ALERT" },
	danger = { color = RED, tag = "EMERGENCY" },
	cctv = { color = C.Amber, tag = "CCTV" },
	radio = { color = C.Fluoro, tag = "RADIO · CH 4" },
	strange = { color = RED, tag = "RADIO · CH ?" },
}
local cards: { any } = {}
local order = 0

local function card(level: string, title: string, body: string, dur: number): any
	local l = LEVEL[level] or LEVEL.info
	order += 1
	if #title > 34 then -- a long bilingual title would run under the tag; the body has the English
		title = string.match(title, "^(.-)%s*%[") or title
	end
	local lines = 0 -- the card grows with its text
	for _, part in string.split(body, "\n") do
		lines += math.max(1, math.ceil((utf8.len(part) or #part) / 54))
	end
	local p = JUI.panel(column, {
		name = "Card" .. order, title = title, serial = l.tag, size = UDim2.fromOffset(470, 62 + lines * 22), anchor = Vector2.zero, position = UDim2.new(),
	})
	G.readable(p.root)
	p.title.TextSize = 19
	p.serial.TextSize = 13
	p.root.LayoutOrder = 10 + order
	local lamp = JUI.lamp(p.body, { size = 12, color = l.color, on = true, position = UDim2.fromOffset(6, 12) })
	local text = JUI.text(p.body, "JText", body, {
		Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -22, 1, 0), TextYAlignment = Enum.TextYAlignment.Top, TextSize = 20,
	})
	JUI.show(p.root)
	lamp:blink(2)
	table.insert(cards, p)
	local most = workspace.CurrentCamera.ViewportSize.Y < 760 and 2 or 3 -- don't cover a small screen
	while #cards > most do
		(table.remove(cards, 1) :: any).root:Destroy()
	end
	task.delay(dur, function()
		local at = table.find(cards, p)
		if at then
			table.remove(cards, at)
			JUI.hide(p.root)
			task.wait(0.3)
			p.root:Destroy()
		end
	end)
	return { panel = p, text = text }
end

-- ---------------------------------------------------------------- markers in the world
type Marker = { pos: Vector3, part: BasePart, gui: BillboardGui, name: TextLabel, dist: TextLabel, stroke: Frame }
local markers: { [string]: Marker } = {}
local function marker(id: string, pos: Vector3?, text: string?, color: Color3?)
	local m = markers[id]
	if not pos then
		if m then
			m.gui:Destroy()
			m.part:Destroy()
			markers[id] = nil
		end
		return
	end
	if not m then
		local part = Instance.new("Part")
		part.Name = "GuardMarker"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.one * 0.2
		part.Parent = workspace
		local b = JUI.new("BillboardGui", {
			Name = "GuardMarker", Adornee = part, AlwaysOnTop = true, Size = UDim2.fromOffset(170, 46), StudsOffsetWorldSpace = Vector3.new(0, 2, 0), LightInfluence = 0, ResetOnSpawn = false,
		}, player:WaitForChild("PlayerGui"))
		local dot = JUI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(9, 9), Rotation = 45, BorderSizePixel = 0,
		}, b)
		local function text(y: number, size: number, font: Font): TextLabel
			return JUI.new("TextLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 16), FontFace = font, TextSize = size,
				TextColor3 = C.Cream, TextStrokeTransparency = 0.4, Text = "",
			}, b)
		end
		m = { pos = pos, part = part, gui = b, name = text(0, 14, JUI.Font.Head), dist = text(16, 12, JUI.Font.Num), stroke = dot }
		markers[id] = m
	end
	m.pos = pos
	m.part.Position = pos
	m.name.Text = text or ""
	m.stroke.BackgroundColor3 = color or C.Amber
end

-- ---------------------------------------------------------------- task list (Guard)
local state = { list = {}, done = 0, earned = 0, paused = false } :: any
local tracked: number? = nil

local hud = JUI.panel(gui, {
	name = "Tasks", title = "TUNGKULIN [TASKS]", serial = "[B] TABLET", size = UDim2.fromOffset(400, 110),
	anchor = Vector2.new(1, 0), position = UDim2.new(1, -20, 0, 74),
})
G.readable(hud.root)
hud.title.TextSize = 18
hud.serial.TextSize = 14
hud.serial.TextTransparency = 0
local hudRows = JUI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, hud.body)
local hudDist: { [number]: TextLabel } = {}

local function split(text: string): (string, string)
	local a, b = string.match(text, "^(.-)%s*(%[.*%])%s*$")
	return a or text, b or ""
end

local openTablet: (boolean) -> ()
local drawTablet: () -> ()

local hudTap = JUI.new("TextButton", { -- touch: tap the list to open the tablet
	Name = "Open", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 10, Modal = false,
}, hud.root)
hudTap.Activated:Connect(function()
	openTablet(true)
end)

local function trackedTask(): any
	for _, t in state.list do
		if t.id == tracked then
			return t
		end
	end
	local best: any = nil
	local rank = { HIGH = 3, MED = 2, LOW = 1 }
	for _, t in state.list do
		if not best or rank[t.prio] > rank[best.prio] then
			best = t
		end
	end
	tracked = best and best.id or nil
	return best
end

local function refresh()
	local show = isGuard() and (#state.list > 0 or state.paused)
	if not show then
		JUI.hide(hud.root)
		marker("task", nil)
		return
	end
	hudRows:ClearAllChildren()
	table.clear(hudDist)
	local cur = trackedTask()
	local y = 0
	if state.paused then
		JUI.text(hudRows, "JText", "Naka-hold ang mga tungkulin. Unahin ang emergency. [Tasks on hold. Emergency first.]", {
			Size = UDim2.new(1, 0, 0, 54), TextColor3 = C.Amber, TextSize = 19,
		})
		y = 58
	else
		for _, t in state.list do
			local tl, en = split(t.title)
			local mine = t == cur
			JUI.lamp(hudRows, { size = 11, color = G.PriorityColor[t.prio], on = true, position = UDim2.fromOffset(6, y + 12) })
			JUI.text(hudRows, "JText", (mine and "<b>%s</b>" or "%s"):format(tl) .. string.format(' <font size="15" color="#c4c0b0">%s</font>', en), {
				Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -78, 0, 26), TextSize = 20, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false,
			})
			hudDist[t.id] = JUI.text(hudRows, "JNum", "", {
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, y + 1), Size = UDim2.fromOffset(60, 24), TextSize = 16,
				TextXAlignment = Enum.TextXAlignment.Right,
			})
			local line = t.place
			if mine then
				for _, s in t.steps do
					if not s.done then
						line = s.text
						break
					end
				end
			end
			JUI.text(hudRows, "JDim", line, {
				Position = UDim2.fromOffset(20, y + 27), Size = UDim2.new(1, -20, 0, mine and 40 or 22), TextYAlignment = Enum.TextYAlignment.Top, TextSize = 17,
				TextColor3 = mine and C.Cream or rgb(170, 166, 152),
			})
			y += mine and 70 or 56
		end
	end
	hud.root.Size = UDim2.fromOffset(400, 26 + 24 + y)
	JUI.show(hud.root)
	if cur and cur.pos and not state.paused then
		marker("task", cur.pos, (split(cur.title)), G.PriorityColor[cur.prio])
	else
		marker("task", nil)
	end
end

-- ---------------------------------------------------------------- the security tablet (Guard, key B)
local tab = JUI.panel(gui, {
	name = "Tablet", title = "SECURITY TABLET · GUARD", serial = "JATOT · GASOLINAHAN", size = UDim2.fromOffset(940, 560),
	anchor = Vector2.new(0.5, 0.5), position = UDim2.fromScale(0.5, 0.5), closable = true, seed = 4,
})
G.readable(tab.root)
tab.title.TextSize = 18
local tabOpen = false
local tabClose = JUI.headButton(tab, "X")
local listCol = JUI.new("Frame", { Name = "List", Size = UDim2.new(0, 300, 1, -116), BackgroundTransparency = 1 }, tab.body)
JUI.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, listCol)
local screen = JUI.new("Frame", {
	Name = "Screen", Position = UDim2.fromOffset(316, 0), Size = UDim2.new(1, -316, 1, -116), BackgroundColor3 = rgb(12, 18, 13), BorderSizePixel = 0, ClipsDescendants = true,
}, tab.body)
JUI.bevel(screen, 0.92, 0.5)
for i = 0, 70 do -- faint CRT lines
	JUI.new("Frame", {
		Position = UDim2.fromOffset(0, i * 6), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.Fluoro, BackgroundTransparency = 0.96, BorderSizePixel = 0, ZIndex = 8,
	}, screen)
end
local detail = JUI.new("Frame", { Name = "Detail", Position = UDim2.fromOffset(16, 12), Size = UDim2.new(1, -32, 1, -24), BackgroundTransparency = 1 }, screen)
local gear = JUI.text(tab.body, "JDim", "", {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -82), Size = UDim2.new(1, 0, 0, 22), TextSize = 16, TextColor3 = C.Cream,
})
local radioRow = JUI.new("Frame", { Name = "Radio", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 74), BackgroundTransparency = 1 }, tab.body)
JUI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, radioRow)

local RADIO_LABEL = {
	status = { "KUMUSTA?", "status" }, help = { "TULONG", "help" }, inside = { "PASOK!", "get inside" },
	clear = { "MALINIS", "all clear" }, boxA = { "FUSEBOX A", "1 person" }, boxB = { "FUSEBOX B", "1 person" },
}
local lastRadio = -99
for i, id in G.RadioOrder do
	local b = JUI.button(radioRow, { name = id, label = RADIO_LABEL[id][1], sub = RADIO_LABEL[id][2], size = UDim2.fromOffset(143, 74), order = i, cap = C.Fluoro })
	b.Activated:Connect(function()
		if os.clock() - lastRadio < 6 then
			return
		end
		lastRadio = os.clock()
		remote:FireServer("radio", id)
	end)
end

local function gearText(): string
	local battery = player:GetAttribute("J_FlashBattery")
	local cams = {}
	local map = workspace:FindFirstChild("Map")
	local views = map and map:FindFirstChild("CCTVViews")
	if views then
		for _, v in views:GetChildren() do
			if v:GetAttribute("J_CamFault") then
				table.insert(cams, v.Name)
			end
		end
	end
	return string.format(
		"FLASHLIGHT %s [G]   ·   SUSI [KEYS] OK   ·   TOOLBOX [4]   ·   CCTV %s   ·   TAPOS [DONE] %d   ·   KITA [EARNED] ₱%d",
		battery and math.floor(battery) .. "%" or "OK",
		workspace:GetAttribute("J_CCTVOff") and "OFFLINE" or #cams > 0 and "SIRA [FAULT]: " .. table.concat(cams, ", ") or "ONLINE",
		state.done, state.earned
	)
end

drawTablet = function()
	if not tabOpen then
		return
	end
	gear.Text = gearText()
	for _, c in listCol:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	detail:ClearAllChildren()
	local cur = trackedTask()
	for i, t in state.list do
		local tl, en = split(t.title)
		local b = JUI.button(listCol, { name = "Task" .. t.id, label = tl, size = UDim2.fromOffset(300, 74), order = i, cap = G.PriorityColor[t.prio] })
		JUI.text(b, "JDim", en, {
			Position = UDim2.fromOffset(8, 40), Size = UDim2.new(1, -16, 0, 16), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3,
		})
		JUI.text(b, "JDim", t == cur and "SINUSUNDAN [TRACKED]" or t.status, {
			Position = UDim2.fromOffset(8, 56), Size = UDim2.new(1, -16, 0, 15), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = t == cur and C.Amber or nil, ZIndex = 3,
		})
		b.Activated:Connect(function()
			tracked = t.id
			refresh()
			drawTablet()
		end)
	end
	if not cur then
		JUI.text(detail, "JTitle", state.paused and "EMERGENCY" or "WALANG TUNGKULIN [NO TASKS]", { Size = UDim2.new(1, 0, 0, 30), TextColor3 = C.Fluoro })
		JUI.text(detail, "JText", "Mag-ronda muna at bantayan ang CCTV. Darating ang susunod na tawag. [Patrol and watch the cameras. The next call will come.]", {
			Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 60),
		})
		return
	end
	local tl, en = split(cur.title)
	JUI.text(detail, "JTitle", tl, { Size = UDim2.new(1, 0, 0, 28), TextSize = 25, TextColor3 = C.Fluoro })
	JUI.text(detail, "JDim", en, { Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 20), TextSize = 17 })
	local rows = {
		{ "KATEGORYA [TYPE]", cur.cat }, { "LUGAR [LOCATION]", cur.place }, { "PRIORIDAD [PRIORITY]", G.PriorityText[cur.prio], G.PriorityColor[cur.prio] },
		{ "STATUS", cur.status }, { "BAYAD [REWARD]", "₱" .. cur.reward },
	}
	for i, r in rows do
		local y = 54 + (i - 1) * 22
		JUI.text(detail, "JDim", r[1] :: string, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(160, 20), TextSize = 16 })
		JUI.text(detail, "JText", r[2] :: string, { Position = UDim2.fromOffset(166, y - 2), Size = UDim2.new(1, -166, 0, 22), TextSize = 18, TextColor3 = r[3] })
	end
	JUI.text(detail, "JText", cur.desc, { Position = UDim2.fromOffset(0, 168), Size = UDim2.new(1, 0, 0, 60), TextSize = 18, TextYAlignment = Enum.TextYAlignment.Top })
	for i, s in cur.steps do
		JUI.text(detail, "JText", (s.done and "■  " or "□  ") .. s.text, {
			Position = UDim2.fromOffset(0, 230 + (i - 1) * 22), Size = UDim2.new(1, 0, 0, 24), TextSize = 18, TextColor3 = s.done and GREEN or C.Cream, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false,
		})
	end
end

openTablet = function(on: boolean)
	if on and (not isGuard() or player:GetAttribute("HG_Frozen") == true or player:GetAttribute("J_Downed") == true) then
		return
	end
	if on == tabOpen then
		return
	end
	tabOpen = on
	play("switch_click", 0.3, on and 1.3 or 1)
	if on then
		drawTablet()
		JUI.show(tab.root)
	else
		JUI.hide(tab.root)
	end
end
tabClose.Activated:Connect(function()
	openTablet(false)
end)

local ctx = Instance.new("InputContext")
ctx.Name = "GuardContext"
local toggle = Instance.new("InputAction")
toggle.Name = "Tablet"
toggle.Type = Enum.InputActionType.Bool
toggle.Parent = ctx
for _, k in { Enum.KeyCode.B, Enum.KeyCode.DPadDown } do
	local b = Instance.new("InputBinding")
	b.KeyCode = k
	b.Parent = toggle
end
ctx.Parent = script
toggle.Pressed:Connect(function()
	openTablet(not tabOpen)
end)

-- ---------------------------------------------------------------- report cards
local askPanel: any = nil
local askId: number? = nil
local function closeAsk()
	if askPanel then
		askPanel.root:Destroy()
		askPanel = nil
		askId = nil
	end
end
local function ask(d: any)
	closeAsk()
	openTablet(false)
	askId = d.id
	local n = #d.options
	local p = JUI.panel(gui, {
		name = "Report", title = d.title, serial = "REPORT", size = UDim2.fromOffset(520, 110 + n * 62), anchor = Vector2.new(0.5, 0.5), position = UDim2.fromScale(0.5, 0.5),
	})
	askPanel = p
	G.readable(p.root)
	JUI.text(p.body, "JText", d.body, { Size = UDim2.new(1, 0, 0, 40), TextSize = 20 })
	for i, o in d.options do
		local b = JUI.button(p.body, { name = o[1], label = o[2], size = UDim2.new(1, 0, 0, 52), order = i })
		b.Position = UDim2.fromOffset(0, 46 + (i - 1) * 62)
		local l = b:FindFirstChild("Label") :: TextLabel
		l.TextSize = 20
		b.Activated:Connect(function()
			remote:FireServer("answer", d.id, o[1])
			closeAsk()
		end)
	end
	JUI.show(p.root)
end

-- ---------------------------------------------------------------- power failure
local banner: any = nil
local function showBanner(title: string, lines: { { any } }, dur: number, color: Color3)
	if banner then
		banner.root:Destroy()
	end
	local p = JUI.panel(gui, {
		name = "Banner", title = "JATOT SECURITY SYSTEM", serial = "EMERGENCY", size = UDim2.fromOffset(640, 92 + #lines * 30), anchor = Vector2.new(0.5, 0), position = UDim2.new(0.5, 0, 0, 170),
	})
	banner = p
	G.readable(p.root)
	JUI.text(p.body, "JTitle", title, { Size = UDim2.new(1, 0, 0, 38), TextSize = 34, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Center })
	for i, l in lines do
		JUI.text(p.body, "JText", l[1], {
			Position = UDim2.fromOffset(0, 40 + (i - 1) * 30), Size = UDim2.new(1, 0, 0, 28), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 21, TextColor3 = l[2],
		})
	end
	JUI.show(p.root)
	task.delay(dur, function()
		if banner == p then
			banner = nil
			JUI.hide(p.root)
			task.wait(0.3)
			p.root:Destroy()
		end
	end)
end

local status = JUI.panel(column, {
	name = "PowerStatus", title = "POWER RESTORATION STATUS", serial = "2 TAO [2 PLAYERS]", size = UDim2.fromOffset(520, 146), anchor = Vector2.zero, position = UDim2.new(),
})
G.readable(status.root)
status.title.TextSize = 18
status.root.LayoutOrder = 1
local statusRow: { [string]: any } = {}
for i, id in { "A", "B" } do
	local y = (i - 1) * 34
	statusRow[id] = {
		lamp = JUI.lamp(status.body, { size = 13, color = RED, on = true, position = UDim2.fromOffset(8, y + 12) }),
		text = JUI.text(status.body, "JText", "", { Position = UDim2.fromOffset(24, y), Size = UDim2.new(1, -24, 0, 26), TextSize = 19, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd }),
	}
end
local statusNote = JUI.text(status.body, "JDim", "", { Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 22), TextSize = 16 })

local STATUS_TEXT = { done = "Tapos na [Completed]", working = "Ginagawa [In Progress]", waiting = "Naghihintay ng tao [Needs a player]" }
local function showPower(d: any)
	if d.phase == "off" or d.phase == "done" then
		JUI.hide(status.root)
		marker("A", nil)
		marker("B", nil)
		if d.phase == "done" then
			play("door_chime", 0.4)
			showBanner("BUMALIK ANG KURYENTE", {
				{ "POWER RESTORED", GREEN },
				{ "Salamat kina / Credit to: " .. table.concat(d.names or {}, "  +  "), C.Cream },
				{ "+₱" .. (d.pesos or 0) .. " bawat isa [each]", C.Amber },
			}, 7, GREEN)
		end
		return
	end
	for id, b in d.boxes do
		local r = statusRow[id]
		local who = b.who and string.format("%s (%s) - ", b.who, b.role or "?") or ""
		r.text.Text = string.format("<b>Fusebox %s:</b> %s%s", id, who, STATUS_TEXT[b.status])
		r.lamp:set(true, b.status == "done" and GREEN or b.status == "working" and C.Amber or RED)
		marker(id, b.status ~= "done" and d.phase == "fail" and b.pos or nil, "FUSEBOX " .. id, b.status == "working" and C.Amber or RED)
	end
	statusNote.Text = d.phase == "restoring" and "Bumabalik: " .. (d.stage or "…") or "A: Main Electrical Room   ·   B: Rear Generator Room"
	JUI.show(status.root)
end

-- ---------------------------------------------------------------- messages
remote.OnClientEvent:Connect(function(kind: string, d: any)
	if kind == "tasks" then
		state = d
		refresh()
		drawTablet()
	elseif kind == "alert" then
		card(d.level, d.title, d.body, d.dur)
		play("switch_click", 0.4, d.level == "good" and 1.4 or 0.8)
		if d.level ~= "good" then
			radioClick()
		end
	elseif kind == "taskDone" then
		card("good", d.good and "TAPOS NA [TASK COMPLETE]" or "TAPOS, MAY MALI [DONE, WITH MISTAKES]", string.format("%s\n<b>+₱%d</b>", d.title, d.pesos), 5)
		play("cashier_bell", 0.3)
	elseif kind == "radio" then
		radioClick()
		local c = card(d.strange and "strange" or "radio", d.who, "“" .. d.text .. "”", 7)
		if d.strange then
			-- the same card as a teammate's, but the voice is wrong
			local s = play("radio_voice", 0.45, 0.62)
			if s then
				Debris:AddItem(s, 6)
			end
			JUI.glitch(c.panel.root, true)
		end
	elseif kind == "ask" then
		ask(d)
	elseif kind == "askClose" then
		if askId == d.id then
			closeAsk()
		end
	elseif kind == "outage" then
		openTablet(false)
		if d.main then
			showBanner("CRITICAL POWER FAILURE", {
				{ "Multiple electrical circuits have failed.", C.Cream },
				{ "Two separate fuseboxes require manual restoration.", C.Cream },
				{ "Required personnel: 2 players.", C.Amber },
			}, 9, RED)
		else
			showBanner("CRITICAL POWER FAILURE", {
				{ "Tulungan ang Guard sa dalawang fusebox. [Help the Guard with the two fuseboxes.]", C.Cream },
			}, 7, RED)
		end
	elseif kind == "power" then
		showPower(d)
	end
end)

-- ---------------------------------------------------------------- small live things
player:GetAttributeChangedSignal("J_Cam"):Connect(function() -- set by CCTVClient: the camera on the monitor
	if isGuard() then
		remote:FireServer("cam", player:GetAttribute("J_Cam") or 0)
	end
end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.25 then
		return
	end
	acc = 0
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hideMarkers = player:GetAttribute("HG_InCCTV") == true or player:GetAttribute("J_Repairing") == true
	for _, m in markers do
		m.gui.Enabled = not hideMarkers
		if root then
			if player:GetAttribute("J_Lost") then -- the Tikbalang (AnomalyClient): the marker leads round in circles
				m.part.Position = root.Position + CFrame.Angles(0, os.clock() * 0.35 + 1.4, 0):VectorToWorldSpace(m.pos - root.Position)
			elseif m.part.Position ~= m.pos then
				m.part.Position = m.pos
			end
			m.dist.Text = string.format("%d m", (root.Position - m.part.Position).Magnitude / 3.3)
		end
	end
	if root then
		for _, t in state.list do
			local l = hudDist[t.id]
			if l and t.pos then
				l.Text = string.format("%d m", (root.Position - t.pos).Magnitude / 3.3)
			end
		end
	end
	gui.Enabled = inRun() and player:GetAttribute("HG_InCCTV") ~= true
	if tabOpen then
		gear.Text = gearText()
		if player:GetAttribute("HG_Frozen") == true or player:GetAttribute("J_Downed") == true then
			openTablet(false)
		end
	end
end)

-- a slow, faint unsteadiness on the open tablet
task.spawn(function()
	while true do
		task.wait(math.random(9, 16))
		if tabOpen and player:GetAttribute("HG_ReduceFlashing") ~= true then
			JUI.glitch(tab.root)
		end
	end
end)

local function roleChanged()
	applyAll()
	if not isGuard() then
		openTablet(false)
		closeAsk()
	end
	if not inRun() then
		showPower({ phase = "off" })
		state = { list = {}, done = 0, earned = 0, paused = false }
	end
	refresh()
	if inRun() then
		remote:FireServer("hello")
	end
end
player:GetAttributeChangedSignal("J_Role"):Connect(roleChanged)
player:GetAttributeChangedSignal("J_InRun"):Connect(roleChanged)
player:GetAttributeChangedSignal("J_Repairing"):Connect(applyAll)
roleChanged()
