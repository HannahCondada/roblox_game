-- JATOT - the repair panels (StarterPlayerScripts.RepairClient)
-- Wires, fuses and breakers, opened by the server ("repairOpen") for whichever player is at the box. Any role can get one
-- during a power failure. This script only draws the panel and sends moves; the server decides if they are right.
-- While a panel is open the player stands still with a free mouse (HG_Frozen) and has the attribute J_Repairing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules")
local JUI = require(Modules:WaitForChild("JUI"))
local G = require(Modules:WaitForChild("GuardConfig"))
local Util = require(Modules:WaitForChild("Util"))
local remote = ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild(G.REMOTE) :: RemoteEvent

local C = JUI.C
local rgb = Color3.fromRGB
local GREEN, RED = rgb(104, 170, 100), rgb(206, 74, 54)

local gui = JUI.mount("GuardRepair", 24)
local panel = JUI.panel(gui, {
	name = "Repair",
	title = "ELECTRICAL BOX",
	serial = "JATOT · MAINTENANCE",
	size = UDim2.fromOffset(660, 500),
	anchor = Vector2.new(0.5, 0.5),
	position = UDim2.fromScale(0.5, 0.48),
	closable = true,
})
G.readable(panel.root)
local closeButton = JUI.headButton(panel, "X")
local place = JUI.text(panel.body, "JDim", "", { Size = UDim2.new(0.6, 0, 0, 18) })
local count = JUI.text(panel.body, "JNum", "", {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, 0, 0, 20),
	TextXAlignment = Enum.TextXAlignment.Right,
})
local help = JUI.text(panel.body, "JText", "", { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 44), TextSize = 18 })
local board = JUI.new("Frame", {
	Name = "Board", Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 1, -100),
	BackgroundColor3 = C.Well, BorderSizePixel = 0, ClipsDescendants = true,
}, panel.body)
JUI.bevel(board, 0.92, 0.5)
local result = JUI.text(panel.body, "JTitle", "", {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, -190, 0, 28),
})
JUI.text(panel.body, "JDim", "[X] isara [close]", {
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(180, 20),
	TextXAlignment = Enum.TextXAlignment.Right,
})

local session: number? = nil
local view: any = nil
local picked: number? = nil -- the wire or the empty fuse slot chosen first
local content: Frame? = nil

local function click(speed: number)
	local s = Util.makeSound("switch_click", SoundService, { Volume = 0.35, PlaybackSpeed = speed })
	if s then
		s:Play()
		game:GetService("Debris"):AddItem(s, 2)
	end
end

local function send(a: any, b: any)
	if session then
		remote:FireServer("repair", session, a, b)
	end
end

local function label(parent: Instance, text: string, size: number, color: Color3, props: { [string]: any }?): TextLabel
	local t = JUI.text(parent, "JTitle", text, {
		Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = size, TextColor3 = color, ZIndex = 5,
	})
	if props then
		for k, v in props do
			(t :: any)[k] = v
		end
	end
	return t
end

local function key(props: { [string]: any }, parent: Instance, fn: () -> ()): TextButton
	local b = JUI.new("TextButton", { Text = "", AutoButtonColor = true, BorderSizePixel = 0, Modal = true, ZIndex = 4 }, nil)
	for k, v in props do
		b[k] = v
	end
	JUI.new("UICorner", { CornerRadius = UDim.new(0, 3) }, b)
	b.Parent = parent
	b.Activated:Connect(fn)
	return b
end

-- a straight piece of cable between two points of the board (offsets in px)
local function cable(parent: Instance, a: Vector2, b: Vector2, color: Color3, thick: number)
	local mid, d = (a + b) / 2, b - a
	local f = JUI.new("Frame", {
		Name = "Cable", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(mid.X, mid.Y),
		Size = UDim2.fromOffset(d.Magnitude, thick), Rotation = math.deg(math.atan2(d.Y, d.X)),
		BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 3,
	}, parent)
	JUI.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(130, 130, 130)) }, f)
end

local draw: () -> ()

-- ---------------------------------------------------------------- wires
local W, H = 624, 338 -- the board's size in px before scaling
local function drawWires(root: Frame)
	local n = #view.left
	local gap = H / (n + 0.4)
	local done, usedRight = 0, {}
	for i = 1, n do
		if view.linked[i] ~= 0 then
			done += 1
			usedRight[view.linked[i]] = true
		end
	end
	count.Text = string.format("%d / %d", done, n)
	help.Text = "Pindutin ang kable sa kaliwa, tapos ang kaparehong kulay at letra sa kanan.  [Pick a wire on the left, then its match on the right.]"
	for i = 1, n do
		local y = (i - 0.3) * gap
		local wl, wr = G.Wires[view.left[i]], G.Wires[view.right[i]]
		local isLinked = view.linked[i] ~= 0
		-- the stubs that come out of the conduit
		cable(root, Vector2.new(0, y), Vector2.new(92, y), wl.color, 10)
		cable(root, Vector2.new(W - 92, y), Vector2.new(W, y), wr.color, 10)
		local l = key({
			Name = "L" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(104, y), Size = UDim2.fromOffset(52, 40),
			BackgroundColor3 = wl.color, Active = not isLinked, Selectable = not isLinked,
		}, root, function()
			if view.linked[i] == 0 then
				picked = picked ~= i and i or nil
				click(1.2)
				draw()
			end
		end)
		label(l, wl.key, 22, C.Ink)
		if picked == i then
			JUI.new("UIStroke", { Color = C.Cream, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, l)
		end
		local r = key({
			Name = "R" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(W - 104, y), Size = UDim2.fromOffset(52, 40),
			BackgroundColor3 = wr.color, Active = not usedRight[i], Selectable = not usedRight[i],
		}, root, function()
			if picked and not usedRight[i] then
				send(picked, i)
				picked = nil
				draw()
			end
		end)
		label(r, wr.key, 22, C.Ink)
		JUI.lamp(root, { size = 12, color = GREEN, on = isLinked, position = UDim2.fromOffset(152, y) })
		JUI.lamp(root, { size = 12, color = GREEN, on = usedRight[i] == true, position = UDim2.fromOffset(W - 152, y) })
	end
	for i = 1, n do
		if view.linked[i] ~= 0 then
			cable(root, Vector2.new(132, (i - 0.3) * gap), Vector2.new(W - 132, (view.linked[i] - 0.3) * gap), G.Wires[view.left[i]].color, 9)
		end
	end
end

-- ---------------------------------------------------------------- fuses
local function drawFuses(root: Frame)
	local good = 0
	for _, s in view.slots do
		good += s.state == "ok" and 1 or 0
	end
	count.Text = string.format("%d / %d", good, #view.slots)
	help.Text = "Bunutin ang sunog na fuse, piliin ang bakanteng puwesto, saka ang tamang ampere.  [Pull the burnt fuses, then fit the amperage printed on the slot.]"
	local step = W / #view.slots
	for i, s in view.slots do
		local x = (i - 0.5) * step
		JUI.text(root, "JNum", s.rating .. "A", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, 12), Size = UDim2.fromOffset(80, 22),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		local b = key({
			Name = "Slot" .. i, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, 40), Size = UDim2.fromOffset(74, 150),
			BackgroundColor3 = C.Soot,
		}, root, function()
			if s.state == "empty" then
				picked = i
				click(1.2)
				draw()
			else
				send(i, "pull")
			end
		end)
		if picked == i and s.state == "empty" then
			JUI.new("UIStroke", { Color = C.Cream, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		end
		if s.state ~= "empty" then
			local blown = s.state == "blown"
			local tube = JUI.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 118),
				BackgroundColor3 = blown and rgb(62, 50, 42) or C.Paper, BorderSizePixel = 0, ZIndex = 5,
			}, b)
			JUI.new("UIGradient", { Color = ColorSequence.new(rgb(255, 255, 255), rgb(150, 150, 150)) }, tube)
			for _, y in { 0, 1 } do
				JUI.new("Frame", {
					AnchorPoint = Vector2.new(0.5, y), Position = UDim2.fromScale(0.5, y), Size = UDim2.new(1, 8, 0, 24),
					BackgroundColor3 = blown and C.Rust or C.Mustard, BorderSizePixel = 0, ZIndex = 6,
				}, tube)
			end
			label(tube, blown and "SUNOG" or s.rating .. "A", blown and 11 or 15, blown and C.Cream or C.Ink, { ZIndex = 7 })
		else
			label(b, "BAKANTE", 12, C.Concrete)
		end
		JUI.lamp(root, { size = 13, color = s.state == "ok" and GREEN or RED, on = s.state ~= "empty", position = UDim2.fromOffset(x, 208) })
	end
	for k, a in G.FuseRatings do
		local b = JUI.button(root, {
			name = "Fuse" .. a, label = a .. " A", size = UDim2.fromOffset(120, 62),
			cap = C.Mustard,
		})
		b.AnchorPoint = Vector2.new(0.5, 1)
		b.Position = UDim2.fromOffset((k - 0.5) * (W / #G.FuseRatings), H - 22)
		b.Activated:Connect(function()
			if picked and view.slots[picked].state == "empty" then
				send(picked, a)
			else
				result.Text = "Pumili muna ng bakanteng puwesto. [Pick an empty slot first.]"
				result.TextColor3 = C.Amber
			end
		end)
	end
end

-- ---------------------------------------------------------------- breakers
local function drawBreakers(root: Frame)
	count.Text = string.format("%d / %d", view.at, #view.seq)
	help.Text = "Itaas ang mga breaker ayon sa pagkakasunod sa papel. Pag nagkamali, babagsak lahat.  [Raise the breakers in the order on the sheet. A wrong one trips them all.]"
	local sheet = JUI.new("Frame", {
		Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(170, H - 32), BackgroundColor3 = C.Paper, BorderSizePixel = 0, Rotation = -1, ZIndex = 3,
	}, root)
	for i, id in view.seq do
		JUI.text(sheet, "JSlipText", string.format("%d.  %s", i, G.BreakerNames[id]), {
			Position = UDim2.fromOffset(16, 14 + (i - 1) * 34), Size = UDim2.new(1, -24, 0, 30), TextSize = 19,
			TextTransparency = i <= view.at and 0.6 or 0, ZIndex = 4,
		})
	end
	local up = {}
	for i = 1, view.at do
		up[view.seq[i]] = true
	end
	for id, name in G.BreakerNames do
		local col, rowN = (id - 1) % 3, math.floor((id - 1) / 3)
		local x, y = 262 + col * 138, 84 + rowN * 168
		local b = key({
			Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(84, 104),
			BackgroundColor3 = C.Soot,
		}, root, function()
			if not up[id] then
				send(id, nil)
			end
		end)
		JUI.new("Frame", { -- the handle
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, up[id] and 0.28 or 0.72), Size = UDim2.fromOffset(44, 34),
			BackgroundColor3 = up[id] and GREEN or C.Concrete, BorderSizePixel = 0, ZIndex = 5,
		}, b)
		JUI.text(root, "JText", name, {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, y + 56), Size = UDim2.fromOffset(120, 22),
			TextXAlignment = Enum.TextXAlignment.Center,
		})
	end
end

local DRAW = { wires = drawWires, fuses = drawFuses, breakers = drawBreakers }
draw = function()
	local oldName = GuiService.SelectedObject and content and GuiService.SelectedObject:IsDescendantOf(content) and GuiService.SelectedObject.Name
	if content then
		content:Destroy()
	end
	local root = JUI.new("Frame", { Name = "Content", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, board)
	content = root
	DRAW[view.kind](root)
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		local pick = oldName and root:FindFirstChild(oldName) or root:FindFirstChildWhichIsA("GuiButton", true)
		GuiService.SelectedObject = pick :: GuiObject?
	end
end

-- ---------------------------------------------------------------- open / close
local closeContext = Instance.new("InputContext")
closeContext.Name = "RepairContext"
closeContext.Priority = 2100
closeContext.Enabled = false
local closeAction = Instance.new("InputAction")
closeAction.Name = "CloseRepair"
closeAction.Type = Enum.InputActionType.Bool
closeAction.Parent = closeContext
for _, k in { Enum.KeyCode.X, Enum.KeyCode.ButtonB } do
	local b = Instance.new("InputBinding")
	b.KeyCode = k
	b.Parent = closeAction
end
closeContext.Parent = script

local function hide()
	if not session then
		return
	end
	session = nil
	picked = nil
	closeContext.Enabled = false
	JUI.hide(panel.root)
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
	player:SetAttribute("J_Repairing", nil)
	player:SetAttribute("HG_Frozen", false)
	-- nothing may hold the mouse once the panel has faded
	task.delay(0.3, function()
		if not session and content then
			content:Destroy()
			content = nil
		end
	end)
end

local function leave()
	if session then
		remote:FireServer("leave")
		hide()
	end
end
closeButton.Activated:Connect(leave)
closeAction.Pressed:Connect(leave)
player.CharacterRemoving:Connect(hide)

remote.OnClientEvent:Connect(function(kind: string, d: any)
	if kind == "repairOpen" then
		session = d.id
		view = d.view
		picked = nil
		panel.title.Text = string.upper(d.title or "ELECTRICAL BOX")
		place.Text = d.place or ""
		result.Text = ""
		player:SetAttribute("J_Repairing", true)
		player:SetAttribute("HG_Frozen", true)
		closeContext.Enabled = true
		draw()
		JUI.show(panel.root)
	elseif kind == "repairUpdate" and session == d.id then
		view = d.view
		if view.kind == "fuses" and picked and view.slots[picked].state ~= "empty" then
			picked = nil
		end
		draw()
		if d.done then
			result.Text = "AYOS NA [REPAIR COMPLETE]"
			result.TextColor3 = GREEN
			click(0.7)
			task.delay(0.9, function()
				if session == d.id then
					hide()
				end
			end)
		elseif d.ok then
			result.Text = "TAMA [CORRECT]"
			result.TextColor3 = GREEN
			click(0.9)
		else
			result.Text = "MALI. Subukan ulit. [WRONG, try again]"
			result.TextColor3 = RED
			JUI.alarm(panel)
		end
	elseif kind == "repairClose" and session == d.id then
		hide()
	end
end)
