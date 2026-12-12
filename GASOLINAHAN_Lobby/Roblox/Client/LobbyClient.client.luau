-- GASOLINAHAN Lobby - group board UI, countdown and loading screen
-- (StarterPlayer.StarterPlayerScripts.LobbyClient, lobby place only)
--
-- The client only shows state and sends requests. The server decides everything (MatchmakingService).
-- Open the board with G, the on-screen button, or by using a registration terminal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local LobbyConfig = require(ReplicatedStorage:WaitForChild("LobbyShared"):WaitForChild("LobbyConfig"))
if game.PlaceId == LobbyConfig.GAMEPLAY_PLACE_ID then
	return
end
local remotes = ReplicatedStorage:WaitForChild("LobbyRemotes")
local GroupRequest: RemoteFunction = remotes:WaitForChild("GroupRequest")
local GroupState: RemoteEvent = remotes:WaitForChild("GroupState")
local LobbyNotice: RemoteEvent = remotes:WaitForChild("LobbyNotice")
local SessionStatus: RemoteEvent = remotes:WaitForChild("SessionStatus")

-- ---------------------------------------------------------------- style
local C = {
	bg = Color3.fromRGB(10, 11, 10),
	panel = Color3.fromRGB(18, 20, 17),
	line = Color3.fromRGB(58, 64, 52),
	text = Color3.fromRGB(214, 210, 192),
	dim = Color3.fromRGB(128, 126, 112),
	green = Color3.fromRGB(120, 230, 140),
	amber = Color3.fromRGB(240, 180, 70),
	red = Color3.fromRGB(200, 60, 50),
	redDark = Color3.fromRGB(90, 22, 20),
}
local FONT = Font.fromEnum(Enum.Font.SpecialElite)
local FONT_UI = Font.fromEnum(Enum.Font.GothamMedium)
local FONT_BOLD = Font.fromEnum(Enum.Font.GothamBold)
local FONT_MONO = Font.fromEnum(Enum.Font.Code)

local function new(class: string, props: { [string]: any }, children: { Instance }?): any
	local i = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			(i :: any)[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = i
	end
	if props.Parent then
		i.Parent = props.Parent
	end
	return i
end

local function corner(r: number)
	return new("UICorner", { CornerRadius = UDim.new(0, r) })
end
local function stroke(col: Color3, t: number?)
	return new("UIStroke", { Color = col, Thickness = t or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
local function pad(n: number)
	return new("UIPadding", { PaddingLeft = UDim.new(0, n), PaddingRight = UDim.new(0, n), PaddingTop = UDim.new(0, n), PaddingBottom = UDim.new(0, n) })
end

local function label(props: { [string]: any }): TextLabel
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.TextColor3 = props.TextColor3 or C.text
	props.FontFace = props.FontFace or FONT_UI
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextWrapped = true
	return new("TextLabel", props)
end

local function button(text: string, col: Color3, props: { [string]: any }): TextButton
	props.Text = text
	props.BackgroundColor3 = col
	props.TextColor3 = props.TextColor3 or C.text
	props.FontFace = props.FontFace or FONT_BOLD
	props.TextScaled = true
	props.AutoButtonColor = true
	local b = new("TextButton", props, { corner(4), stroke(C.line), new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }) })
	return b
end

-- ---------------------------------------------------------------- root gui
local gui = new("ScreenGui", {
	Name = "LobbyUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
	Parent = player:WaitForChild("PlayerGui"),
})
local scale = new("UIScale", { Parent = gui })
local function rescale()
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize or Vector2.new(1280, 720)
	scale.Scale = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.62, 1.25)
end
rescale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

-- title card, top-left
local titleCard = new("Frame", { Name = "Title", BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 18), Size = UDim2.fromOffset(420, 70), Parent = gui })
label({ Text = "GASOLINAHAN", FontFace = FONT, TextSize = 34, Size = UDim2.new(1, 0, 0, 38), TextColor3 = C.text, Parent = titleCard })
label({ Text = "KM 46  ·  1 KM BAGO ANG ISTASYON  ·  2:14 AM", FontFace = FONT_MONO, TextSize = 13, TextColor3 = C.dim, Position = UDim2.fromOffset(2, 40), Size = UDim2.new(1, 0, 0, 18), Parent = titleCard })

-- board toggle button, bottom-right
local boardBtn = button("[G]  TALAAN NG GRUPO  ·  GROUPS", C.panel, {
	Name = "BoardButton",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -24, 1, -24),
	Size = UDim2.fromOffset(300, 44),
	Parent = gui,
})

-- my-group chip, under the title
local chip = new("Frame", { Name = "GroupChip", BackgroundColor3 = C.panel, BackgroundTransparency = 0.15, Position = UDim2.fromOffset(24, 88), Size = UDim2.fromOffset(300, 34), Visible = false, Parent = gui }, { corner(4), stroke(C.line) })
local chipText = label({ FontFace = FONT_MONO, TextSize = 14, Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(10, 0), Parent = chip })

-- notice toast
local toast = label({
	Name = "Toast",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 24),
	Size = UDim2.fromOffset(620, 44),
	BackgroundColor3 = C.bg,
	BackgroundTransparency = 0.1,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextSize = 16,
	Visible = false,
	ZIndex = 20,
	Parent = gui,
})
corner(4).Parent = toast
stroke(C.redDark, 1).Parent = toast
local toastToken = 0
local function showToast(text: string, secs: number?)
	toastToken += 1
	local my = toastToken
	toast.Text = text
	toast.Visible = true
	task.delay(secs or 3.5, function()
		if toastToken == my then
			toast.Visible = false
		end
	end)
end

-- ---------------------------------------------------------------- the board
local board = new("Frame", {
	Name = "Board",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(880, 520),
	BackgroundColor3 = C.bg,
	BackgroundTransparency = 0.04,
	Visible = false,
	Parent = gui,
}, { corner(6), stroke(C.line, 2) })

local head = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 56), Parent = board }, { pad(14) })
label({ Text = "TALAAN NG MGA GRUPO", FontFace = FONT, TextSize = 28, Size = UDim2.new(1, -60, 0, 30), Parent = head })
label({ Text = "Group registry  ·  hanggang " .. LobbyConfig.MAX_GROUP_SIZE .. " katao bawat grupo  ·  up to " .. LobbyConfig.MAX_GROUP_SIZE .. " per group", TextSize = 13, TextColor3 = C.dim, Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, -60, 0, 18), Parent = head })
local closeBtn = button("X", C.redDark, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(36, 36), Parent = head })

new("Frame", { BackgroundColor3 = C.line, BorderSizePixel = 0, Position = UDim2.fromOffset(14, 58), Size = UDim2.new(1, -28, 0, 1), Parent = board })

-- left: all groups
local left = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 68), Size = UDim2.new(0.56, -20, 1, -82), Parent = board })
label({ Text = "MGA GRUPO  [AVAILABLE GROUPS]", FontFace = FONT_BOLD, TextSize = 14, TextColor3 = C.dim, Size = UDim2.new(1, 0, 0, 20), Parent = left })
local list = new("ScrollingFrame", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(0, 26),
	Size = UDim2.new(1, 0, 1, -82),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = C.line,
	BorderSizePixel = 0,
	Parent = left,
}, { new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
local emptyText = label({ Text = "Wala pang grupo. Gumawa ka ng isa, o lumapit sa isang terminal.\n[No groups yet. Create one, or walk up to a terminal.]", TextSize = 14, TextColor3 = C.dim, Size = UDim2.new(1, 0, 0, 60), Visible = false, Parent = list })
local createBtn = button("+  GUMAWA NG GRUPO  ·  CREATE GROUP", Color3.fromRGB(32, 52, 34), { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 46), Parent = left })

-- right: my group
local right = new("Frame", { BackgroundColor3 = C.panel, Position = UDim2.new(0.56, 6, 0, 68), Size = UDim2.new(0.44, -20, 1, -82), Parent = board }, { corner(4), stroke(C.line), pad(12) })
label({ Text = "ANG GRUPO MO  [YOUR GROUP]", FontFace = FONT_BOLD, TextSize = 14, TextColor3 = C.dim, Size = UDim2.new(1, 0, 0, 20), Parent = right })
local myTitle = label({ Text = "", FontFace = FONT, TextSize = 22, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 28), Parent = right })
local myStatus = label({ Text = "", FontFace = FONT_MONO, TextSize = 14, TextColor3 = C.green, Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 18), Parent = right })
local memberList = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 78), Size = UDim2.new(1, 0, 0, 4 * 44), Parent = right }, { new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }) })
local hint = label({ Text = "", TextSize = 12, TextColor3 = C.dim, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -104), Size = UDim2.new(1, 0, 0, 34), Parent = right })
local startBtn = button("SIMULAN  ·  START", Color3.fromRGB(110, 28, 22), { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -52), Size = UDim2.new(1, 0, 0, 46), Parent = right })
local leaveBtn = button("UMALIS  ·  LEAVE GROUP", C.panel, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 42), Parent = right })
local noGroup = label({ Text = "Wala ka pang grupo.\nGumawa o sumali sa kaliwa, o gamitin ang isang terminal sa talaan.\n\n[You're not in a group. Create or join one on the left, or use a terminal in the registration hall.]", TextSize = 15, TextColor3 = C.dim, Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 130), Parent = right })

-- ---------------------------------------------------------------- countdown + loading
local countdown = new("Frame", { Name = "Countdown", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 30, Parent = gui })
local cdNum = label({ Text = "5", FontFace = FONT, TextSize = 140, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(300, 170), TextColor3 = C.text, ZIndex = 31, Parent = countdown })
label({ Text = "Paalis na ang grupo...  [Your group is leaving]", FontFace = FONT_MONO, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.54), Size = UDim2.fromOffset(600, 24), TextColor3 = C.dim, ZIndex = 31, Parent = countdown })
local cancelBtn = button("KANSELAHIN  ·  CANCEL", C.redDark, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.62), Size = UDim2.fromOffset(240, 40), ZIndex = 31, Visible = false, Parent = countdown })

local TIPS = {
	"Huwag kang lilingon kapag may tumawag sa pangalan mo.  [Don't turn around when something calls your name.]",
	"Bilangin ang mga kasama mo. Kung sobra ang bilang, umalis ka na.  [Count your friends. If there's one too many, leave.]",
	"Ang ilaw ay kaibigan. Ang dilim, hindi palagi.  [Light is a friend. The dark isn't, not always.]",
	"Walang dumadaan sa Km 47 pagkalipas ng alas-dos.  [Nobody passes Km 47 after two in the morning.]",
	"Kung may kumatok sa banyo, huwag mong buksan.  [If something knocks in the restroom, don't open it.]",
}

local function makeLoading(parent: Instance): Frame
	local f = new("Frame", { Name = "Loading", BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.fromScale(1, 1), ZIndex = 50, Parent = parent })
	label({ Name = "Head", Text = "KM 47  ·  2:30 AM", FontFace = FONT, TextSize = 42, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(700, 60), ZIndex = 51, Parent = f })
	label({ Name = "Sub", Text = "Papunta sa gasolinahan...  [On the way to the gas station]", FontFace = FONT_MONO, TextSize = 18, TextColor3 = Color3.fromRGB(150, 146, 130), TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 26), ZIndex = 51, Parent = f })
	label({ Name = "Tip", Text = TIPS[math.random(#TIPS)], FontFace = FONT_UI, TextSize = 15, TextColor3 = Color3.fromRGB(110, 104, 92), TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -48), Size = UDim2.fromOffset(820, 44), ZIndex = 51, Parent = f })
	new("Frame", { Name = "Bar", BackgroundColor3 = Color3.fromRGB(120, 24, 18), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromOffset(0, 2), ZIndex = 51, Parent = f })
	return f
end

local loading = makeLoading(gui)
loading.Visible = false

local loadingAnim: thread? = nil
local function showLoading(on: boolean)
	if loadingAnim then
		pcall(task.cancel, loadingAnim)
		loadingAnim = nil
	end
	loading.Visible = on
	if not on then
		return
	end
	board.Visible = false
	countdown.Visible = false
	local tip = loading:FindFirstChild("Tip") :: TextLabel
	tip.Text = TIPS[math.random(#TIPS)]
	local bar = loading:FindFirstChild("Bar") :: Frame
	bar.Size = UDim2.fromOffset(0, 2)
	TweenService:Create(bar, TweenInfo.new(LobbyConfig.LOADING_MIN_SECONDS + 4, Enum.EasingStyle.Sine), { Size = UDim2.fromOffset(420, 2) }):Play()
	local headL = loading:FindFirstChild("Head") :: TextLabel
	loadingAnim = task.spawn(function()
		while loading.Visible do
			headL.TextTransparency = math.random() < 0.12 and 0.7 or 0
			task.wait(0.08 + math.random() * 0.2)
		end
	end)
	-- the same screen stays up during the teleport itself
	pcall(function()
		local tg = Instance.new("ScreenGui")
		tg.IgnoreGuiInset = true
		makeLoading(tg)
		TeleportService:SetTeleportGui(tg)
	end)
end

-- rejoin offer (a dropped player whose run is still going)
local rejoinBtn = button("BUMALIK SA LARO  ·  REJOIN YOUR RUN", Color3.fromRGB(110, 28, 22), {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -90),
	Size = UDim2.fromOffset(380, 48),
	Visible = false,
	Parent = gui,
})

-- ---------------------------------------------------------------- state -> UI
local state = { groups = {}, max = LobbyConfig.MAX_GROUP_SIZE, slots = LobbyConfig.TERMINAL_COUNT }
local myGroup: any = nil

local function request(action: string, arg: any?)
	local ok, res = pcall(function()
		return GroupRequest:InvokeServer(action, arg)
	end)
	if not ok then
		showToast("Hindi maabot ang server. [Couldn't reach the server.]")
		return false
	end
	if res and res.msg then
		showToast(res.msg)
	end
	return res and res.ok
end

local STATUS = {
	open = { "BUKAS  [OPEN]", C.green },
	countdown = { "PAALIS NA  [LEAVING]", C.amber },
	teleporting = { "NASA BIYAHE  [IN TRANSIT]", C.red },
}

local function groupRow(g: any, order: number): Frame
	local leaderName = "?"
	for _, m in g.members do
		if m.leader then
			leaderName = m.display
		end
	end
	local row = new("Frame", { BackgroundColor3 = C.panel, Size = UDim2.new(1, -6, 0, 58), LayoutOrder = order }, { corner(4), stroke(myGroup and myGroup.id == g.id and C.green or C.line) })
	label({ Text = string.format("T%02d", g.slot), FontFace = FONT_MONO, TextSize = 13, TextColor3 = C.dim, Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(40, 18), Parent = row })
	label({ Text = "Grupo ni " .. leaderName, FontFace = FONT_BOLD, TextSize = 16, Position = UDim2.fromOffset(52, 5), Size = UDim2.new(1, -230, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	local st = STATUS[g.status] or STATUS.open
	local full = g.count >= g.max
	label({ Text = (full and g.status == "open") and "PUNO  [FULL]" or st[1], FontFace = FONT_MONO, TextSize = 12, TextColor3 = (full and g.status == "open") and C.amber or st[2], Position = UDim2.fromOffset(52, 30), Size = UDim2.new(1, -230, 0, 18), Parent = row })
	-- capacity pips
	local pips = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -96, 0.5, 0), Size = UDim2.fromOffset(110, 20), Parent = row }, { new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center }) })
	for i = 1, g.max do
		new("Frame", { BackgroundColor3 = i <= g.count and C.green or C.line, Size = UDim2.fromOffset(10, 14), BorderSizePixel = 0, Parent = pips }, { corner(2) })
	end
	label({ Text = string.format("%d/%d", g.count, g.max), FontFace = FONT_MONO, TextSize = 14, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -60, 0.5, 0), Size = UDim2.fromOffset(34, 20), TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
	local canJoin = not myGroup and g.status == "open" and not full
	local jb = button(myGroup and myGroup.id == g.id and "IKAW" or "SUMALI", canJoin and Color3.fromRGB(32, 52, 34) or C.bg, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(46 + 0, 34),
		TextColor3 = canJoin and C.text or C.dim,
		Active = canJoin,
		AutoButtonColor = canJoin,
		Parent = row,
	})
	jb.Size = UDim2.fromOffset(48, 34)
	if canJoin then
		jb.Activated:Connect(function()
			request("join", g.id)
		end)
	end
	return row
end

local function memberRow(m: any): Frame
	local row = new("Frame", { BackgroundColor3 = C.bg, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = m.order }, { corner(3), stroke(m.leader and C.amber or C.line) })
	label({ Text = (m.leader and "★  " or "     ") .. m.display, FontFace = FONT_BOLD, TextSize = 15, TextColor3 = m.userId == player.UserId and C.green or C.text, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -130, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
	label({ Text = (m.leader and "LIDER · " or "") .. string.upper(m.role or ""), FontFace = FONT_MONO, TextSize = 12, TextColor3 = m.leader and C.amber or C.dim, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(130, 40), TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
	return row
end

local function render()
	myGroup = nil
	for _, g in state.groups do
		for _, m in g.members do
			if m.userId == player.UserId then
				myGroup = g
			end
		end
	end
	-- left list
	for _, c in list:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	emptyText.Visible = #state.groups == 0
	for i, g in state.groups do
		groupRow(g, i).Parent = list
	end
	local slotsFree = #state.groups < state.slots
	createBtn.Visible = not myGroup
	createBtn.Active = slotsFree
	createBtn.Text = slotsFree and "+  GUMAWA NG GRUPO  ·  CREATE GROUP" or "PUNO ANG MGA TERMINAL  ·  ALL TERMINALS TAKEN"
	-- right panel
	for _, c in memberList:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	noGroup.Visible = not myGroup
	myTitle.Visible = myGroup ~= nil
	myStatus.Visible = myGroup ~= nil
	leaveBtn.Visible = myGroup ~= nil
	startBtn.Visible = false
	hint.Text = ""
	if myGroup then
		local amLeader = false
		for _, m in myGroup.members do
			memberRow(m).Parent = memberList
			if m.leader and m.userId == player.UserId then
				amLeader = true
			end
		end
		for i = #myGroup.members + 1, myGroup.max do
			local row = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), LayoutOrder = i, Parent = memberList }, { corner(3), stroke(C.line) })
			label({ Text = "     — bakante [open slot] —", FontFace = FONT_MONO, TextSize = 13, TextColor3 = C.line, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, 0), Parent = row })
		end
		myTitle.Text = string.format("Terminal %02d  ·  %d/%d", myGroup.slot, myGroup.count, myGroup.max)
		local st = STATUS[myGroup.status] or STATUS.open
		myStatus.Text = st[1]
		myStatus.TextColor3 = st[2]
		startBtn.Visible = amLeader and myGroup.status == "open"
		leaveBtn.Active = myGroup.status ~= "teleporting"
		if amLeader then
			hint.Text = "Ikaw ang lider. Puwedeng magsimula kahit kulang pa sa " .. myGroup.max .. ".  [You lead. You can start with fewer than " .. myGroup.max .. ".]"
		else
			hint.Text = "Hinihintay ang lider na magsimula.  [Waiting for the leader to start.]"
		end
		chip.Visible = true
		chipText.Text = string.format("GRUPO · T%02d · %d/%d · %s", myGroup.slot, myGroup.count, myGroup.max, amLeader and "LIDER" or "KASAPI")
		cancelBtn.Visible = amLeader and myGroup.status == "countdown"
	else
		chip.Visible = false
	end
	-- terminal prompts: local text per player
	local root = workspace:FindFirstChild("GASOLINAHAN_Lobby")
	local folder = root and root:FindFirstChild("Matchmaking") and root.Matchmaking:FindFirstChild("Terminals")
	if folder then
		for _, t in folder:GetChildren() do
			local prompt = t:FindFirstChild("Prompt", true) :: ProximityPrompt?
			local slot = t:GetAttribute("Slot")
			if prompt and slot then
				local here = nil
				for _, g in state.groups do
					if g.slot == slot then
						here = g
					end
				end
				prompt.ObjectText = string.format("Terminal %02d", slot)
				if myGroup and here and myGroup.id == here.id then
					prompt.ActionText = "Buksan ang grupo [Open group]"
				elseif myGroup then
					prompt.ActionText = "Tingnan [View]"
				elseif not here then
					prompt.ActionText = "Gumawa ng grupo [Create group]"
				elseif here.status ~= "open" then
					prompt.ActionText = "Paalis na [Leaving]"
				elseif here.count >= here.max then
					prompt.ActionText = "Puno na [Full]"
				else
					prompt.ActionText = string.format("Sumali %d/%d [Join]", here.count, here.max)
				end
			end
		end
	end
end

local function openBoard(on: boolean)
	board.Visible = on
	if on then
		render()
	end
end

-- ---------------------------------------------------------------- wiring
boardBtn.Activated:Connect(function()
	openBoard(not board.Visible)
end)
closeBtn.Activated:Connect(function()
	openBoard(false)
end)
createBtn.Activated:Connect(function()
	if createBtn.Active then
		request("create")
	end
end)
leaveBtn.Activated:Connect(function()
	request("leave")
end)
startBtn.Activated:Connect(function()
	request("start")
end)
cancelBtn.Activated:Connect(function()
	request("cancel")
end)
rejoinBtn.Activated:Connect(function()
	rejoinBtn.Visible = false
	request("rejoin")
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.G then
		openBoard(not board.Visible)
	elseif input.KeyCode == Enum.KeyCode.Escape and board.Visible then
		openBoard(false)
	end
end)

GroupState.OnClientEvent:Connect(function(s)
	if type(s) == "table" and type(s.groups) == "table" then
		state = s
		render()
	end
end)

LobbyNotice.OnClientEvent:Connect(function(text)
	if type(text) == "string" then
		showToast(text)
	end
end)

SessionStatus.OnClientEvent:Connect(function(kind, arg)
	if kind == "countdown" then
		countdown.Visible = true
		board.Visible = false
		cdNum.Text = tostring(arg)
		cdNum.TextTransparency = 0
		cdNum.TextSize = 170
		TweenService:Create(cdNum, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { TextSize = 130, TextTransparency = 0.35 }):Play()
		render()
	elseif kind == "loading" then
		showLoading(true)
	elseif kind == "cancelled" then
		countdown.Visible = false
		showToast(tostring(arg))
	elseif kind == "failed" then
		countdown.Visible = false
		showLoading(false)
		pcall(function()
			TeleportService:SetTeleportGui(nil)
		end)
		showToast(tostring(arg), 6)
	elseif kind == "openBoard" then
		openBoard(true)
	elseif kind == "rejoinOffer" then
		rejoinBtn.Visible = true
	end
end)

-- first state (the server also pushes one on join)
task.spawn(function()
	request("sync")
end)

if RunService:IsStudio() then
	print("[Lobby] client ready (Studio)")
end
