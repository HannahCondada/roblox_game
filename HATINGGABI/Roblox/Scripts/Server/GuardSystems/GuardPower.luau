-- JATOT - the station's power, split into areas (ServerScriptService.GuardSystems.GuardPower)
--
--   Power.cut(area, reason) / Power.restore(area, reason)    area: "store" "canopy" "cr" "perimeter" "rooms"
--   Power.post(id, on)                                       one perimeter light
--   Power.reset()                                            everything back to normal
--
-- An area is dark while at least one reason holds it, so a breaker trip and a full power failure can overlap.
-- Cutting never forgets what a light was doing: each property is HELD. While held, the game's own systems (the store
-- light switch, Station.setLights, a repaired lamp) may still write to it; the value is remembered and applied when the
-- power returns. Pumps and CCTV read the workspace attributes J_PumpsOff and J_CCTVOff, set only by the power failure.

local CollectionService = game:GetService("CollectionService")

local Kit = require(script.Parent:WaitForChild("GuardKit"))
local rng = Kit.rng

local Power = {}

type Hold = { inst: Instance, prop: string, attr: boolean, want: any, saved: any, conn: RBXScriptConnection? }

local members: { [string]: { { inst: Instance, prop: string, attr: boolean?, off: any } } } = {
	store = {}, canopy = {}, cr = {}, perimeter = {}, rooms = {},
}
local holds: { [string]: { Hold } } = {}
local reasons: { [string]: { [string]: boolean } } = { store = {}, canopy = {}, cr = {}, perimeter = {}, rooms = {} }

-- ---------------------------------------------------------------- what belongs to which area
local DARK = Color3.fromRGB(58, 58, 54)
local seen: { [Instance]: boolean } = {}

local function add(area: string, d: Instance)
	if seen[d] then
		return
	end
	if d:IsA("Light") then
		seen[d] = true
		table.insert(members[area], { inst = d, prop = "Enabled", off = false })
	elseif d:IsA("BasePart") and d.Material == Enum.Material.Neon then
		if string.find(d.Name, "Candle") or string.find(d.Name, "Radio") then
			return -- candles and the battery radio don't use the mains
		end
		seen[d] = true
		table.insert(members[area], { inst = d, prop = "Material", off = Enum.Material.SmoothPlastic })
		table.insert(members[area], { inst = d, prop = "Color", off = DARK })
	end
end

local function addAll(area: string, root: Instance?)
	if root then
		for _, d in root:GetDescendants() do
			add(area, d)
		end
	end
end

local function build()
	local map = workspace:FindFirstChild("Map")
	local lights = map and map:FindFirstChild("Lights")
	if lights then
		for _, l in lights:GetChildren() do
			local n = l.Name
			local area = (n == "StoreLight" or n == "StoreDoorLamp" or n == "StoreSignLight") and "store"
				or (n == "CanopySpot" or n == "SignLight") and "canopy"
				or (n == "CRInside" or n == "CROutside") and "cr"
			if area then
				add(area, l)
				addAll(area, l)
			end
		end
	end
	addAll("store", workspace:FindFirstChild("ConvenienceStore"))
	for _, p in CollectionService:GetTagged("HG_StoreLightPart") do
		add("store", p)
	end
	local tv = workspace:FindFirstChild("ConvenienceStore") and workspace.ConvenienceStore:FindFirstChild("CCTV_TV")
	if tv then
		for _, d in tv:GetDescendants() do
			if d:IsA("SurfaceGui") then
				table.insert(members.store, { inst = d, prop = "Enabled", off = false })
			end
		end
	end
	-- fans and the flicker tube follow this attribute (InteriorFXClient, WorldFXClient)
	table.insert(members.store, { inst = workspace, prop = "StoreLightsOn", attr = true, off = false })

	local gas = workspace:FindFirstChild("GasStation")
	if gas then
		for _, c in gas:GetChildren() do
			local cr = string.find(c.Name, "Restroom") ~= nil or string.find(c.Name, "^CR") ~= nil
			add(cr and "cr" or "canopy", c)
			addAll(cr and "cr" or "canopy", c)
		end
	end
	local pumps = workspace:FindFirstChild("FuelPumps")
	if pumps then
		addAll("canopy", pumps)
		for _, d in pumps:GetDescendants() do
			if d:IsA("SurfaceGui") and d.Name == "Display" then
				table.insert(members.canopy, { inst = d, prop = "Enabled", off = false })
			end
		end
	end
	for _, l in CollectionService:GetTagged("HG_CanopyLight") do
		add("canopy", l)
		addAll("canopy", l) -- the kerosene booth's tube is tagged on its part
	end
	for _, l in CollectionService:GetTagged("HG_CRLight") do
		add("cr", l)
	end
	for _, d in Kit.root.Cameras:GetDescendants() do
		if string.find(d.Name, "Led") then
			add("store", d) -- the recorder and its cameras hang on the store's circuit
		end
	end
	for _, m in Kit.root.PerimeterLights:GetChildren() do
		addAll("perimeter", m)
	end
	for _, m in Kit.root.Rooms:GetChildren() do
		for _, d in m:GetDescendants() do
			if not d:FindFirstAncestor("EmergencyLamp") and d.Name ~= "EmergencyLamp" then
				add("rooms", d)
			end
		end
	end
end

-- ---------------------------------------------------------------- holding a property
local function read(h: Hold): any
	if h.attr then
		return h.inst:GetAttribute(h.prop)
	end
	return (h.inst :: any)[h.prop]
end
local function write(h: Hold, v: any)
	if h.attr then
		h.inst:SetAttribute(h.prop, v)
	else
		(h.inst :: any)[h.prop] = v
	end
end

local function hold(area: string)
	local list = {}
	for _, m in members[area] do
		if m.inst.Parent or m.inst == workspace then
			local h: Hold = { inst = m.inst, prop = m.prop, attr = m.attr == true, want = m.off, saved = nil, conn = nil }
			h.saved = read(h)
			write(h, h.want)
			local sig = h.attr and h.inst:GetAttributeChangedSignal(h.prop) or h.inst:GetPropertyChangedSignal(h.prop)
			h.conn = sig:Connect(function()
				local v = read(h)
				if v ~= h.want then
					h.saved = v
					write(h, h.want)
				end
			end)
			if m.inst:IsA("Light") then
				m.inst:SetAttribute("J_PowerCut", true) -- WrongnessClient must not relight it
			end
			table.insert(list, h)
		end
	end
	holds[area] = list
end

local function release(area: string)
	for _, h in holds[area] or {} do
		if h.conn then
			h.conn:Disconnect()
		end
		if h.inst.Parent or h.inst == workspace then
			write(h, h.saved)
			if h.inst:IsA("Light") then
				h.inst:SetAttribute("J_PowerCut", nil)
			end
		end
	end
	holds[area] = nil :: any
end

function Power.isCut(area: string): boolean
	return next(reasons[area]) ~= nil
end

function Power.cut(area: string, reason: string)
	local was = Power.isCut(area)
	reasons[area][reason] = true
	if not was then
		hold(area)
	end
end

function Power.restore(area: string, reason: string)
	if not reasons[area][reason] then
		return
	end
	reasons[area][reason] = nil
	if not Power.isCut(area) then
		release(area)
	end
end

-- ---------------------------------------------------------------- perimeter lights
type Post = { id: string, model: Model, name: string, lamp: BasePart, lights: { Light }, box: Vector3, on: boolean, blink: number, door: Model? }
local posts: { [string]: Post } = {}
Power.posts = posts

local POST_NAMES = {
	Light_Entrance = "Harapan [Main entrance]",
	Light_Left = "Kaliwang gilid [Left side]",
	Light_Right = "Kanang gilid [Right side]",
	Light_Parking = "Paradahan [Parking area]",
	Light_RearStorage = "Likod na imbakan [Rear storage]",
	Light_Fence = "Bakod sa likod [Perimeter fence]",
}

local function buildPosts()
	for _, m in Kit.root.PerimeterLights:GetChildren() do
		local lamp = m:FindFirstChild("LightPost_Lamp_GlowWarm") :: BasePart
		local lights = {}
		for _, d in m:GetDescendants() do
			if d:IsA("Light") then
				table.insert(lights, d)
			end
		end
		posts[m.Name] = {
			id = m.Name,
			model = m :: Model,
			name = POST_NAMES[m.Name] or m.Name,
			lamp = lamp,
			lights = lights,
			box = (m:GetPivot() * CFrame.new(0, 4.6, -1.4)).Position,
			on = true,
			blink = 0,
			door = m:FindFirstChild("LightPost_Door") :: Model?,
		}
	end
end

local WARM = Color3.fromRGB(255, 206, 140)
local function applyPost(p: Post, on: boolean)
	p.on = on
	for _, l in p.lights do
		l.Enabled = on
	end
	p.lamp.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
	p.lamp.Color = on and WARM or DARK
end

function Power.post(id: string, on: boolean)
	local p = posts[id]
	if p then
		p.blink += 1 -- stops a blink that is still running
		applyPost(p, on)
	end
end

-- a few slow blinks, ending in the given state (no strobing: at least 0.12 s between changes)
function Power.blink(id: string, times: number, final: boolean)
	local p = posts[id]
	p.blink += 1
	local my = p.blink
	task.spawn(function()
		for i = 1, times do
			if p.blink ~= my then
				return
			end
			applyPost(p, i % 2 == 0)
			task.wait(rng:NextNumber(0.12, 0.4))
		end
		if p.blink == my then
			applyPost(p, final)
		end
	end)
end

-- ---------------------------------------------------------------- cabinet doors (posts, fuseboxes, breaker panels)
local TweenService = game:GetService("TweenService")
function Power.swing(leaf: Model?, open: boolean, t: number?)
	if not leaf then
		return
	end
	local closed = leaf:GetAttribute("ClosedCF") :: CFrame
	local angle = math.rad(leaf:GetAttribute("OpenAngle") :: number)
	if not closed or (leaf:GetAttribute("Open") == true) == open then
		return
	end
	leaf:SetAttribute("Open", open)
	local v = Instance.new("NumberValue")
	v.Value = open and 0 or 1
	v.Changed:Connect(function(a)
		if leaf.Parent then
			leaf:PivotTo(closed * CFrame.Angles(0, angle * a, 0))
		end
	end)
	local tw = TweenService:Create(v, TweenInfo.new(t or 0.6, Enum.EasingStyle.Sine), { Value = open and 1 or 0 })
	tw.Completed:Once(function()
		v:Destroy()
	end)
	tw:Play()
	Kit.sound("door_creak", closed.Position, { Volume = 0.35, PlaybackSpeed = 1.7, RollOffMaxDistance = 35 })
end

-- sparks out of a box after a wrong connection
function Power.spark(pos: Vector3)
	Kit.sound("electric_spark", pos, { Volume = 0.7, PlaybackSpeed = rng:NextNumber(0.9, 1.15), RollOffMaxDistance = 60 })
	local part = Instance.new("Part")
	part.Name = "Spark"
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Position = pos
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 222, 150))
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.2, 0.5)
	e.Speed = NumberRange.new(6, 13)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -32, 0)
	e.Rate = 0
	e.Parent = part
	part.Parent = Kit.runtime
	e:Emit(18)
	game:GetService("Debris"):AddItem(part, 1.5)
end

-- red and green lamps on a box ("fault" | "ok" | "off")
function Power.lamps(box: Instance?, state: string)
	if not box then
		return
	end
	for _, d in box:GetDescendants() do
		if d:IsA("BasePart") then
			if string.find(d.Name, "LampFault") then
				d.Transparency = state == "fault" and 0 or 1
			elseif string.find(d.Name, "LampOK") or string.find(d.Name, "LampRun") then
				d.Transparency = state == "ok" and 0 or 1
			end
		end
	end
end

function Power.emergencyLights(on: boolean)
	for _, d in Kit.root.Rooms:GetDescendants() do
		if d.Name == "EmergencyLamp" and d:IsA("BasePart") then
			d.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
			d.Color = on and Color3.fromRGB(255, 70, 50) or Color3.fromRGB(70, 20, 16)
			local l = d:FindFirstChildOfClass("PointLight")
			if l then
				l.Enabled = on
			end
		end
	end
end

-- ---------------------------------------------------------------- pumps and CCTV (read by PumpStation and CCTVClient)
function Power.setPumps(on: boolean)
	workspace:SetAttribute("J_PumpsOff", not on or nil)
end
function Power.setCCTV(on: boolean)
	workspace:SetAttribute("J_CCTVOff", not on or nil)
end

function Power.reset()
	for area, r in reasons do
		if next(r) then
			table.clear(r)
			release(area)
		end
	end
	for id, p in posts do
		Power.post(id, true)
		Power.swing(p.door, false, 0.1)
	end
	for _, b in Kit.root.Electrical:GetChildren() do
		Power.lamps(b, "ok")
		for _, d in b:GetChildren() do
			if d:IsA("Model") and d:GetAttribute("ClosedCF") then
				Power.swing(d, false, 0.1)
			end
		end
	end
	Power.emergencyLights(false)
	Power.setPumps(true)
	Power.setCCTV(true)
end

function Power.init()
	build()
	buildPosts()
	local n = 0
	for _, l in members do
		n += #l
	end
	print(string.format("[J] guard power grid: %d held properties, 6 perimeter lights", n))
end

return Power
