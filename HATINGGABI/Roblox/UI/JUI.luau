-- JATOT - UI kit (ReplicatedStorage.Modules.JUI)
-- One look for every JATOT interface: a worn gas-station control terminal. Riveted charcoal plates,
-- mustard stencil headers, amber gauge glass, petrol-blue flip tiles and a typed receipt.
-- See docs/redesign/ART_DIRECTION.md sections 3 and 4.
--
-- Client only. Colours, fonts and button states live in ONE StyleSheet (JUI_Style). Every
-- ScreenGui made with JUI.mount() is linked to it. Components never set a styled property
-- themselves, because an instance value beats the style. They only set layout and live values
-- (bar fill, needle angle, lamp colour). To restyle the whole game, edit buildSheet() below.
--
-- Pieces:  mount, panel, text, button, bar, dial, sightGlass, lamp, slip
-- Motion:  show, hide, glitch, alarm, flicker, roll
-- Helpers: C (palette), Grade, Font, patienceColor, scaled

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")

local JUI = {}

local rgb = Color3.fromRGB

JUI.C = {
	Charcoal = rgb(22, 22, 20),
	Soot = rgb(38, 36, 33),
	Grime = rgb(54, 51, 46),
	Well = rgb(13, 13, 12), -- recessed tracks and slots
	Concrete = rgb(118, 116, 108),
	Cream = rgb(214, 204, 178),
	Mustard = rgb(201, 156, 52),
	Oxide = rgb(142, 46, 36),
	Petrol = rgb(44, 70, 92),
	Rust = rgb(112, 62, 34),
	Fluoro = rgb(150, 196, 150),
	Amber = rgb(232, 160, 60),
	GlassFace = rgb(118, 78, 30), -- gauge glass, darkened toward the bottom by a gradient
	Ink = rgb(34, 28, 22),
	Paper = rgb(228, 220, 198),
	Needle = rgb(168, 38, 28),
}

-- fuel grade colours, muted to sit in the palette (FuelTypes keeps the bright ones for the 3D pump)
JUI.Grade = {
	Unleaded = rgb(70, 120, 78),
	Premium = rgb(150, 52, 40),
	Regular = rgb(170, 168, 160),
}

JUI.Font = {
	Head = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold),
	Body = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Regular),
	Num = Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium),
	Slip = Font.new("rbxasset://fonts/families/SpecialElite.json"),
}

JUI.Motion = {
	In = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Out = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
	Value = TweenInfo.new(0.15, Enum.EasingStyle.Linear),
	Slide = 12, -- px a panel travels as it appears
	GlitchGap = 6, -- s, the least time between two glitches on one panel
}

local function tag(inst: Instance, name: string)
	CollectionService:AddTag(inst, name)
end

local function new(class: string, props: { [string]: any }?, parent: Instance?): any
	local i = Instance.new(class)
	if props then
		for k, v in props do
			(i :: any)[k] = v
		end
	end
	if parent then
		i.Parent = parent
	end
	return i
end
JUI.new = new

local function corner(parent: Instance, r: UDim)
	new("UICorner", { CornerRadius = r }, parent)
end

-- ---------------------------------------------------------------- style sheet
local sheet: StyleSheet? = nil

local function rule(parent: Instance, selector: string, props: { [string]: any }, transitions: { [string]: any }?): StyleRule
	local r = Instance.new("StyleRule")
	r.Selector = selector
	r:SetProperties(props)
	if transitions then
		r:SetPropertyTransitions(transitions)
	end
	r.Parent = parent
	return r
end

local function textRule(parent: Instance, selector: string, font: Font, size: number, color: Color3, extra: { [string]: any }?)
	local p: { [string]: any } = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = font,
		TextSize = size,
		TextColor3 = color,
		RichText = true,
	}
	if extra then
		for k, v in extra do
			p[k] = v
		end
	end
	return rule(parent, selector, p)
end

local function buildSheet(): StyleSheet
	if sheet and sheet.Parent then
		return sheet
	end
	local existing = ReplicatedStorage:FindFirstChild("JUI_Style")
	if existing and existing:IsA("StyleSheet") then
		sheet = existing
		return existing
	end
	local C, F = JUI.C, JUI.Font
	local quick = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local s = Instance.new("StyleSheet")
	s.Name = "JUI_Style"

	-- plates
	rule(s, ".JPlate", { BackgroundColor3 = C.Charcoal, BorderSizePixel = 0 })
	rule(s, ".JRaised", { BackgroundColor3 = C.Soot, BorderSizePixel = 0 })
	rule(s, ".JHeader", { BackgroundColor3 = C.Mustard, BorderSizePixel = 0 })
	rule(s, ".JTrack", { BackgroundColor3 = C.Well, BorderSizePixel = 0 })
	rule(s, ".JTick", { BackgroundColor3 = C.Concrete, BackgroundTransparency = 0.3, BorderSizePixel = 0 })
	local rivet = rule(s, ".JRivet", { BackgroundColor3 = C.Grime, BorderSizePixel = 0 })
	rule(rivet, "::UICorner", { CornerRadius = UDim.new(1, 0) })
	rule(rivet, "::UIStroke", { Color = C.Well, Thickness = 1, Transparency = 0.2 })

	-- type
	textRule(s, ".JTitle", F.Head, 22, C.Cream)
	textRule(s, ".JStencil", F.Head, 15, C.Charcoal)
	textRule(s, ".JText", F.Body, 16, C.Cream, { TextWrapped = true })
	textRule(s, ".JDim", F.Body, 13, C.Concrete, { TextWrapped = true })
	textRule(s, ".JNum", F.Num, 18, C.Amber)
	textRule(s, ".JSlipText", F.Slip, 15, C.Ink)

	-- push buttons: hover lifts the plate, press sinks it (styled transitions, no tween scripts)
	local btn = rule(s, ".JButton", {
		BackgroundColor3 = C.Soot,
		BorderSizePixel = 0,
		AutoButtonColor = false,
	}, { BackgroundColor3 = quick })
	rule(btn, "::UIStroke", { Color = C.Well, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	rule(btn, "::UICorner", { CornerRadius = UDim.new(0, 2) })
	rule(btn, ":Hover", { BackgroundColor3 = C.Grime })
	rule(btn, ":Press", { BackgroundColor3 = C.Well })

	s.Parent = ReplicatedStorage -- a client-side copy; the server never sees it
	sheet = s
	return s
end
JUI.sheet = buildSheet

-- ---------------------------------------------------------------- scaling
-- One UIScale per panel, driven by the viewport (1600x1000 reference), clamped for phones and 4K.
local scaled: { [UIScale]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local watching = false

local function scaleNow(): number
	local cam = workspace.CurrentCamera
	if not cam then
		return 1
	end
	local v = cam.ViewportSize
	return math.clamp(math.min(v.Y / 1000, v.X / 1600), 0.55, 1.25)
end

local function rescale()
	local k = scaleNow()
	for s in scaled do
		s.Scale = k
	end
end

local camConn: RBXScriptConnection? = nil
local function watch()
	if watching then
		return
	end
	watching = true
	local function hook()
		if camConn then
			camConn:Disconnect()
		end
		local cam = workspace.CurrentCamera
		if cam then
			camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
		end
		rescale()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hook)
	hook()
end

function JUI.scaled(gui: GuiObject): UIScale
	local s = new("UIScale", { Scale = scaleNow() }, gui)
	scaled[s] = true
	watch()
	return s
end

-- ---------------------------------------------------------------- mount
function JUI.mount(name: string, displayOrder: number, parent: Instance?): ScreenGui
	local g = new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = displayOrder,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	new("StyleLink", { StyleSheet = buildSheet() }, g)
	g.Parent = parent or Players.LocalPlayer:WaitForChild("PlayerGui")
	return g
end

-- ---------------------------------------------------------------- text
function JUI.text(parent: Instance, style: string, text: string?, props: { [string]: any }?): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = style
	t.Text = text or ""
	-- alignment is layout, not style: left unless asked. (A style can't do this: an instance value
	-- equal to the default, such as Center, would not override a styled Left.)
	t.TextXAlignment = Enum.TextXAlignment.Left
	tag(t, style)
	if props then
		for k, v in props do
			(t :: any)[k] = v
		end
	end
	t.Parent = parent
	return t
end

-- ---------------------------------------------------------------- panel
-- A riveted charcoal plate with a mustard stencil header. Returns { root, plate, head, title, serial, body }.
-- root is a CanvasGroup so it can fade as one piece (JUI.show / JUI.hide).
export type Panel = {
	root: CanvasGroup,
	plate: Frame,
	head: Frame,
	title: TextLabel,
	serial: TextLabel,
	body: Frame,
}

local HEAD_H = 26

local function wear(plate: Frame, seed: number)
	-- a few faint stains and scratches; the same panel name always wears the same way
	local r = Random.new(seed)
	for _ = 1, 3 do
		local d = r:NextInteger(40, 110)
		local stain = new("Frame", {
			Name = "Stain",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(r:NextNumber(0.1, 0.9), r:NextNumber(0.35, 0.95)),
			Size = UDim2.fromOffset(d, d * r:NextNumber(0.5, 0.9)),
			BackgroundColor3 = r:NextNumber() < 0.5 and JUI.C.Rust or Color3.new(0, 0, 0),
			BackgroundTransparency = r:NextNumber(0.9, 0.95),
			BorderSizePixel = 0,
		}, plate)
		corner(stain, UDim.new(1, 0))
	end
	for _ = 1, 4 do
		new("Frame", {
			Name = "Scratch",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(r:NextNumber(0.05, 0.95), r:NextNumber(0.3, 0.95)),
			Size = UDim2.fromOffset(r:NextInteger(18, 60), 1),
			Rotation = r:NextNumber(-25, 25),
			BackgroundColor3 = JUI.C.Cream,
			BackgroundTransparency = r:NextNumber(0.88, 0.94),
			BorderSizePixel = 0,
		}, plate)
	end
end

local function bevel(f: GuiObject, light: number, dark: number)
	local hi = Color3.new(1, 1, 1)
	local lo = Color3.new(0, 0, 0)
	new("Frame", { Name = "BevelT", Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = hi, BackgroundTransparency = light, BorderSizePixel = 0, ZIndex = 5 }, f)
	new("Frame", { Name = "BevelL", Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = hi, BackgroundTransparency = light, BorderSizePixel = 0, ZIndex = 5 }, f)
	new("Frame", { Name = "BevelB", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = lo, BackgroundTransparency = dark, BorderSizePixel = 0, ZIndex = 5 }, f)
	new("Frame", { Name = "BevelR", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = lo, BackgroundTransparency = dark, BorderSizePixel = 0, ZIndex = 5 }, f)
end
JUI.bevel = bevel

function JUI.panel(parent: Instance, o: { [string]: any }): Panel
	local root = new("CanvasGroup", {
		Name = o.name or "Panel",
		AnchorPoint = o.anchor or Vector2.new(0.5, 1),
		Position = o.position or UDim2.new(0.5, 0, 1, -110),
		Size = o.size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Visible = false,
	}, parent)
	root:SetAttribute("JBase", root.Position)
	JUI.scaled(root)

	local plate = new("Frame", { Name = "Plate", Size = UDim2.fromScale(1, 1) }, root)
	tag(plate, "JPlate")
	corner(plate, UDim.new(0, 2))
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(rgb(255, 250, 238), rgb(196, 190, 180)),
	}, plate)
	wear(plate, #(o.name or "Panel") * 7919 + (o.seed or 0))
	bevel(plate, 0.86, 0.2)

	local head = new("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, HEAD_H), ZIndex = 2 }, root)
	tag(head, "JHeader")
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(255, 255, 255)),
			ColorSequenceKeypoint.new(0.7, rgb(236, 228, 214)),
			ColorSequenceKeypoint.new(1, rgb(196, 176, 150)),
		}),
	}, head)
	new("Frame", {
		Name = "Lip",
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = rgb(92, 70, 26),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, head)
	local title = JUI.text(head, "JStencil", o.title or "", {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -150, 1, 0),
		ZIndex = 3,
	})
	local serial = JUI.text(head, "JStencil", o.serial or "JATOT · GASOLINAHAN", {
		Name = "Serial",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, o.closable and -40 or -12, 0, 0),
		Size = UDim2.new(0, 160, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextSize = 11,
		TextTransparency = 0.35,
		ZIndex = 3,
	})

	-- rivets just inside the plate corners, below the header
	local inset = 7
	for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
		local rv = new("Frame", {
			Name = "Rivet",
			AnchorPoint = Vector2.new(c[1], c[2]),
			Position = UDim2.new(c[1], c[1] == 0 and inset or -inset, c[2], c[2] == 0 and HEAD_H + inset or -inset),
			Size = UDim2.fromOffset(6, 6),
			ZIndex = 2,
		}, root)
		tag(rv, "JRivet")
	end

	local body = new("Frame", {
		Name = "Body",
		Position = UDim2.fromOffset(18, HEAD_H + 12),
		Size = UDim2.new(1, -36, 1, -(HEAD_H + 24)),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, root)

	return { root = root, plate = plate, head = head, title = title, serial = serial, body = body }
end

-- small square header button (close / cancel)
function JUI.headButton(p: Panel, text: string): TextButton
	local b = new("TextButton", {
		Name = "HeadButton",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(24, 18),
		Text = "",
		Modal = true,
		ZIndex = 4,
	}, p.head)
	tag(b, "JButton")
	JUI.text(b, "JStencil", text, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = JUI.C.Cream,
		TextSize = 13,
		ZIndex = 5,
	})
	return b
end

-- ---------------------------------------------------------------- push button
-- o: name, label, sub (price text on a petrol-blue flip tile), cap (Color3 strip), size, order, key
function JUI.button(parent: Instance, o: { [string]: any }): TextButton
	local b = new("TextButton", {
		Name = o.name or "Button",
		Text = "",
		Size = o.size or UDim2.fromOffset(120, 84),
		LayoutOrder = o.order or 0,
		Modal = o.modal ~= false,
		ZIndex = 2,
	}, parent)
	tag(b, "JButton")
	bevel(b, 0.9, 0.4)
	if o.cap then
		local cap = new("Frame", {
			Name = "Cap",
			Position = UDim2.fromOffset(4, 4),
			Size = UDim2.new(1, -8, 0, 6),
			BackgroundColor3 = o.cap,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, b)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(150, 150, 150)) }, cap)
	end
	JUI.text(b, "JTitle", o.label or "", {
		Name = "Label",
		Position = UDim2.fromOffset(8, 14),
		Size = UDim2.new(1, -16, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 21,
		ZIndex = 3,
	})
	if o.sub then
		local tile = new("Frame", {
			Name = "Tile",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -9),
			Size = UDim2.new(1, -20, 0, 26),
			BackgroundColor3 = JUI.C.Petrol,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, b)
		corner(tile, UDim.new(0, 2))
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(170, 170, 170)) }, tile)
		new("Frame", { -- the flip-tile seam
			Name = "Seam",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			ZIndex = 5,
		}, tile)
		JUI.text(tile, "JNum", o.sub, {
			Name = "Price",
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = JUI.C.Cream,
			TextSize = 15,
			ZIndex = 4,
		})
	end
	if o.key then
		JUI.text(b, "JDim", o.key, {
			Name = "Key",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -7, 0, 11),
			Size = UDim2.fromOffset(20, 14),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextSize = 11,
			ZIndex = 3,
		})
	end
	return b
end

-- ---------------------------------------------------------------- bar
-- A square-ended bar set into the plate, ticks every 10 %. Returns an object:
--   bar:set(k, instant?)  bar:color(c)  bar:marker(k, color) -> Frame  bar:zone(a, b, color) -> Frame
export type Bar = {
	frame: Frame,
	fill: Frame,
	set: (Bar, number, boolean?) -> (),
	color: (Bar, Color3) -> (),
	marker: (Bar, number, Color3?) -> Frame,
	zone: (Bar, number, number, Color3?) -> Frame,
}

local Bar = {}
Bar.__index = Bar

function Bar:set(k: number, instant: boolean?)
	local goal = UDim2.fromScale(math.clamp(k, 0, 1), 1)
	if instant then
		self.fill.Size = goal
	else
		TweenService:Create(self.fill, JUI.Motion.Value, { Size = goal }):Play()
	end
end

function Bar:color(c: Color3)
	self.fill.BackgroundColor3 = c
end

function Bar:marker(k: number, c: Color3?): Frame
	local m = new("Frame", {
		Name = "Marker",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(math.clamp(k, 0, 1), 0, 0, -3),
		Size = UDim2.new(0, 2, 1, 6),
		BackgroundColor3 = c or JUI.C.Mustard,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, self.frame.Parent)
	-- the marker sits on the bar's holder so it can poke out above and below the track
	m.Position = UDim2.new(
		self.frame.Position.X.Scale + self.frame.Size.X.Scale * k,
		self.frame.Position.X.Offset + self.frame.Size.X.Offset * k,
		self.frame.Position.Y.Scale,
		self.frame.Position.Y.Offset - 3
	)
	m.Size = UDim2.new(0, 2, self.frame.Size.Y.Scale, self.frame.Size.Y.Offset + 6)
	return m
end

function Bar:zone(a: number, b: number, c: Color3?): Frame
	local z = new("Frame", {
		Name = "Zone",
		Position = UDim2.fromScale(a, 0),
		Size = UDim2.fromScale(math.max(0, b - a), 1),
		BackgroundColor3 = c or JUI.C.Oxide,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 2,
	}, self.frame)
	for i = 0, 14 do -- hatching
		new("Frame", {
			Name = "Hatch",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, i * 9, 0.5, 0),
			Size = UDim2.new(0, 3, 3, 0),
			Rotation = 35,
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, z)
	end
	return z
end

function JUI.bar(parent: Instance, o: { [string]: any }): Bar
	local track = new("Frame", {
		Name = o.name or "Bar",
		AnchorPoint = o.anchor or Vector2.new(0, 0),
		Position = o.position or UDim2.new(),
		Size = o.size or UDim2.new(1, 0, 0, 12),
		ClipsDescendants = true,
		ZIndex = 2,
	}, parent)
	tag(track, "JTrack")
	bevel(track, 0.92, 0.6)
	local fill = new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = o.color or JUI.C.Mustard,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, track)
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(255, 255, 255)),
			ColorSequenceKeypoint.new(0.45, rgb(225, 225, 225)),
			ColorSequenceKeypoint.new(1, rgb(140, 140, 140)),
		}),
	}, fill)
	local n = o.ticks or 10
	for i = 1, n - 1 do
		local major = (i * 2 == n)
		local t = new("Frame", {
			Name = "Tick",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(i / n, 1),
			Size = UDim2.new(0, 1, major and 1 or 0.45, 0),
			ZIndex = 4,
		}, track)
		tag(t, "JTick")
	end
	return setmetatable({ frame = track, fill = fill }, Bar) :: any
end

-- ---------------------------------------------------------------- dial
-- A round analog gauge with amber glass and a red needle (sweep 270°).
--   dial:set(v, instant?)   dial:zone(a, b, color)   dial:marker(v, color) -> Frame   dial.readout (TextLabel)
export type Dial = {
	frame: Frame,
	readout: TextLabel,
	caption: TextLabel,
	set: (Dial, number, boolean?) -> (),
	zone: (Dial, number, number, Color3) -> (),
	marker: (Dial, number, Color3?) -> Frame,
	max: number,
	face: Frame,
}

local Dial = {}
Dial.__index = Dial

local SWEEP = 270

local function angleFor(self: any, v: number): number
	return -SWEEP / 2 + SWEEP * math.clamp(v / self.max, 0, 1.04)
end

function Dial:set(v: number, instant: boolean?)
	local a = angleFor(self, v)
	if instant then
		self.pivot.Rotation = a
	else
		TweenService:Create(self.pivot, JUI.Motion.Value, { Rotation = a }):Play()
	end
	self.readout.Text = string.format(self.fmt, v)
end

function Dial:zone(a: number, b: number, c: Color3)
	for _, t in self.ticks do
		local v = t:GetAttribute("V")
		if v >= a and v <= b then
			t.BackgroundColor3 = c
			t.BackgroundTransparency = 0
			t.Size = UDim2.fromOffset(3, t.Size.Y.Offset)
		end
	end
end

-- a painted index on the rim at value v (the target line on the dial)
function Dial:marker(v: number, c: Color3?): Frame
	local a = math.rad(angleFor(self, v))
	local rr = self.radius - 6
	return new("Frame", {
		Name = "Marker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, rr * math.sin(a), 0.5, -rr * math.cos(a)),
		Size = UDim2.fromOffset(4, 16),
		Rotation = math.deg(a),
		BackgroundColor3 = c or JUI.C.Mustard,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, self.face)
end

function JUI.dial(parent: Instance, o: { [string]: any }): Dial
	local d = o.size or 150
	local max = o.max or 10
	local majors = o.majors or 5
	local minors = majors * 5
	local holder = new("Frame", {
		Name = o.name or "Dial",
		AnchorPoint = o.anchor or Vector2.new(0, 0),
		Position = o.position or UDim2.new(),
		Size = UDim2.fromOffset(d, d),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, parent)
	local bezel = new("Frame", {
		Name = "Bezel",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = JUI.C.Soot,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, holder)
	corner(bezel, UDim.new(1, 0))
	new("UIGradient", { Rotation = 45, Color = ColorSequence.new(rgb(255, 255, 255), rgb(90, 90, 90)) }, bezel)
	local face = new("Frame", {
		Name = "Face",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -14, 1, -14),
		BackgroundColor3 = JUI.C.GlassFace,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, holder)
	corner(face, UDim.new(1, 0))
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(255, 236, 200)),
			ColorSequenceKeypoint.new(0.55, rgb(214, 190, 160)),
			ColorSequenceKeypoint.new(1, rgb(110, 96, 84)),
		}),
	}, face)
	new("UIStroke", { Color = JUI.C.Well, Thickness = 2, Transparency = 0.1 }, face)

	local r = (d - 14) / 2
	local ticks = {}
	for i = 0, minors do
		local f = i / minors
		local a = math.rad(-SWEEP / 2 + SWEEP * f)
		local major = i % 5 == 0
		local rr = r - (major and 9 or 7)
		local t = new("Frame", {
			Name = "Tick",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, rr * math.sin(a), 0.5, -rr * math.cos(a)),
			Size = UDim2.fromOffset(major and 2 or 1, major and 11 or 6),
			Rotation = math.deg(a),
			BackgroundColor3 = JUI.C.Ink,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, face)
		t:SetAttribute("V", max * f)
		table.insert(ticks, t)
		if major then
			local nr = r - 26
			JUI.text(face, "JNum", tostring(math.floor(max * f + 0.5)), {
				Name = "Num",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, nr * math.sin(a), 0.5, -nr * math.cos(a)),
				Size = UDim2.fromOffset(24, 14),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = JUI.C.Ink,
				TextSize = math.max(10, math.floor(d / 13)),
				ZIndex = 4,
			})
		end
	end

	local caption = JUI.text(face, "JDim", o.caption or "", {
		Name = "Caption",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.33),
		Size = UDim2.fromOffset(d * 0.6, 14),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = JUI.C.Ink,
		TextSize = math.max(10, math.floor(d / 14)),
		ZIndex = 4,
	})
	local readout = JUI.text(face, "JNum", "", {
		Name = "Readout",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.75),
		Size = UDim2.fromOffset(math.floor(d * 0.5), math.max(16, math.floor(d / 8))),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = JUI.C.Amber,
		TextSize = math.max(11, math.floor(d / 11)),
		BackgroundTransparency = 0, -- a small odometer window under the glass
		BackgroundColor3 = JUI.C.Well,
		ZIndex = 6,
	})
	corner(readout, UDim.new(0, 2))

	-- needle: a full-size pivot frame turns, the needle hangs from its centre
	local pivot = new("Frame", {
		Name = "Pivot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Rotation = -SWEEP / 2,
		ZIndex = 5,
	}, face)
	new("Frame", {
		Name = "Needle",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(3, r - 12),
		BackgroundColor3 = JUI.C.Needle,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, pivot)
	local hub = new("Frame", {
		Name = "Hub",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = JUI.C.Charcoal,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, face)
	corner(hub, UDim.new(1, 0))
	-- glare across the glass
	local glare = new("Frame", {
		Name = "Glare",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.36, 0.26),
		Size = UDim2.fromScale(0.42, 0.18),
		Rotation = -30,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		ZIndex = 7,
	}, face)
	corner(glare, UDim.new(1, 0))

	local self = setmetatable({
		frame = holder,
		face = face,
		pivot = pivot,
		readout = readout,
		caption = caption,
		ticks = ticks,
		max = max,
		radius = r,
		fmt = o.format or "%.2f",
	}, Dial) :: any
	self:set(0, true)
	return self
end

-- ---------------------------------------------------------------- sight glass
-- A vertical tank gauge: a brass-framed glass tube that fills from the bottom, ticks every 10 %.
-- Values are fractions of the tank (0 = empty, 1 = brim).
--   glass:set(k, instant?)  glass:color(c)  glass:marker(k, color) -> Frame  glass:zone(a, b, color) -> Frame
local Glass = {}
Glass.__index = Glass

function Glass:set(k: number, instant: boolean?)
	local goal = UDim2.fromScale(1, math.clamp(k, 0, 1))
	if instant then
		self.fill.Size = goal
	else
		TweenService:Create(self.fill, JUI.Motion.Value, { Size = goal }):Play()
	end
end

function Glass:color(c: Color3)
	self.fill.BackgroundColor3 = c
end

-- a line across the glass that pokes out on both sides (target, starting level)
function Glass:marker(k: number, c: Color3?): Frame
	local t = self.frame
	return new("Frame", {
		Name = "Marker",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(
			t.Position.X.Scale + t.Size.X.Scale * 0.5,
			t.Position.X.Offset + t.Size.X.Offset * 0.5,
			t.Position.Y.Scale + t.Size.Y.Scale * (1 - math.clamp(k, 0, 1)),
			t.Position.Y.Offset + t.Size.Y.Offset * (1 - math.clamp(k, 0, 1))
		),
		Size = UDim2.new(t.Size.X.Scale, t.Size.X.Offset + 10, 0, 2),
		BackgroundColor3 = c or JUI.C.Mustard,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, t.Parent)
end

-- a hatched band between two levels (the overfill zone)
function Glass:zone(a: number, b: number, c: Color3?): Frame
	a, b = math.clamp(a, 0, 1), math.clamp(b, 0, 1)
	local z = new("Frame", {
		Name = "Zone",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1 - a),
		Size = UDim2.fromScale(1, math.max(0, b - a)),
		BackgroundColor3 = c or JUI.C.Oxide,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 4,
	}, self.frame)
	for i = 0, 24 do
		new("Frame", {
			Name = "Hatch",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, i * 8),
			Size = UDim2.new(3, 0, 0, 2),
			Rotation = -35,
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, z)
	end
	return z
end

function JUI.sightGlass(parent: Instance, o: { [string]: any }): any
	local tube = new("Frame", {
		Name = o.name or "SightGlass",
		AnchorPoint = o.anchor or Vector2.new(0, 0),
		Position = o.position or UDim2.new(),
		Size = o.size or UDim2.fromOffset(28, 140),
		ClipsDescendants = true,
		ZIndex = 2,
	}, parent)
	tag(tube, "JTrack")
	new("UIStroke", { Color = JUI.C.Mustard, Thickness = 2, Transparency = 0.25, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, tube)
	local fill = new("Frame", {
		Name = "Fill",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = o.color or JUI.C.Amber,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, tube)
	new("UIGradient", { -- a round tube: bright in the middle, dark at the walls
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(120, 120, 120)),
			ColorSequenceKeypoint.new(0.4, rgb(255, 255, 255)),
			ColorSequenceKeypoint.new(1, rgb(110, 110, 110)),
		}),
	}, fill)
	new("Frame", { -- the meniscus, a lighter skin on top of the fuel
		Name = "Meniscus",
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, fill)
	for i = 1, 9 do
		local t = new("Frame", {
			Name = "Tick",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 1 - i / 10),
			Size = UDim2.new(i == 5 and 0.5 or 0.3, 0, 0, 1),
			ZIndex = 5,
		}, tube)
		tag(t, "JTick")
	end
	new("Frame", { -- glare down the glass
		Name = "Glare",
		Position = UDim2.new(0.2, 0, 0, 3),
		Size = UDim2.new(0, 3, 1, -6),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.82,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, tube)
	return setmetatable({ frame = tube, fill = fill }, Glass) :: any
end

-- ---------------------------------------------------------------- lamp
-- A round indicator lamp. lamp:set(on, color?)  lamp:blink(times?)
local Lamp = {}
Lamp.__index = Lamp

function Lamp:set(on: boolean, c: Color3?)
	if c then
		self.color = c
	end
	self.on = on
	self.bulb.BackgroundColor3 = on and self.color or JUI.C.Well
	self.glow.Transparency = on and 0.35 or 1
	self.glow.Color = self.color
end

function Lamp:blink(times: number?)
	task.spawn(function()
		local was = self.on
		for _ = 1, times or 3 do
			self:set(false)
			task.wait(0.07)
			self:set(true)
			task.wait(0.09)
		end
		self:set(was)
	end)
end

function JUI.lamp(parent: Instance, o: { [string]: any }): any
	local s = o.size or 12
	local bulb = new("Frame", {
		Name = o.name or "Lamp",
		AnchorPoint = o.anchor or Vector2.new(0.5, 0.5),
		Position = o.position or UDim2.new(),
		Size = UDim2.fromOffset(s, s),
		BorderSizePixel = 0,
		ZIndex = 4,
	}, parent)
	corner(bulb, UDim.new(1, 0))
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(rgb(255, 255, 255), rgb(150, 150, 150)) }, bulb)
	local glow = new("UIStroke", { Thickness = 3, Transparency = 1 }, bulb)
	local self = setmetatable({ bulb = bulb, glow = glow, color = o.color or JUI.C.Fluoro, on = false }, Lamp) :: any
	self:set(o.on == true)
	return self
end

-- ---------------------------------------------------------------- receipt slip
-- A terminal slot that prints a paper slip, line by line, then thumps a rubber stamp on it.
--   slip:print(lines, stamp?)  lines = { { "HININGI", "₱100.00" }, { "-" }, { "KABUUAN", "₱100.00", bold = true } }
--   stamp = { text = "SALAMAT", color = Color3 }
local Slip = {}
Slip.__index = Slip

local LINE_H = 20

function Slip:clear()
	for _, c in self.content:GetChildren() do
		if c:IsA("GuiObject") and c.Name ~= "Tear" then
			c:Destroy()
		end
	end
	self.paper.Size = UDim2.new(1, -24, 0, 0)
end

function Slip:print(lines: { any }, stamp: { [string]: any }?)
	self:clear()
	local width = self.paper.AbsoluteSize.X
	local y = 10
	for i, ln in lines do
		local row = new("Frame", {
			Name = "Row" .. i,
			Position = UDim2.fromOffset(0, y),
			Size = UDim2.new(1, 0, 0, LINE_H),
			BackgroundTransparency = 1,
			ZIndex = 3,
		}, self.content)
		if ln[1] == "-" then
			JUI.text(row, "JSlipText", string.rep("- ", 40), {
				Size = UDim2.fromScale(1, 1),
				TextTransparency = 0.45,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 3,
			})
		else
			local w = ln.bold and "<b>%s</b>" or "%s"
			JUI.text(row, "JSlipText", string.format(w, ln[1] or ""), {
				Position = UDim2.fromOffset(14, 0),
				Size = UDim2.new(0.62, -14, 1, 0),
				ZIndex = 3,
			})
			JUI.text(row, "JSlipText", string.format(w, ln[2] or ""), {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -14, 0, 0),
				Size = UDim2.new(0.38, -14, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = ln.color,
				ZIndex = 3,
			})
		end
		y += LINE_H
	end
	local total = y + 18
	self.content.Size = UDim2.new(1, 0, 0, total)
	-- the printer feeds the paper in short steps
	task.spawn(function()
		local my = {}
		self.job = my
		local shown = 0
		while shown < total and self.job == my do
			shown = math.min(total, shown + LINE_H)
			TweenService:Create(self.paper, TweenInfo.new(0.07, Enum.EasingStyle.Linear), {
				Size = UDim2.new(1, -24, 0, shown),
			}):Play()
			task.wait(0.09)
		end
		if stamp and self.job == my then
			task.wait(0.15)
			self:stamp(stamp.text, stamp.color, width)
		end
	end)
end

function Slip:stamp(text: string, c: Color3?, _width: number?)
	local s = JUI.text(self.content, "JTitle", text, {
		Name = "Stamp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.62, 0, 1, -48),
		Size = UDim2.fromOffset(150, 40),
		Rotation = -11,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 26,
		TextColor3 = c or JUI.C.Oxide,
		TextTransparency = 0.12,
		ZIndex = 8,
	})
	new("UIStroke", {
		Color = c or JUI.C.Oxide,
		Thickness = 2,
		Transparency = 0.2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, s)
	corner(s, UDim.new(0, 3))
	local sc = new("UIScale", { Scale = 1.6 }, s)
	TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

function JUI.slip(parent: Instance, o: { [string]: any }): any
	local root = new("CanvasGroup", {
		Name = o.name or "Slip",
		AnchorPoint = o.anchor or Vector2.new(0.5, 0),
		Position = o.position or UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(o.width or 300, o.height or 420),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		Visible = false,
	}, parent)
	root:SetAttribute("JBase", root.Position)
	JUI.scaled(root)
	local slot = new("Frame", { Name = "Slot", Size = UDim2.new(1, 0, 0, 22), ZIndex = 4 }, root)
	tag(slot, "JRaised")
	corner(slot, UDim.new(0, 2))
	bevel(slot, 0.85, 0.3)
	new("Frame", {
		Name = "Mouth",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -5),
		Size = UDim2.new(1, -16, 0, 4),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 5,
	}, slot)
	local paper = new("Frame", {
		Name = "Paper",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 18),
		Size = UDim2.new(1, -24, 0, 0),
		BackgroundColor3 = JUI.C.Paper,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 2,
	}, root)
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(rgb(232, 230, 222), rgb(255, 252, 240)),
	}, paper)
	-- content hangs from the paper's lower edge, so the first printed line comes out first
	local content = new("Frame", {
		Name = "Content",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, paper)
	return setmetatable({ root = root, paper = paper, content = content }, Slip) :: any
end

-- ---------------------------------------------------------------- motion
function JUI.show(root: CanvasGroup)
	if root:GetAttribute("JShown") then
		return
	end
	root:SetAttribute("JShown", true)
	local base = root:GetAttribute("JBase") or root.Position
	root.Position = base + UDim2.fromOffset(0, JUI.Motion.Slide)
	root.GroupTransparency = 1
	root.Visible = true
	TweenService:Create(root, JUI.Motion.In, { Position = base, GroupTransparency = 0 }):Play()
end

function JUI.hide(root: CanvasGroup)
	if not root:GetAttribute("JShown") then
		return
	end
	root:SetAttribute("JShown", false)
	local base = root:GetAttribute("JBase") or root.Position
	local tw = TweenService:Create(root, JUI.Motion.Out, {
		Position = base + UDim2.fromOffset(0, JUI.Motion.Slide),
		GroupTransparency = 1,
	})
	tw.Completed:Connect(function()
		if not root:GetAttribute("JShown") then
			root.Visible = false
		end
	end)
	tw:Play()
end

-- a 2-3 frame horizontal tear with a scanline. Rate-limited per panel unless forced.
local lastGlitch: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
function JUI.glitch(root: CanvasGroup, force: boolean?): boolean
	local now = os.clock()
	if not force and now - (lastGlitch[root] or -math.huge) < JUI.Motion.GlitchGap then
		return false
	end
	lastGlitch[root] = now
	task.spawn(function()
		local base = root:GetAttribute("JBase") or root.Position
		local line = new("Frame", {
			Name = "Scanline",
			Position = UDim2.fromScale(0, math.random()),
			Size = UDim2.new(1, 0, 0, math.random(2, 4)),
			BackgroundColor3 = JUI.C.Cream,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			ZIndex = 50,
		}, root)
		local gt = root.GroupTransparency
		for _, dx in { math.random(4, 7), -math.random(2, 4) } do
			root.Position = base + UDim2.fromOffset(dx, 0)
			root.GroupTransparency = math.max(gt, 0.18)
			task.wait(1 / 30)
		end
		line:Destroy()
		root.GroupTransparency = gt
		if root:GetAttribute("JShown") then
			root.Position = base
		end
	end)
	return true
end

-- a wrong move: the header flashes oxide red twice and the panel tears once
function JUI.alarm(p: Panel)
	JUI.glitch(p.root, true)
	task.spawn(function()
		for _ = 1, 2 do
			p.head.BackgroundColor3 = JUI.C.Oxide
			task.wait(0.12)
			p.head:ResetPropertyToDefault("BackgroundColor3")
			task.wait(0.1)
		end
	end)
end

-- a fluorescent-tube stutter on any property: flicker(obj, "BackgroundTransparency", 0, 0.8)
function JUI.flicker(obj: Instance, prop: string, onValue: any, offValue: any)
	task.spawn(function()
		for _, step in { { offValue, 0.05 }, { onValue, 0.04 }, { offValue, 0.09 }, { onValue, 0 } } do
			(obj :: any)[prop] = step[1]
			if step[2] > 0 then
				task.wait(step[2])
			end
		end
	end)
end

-- a mechanical counter: rolls a label from one number to another
function JUI.roll(label: TextLabel, fmt: string, from: number, to: number, time: number?)
	local v = Instance.new("NumberValue")
	v.Value = from
	label.Text = string.format(fmt, from)
	v.Changed:Connect(function(x)
		label.Text = string.format(fmt, x)
	end)
	local tw = TweenService:Create(v, TweenInfo.new(time or 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Value = to })
	tw.Completed:Connect(function()
		v:Destroy()
	end)
	tw:Play()
end

-- patience 0..1 -> colour: muted green, faded yellow, deep orange, muted red (critical below 15 %)
function JUI.patienceColor(k: number): Color3
	if k > 0.6 then
		return rgb(104, 146, 100)
	elseif k > 0.35 then
		return rgb(196, 166, 72)
	elseif k > 0.15 then
		return rgb(196, 104, 44)
	end
	return rgb(166, 46, 36)
end

return JUI
