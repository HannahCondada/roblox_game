-- JATOT - one fuel pump: state, display, nozzles, hose, and the Pumper's service sequence
-- (ServerScriptService.ForecourtSystems.PumpStation)
--
-- Every pump in Workspace.FuelPumps tagged "J_FuelPump" (built by HG_Tools.ForecourtBuilder) gets one object.
-- The server owns all state; clients only read attributes and the remote below.
--
-- Pump states (model attribute "PumpState", FuelTypes.State):
--   Available -> CustomerApproaching -> Occupied -> AwaitingPumper -> Fueling -> ServiceCompleted -> Releasing -> Available
-- Pumper stages (model attribute "PumpStage"), only one operator per pump, one pump per operator:
--   none -> choosing (fuel panel) -> grabbing -> holding (nozzle in hand) -> inserting -> pumping (nozzle in tank)
--   -> removing -> returning (nozzle in hand) -> none (hung up)
--   (If the operator drops out mid-fill the stage stays "pumping" with no operator; any Pumper can take over at
--   the tank. The old "full" stage is kept only for safety; the fill never enters it now.)
--
-- Manual pumping (R2): while the nozzle is in the tank, fuel only flows while the operator HOLDS the squeeze
-- action (client "hold" true/false) and stands at the tank. The server times the flow. The tank has a
-- capacity; past it, fuel spills. Removing the nozzle ends the fill and grades it (see grade()).
--
-- Remote ReplicatedStorage.RemoteEvents.Fuel
--   server -> client  "choose" {pump}  |  "wrong" {pump, chosen}  |  "close" {pump}  |  "result" {gradeResult}
--                     "left" {pump, fuel, price, requestedPesos, requestedLitres, full, bike}  (R3: the customer gave
--                     up waiting at this pump; the Pumper's client prints a torn "UMALIS" slip)
--   client -> server  "select", pumpIndex, fuelId  |  "cancel", pumpIndex  |  "hold", pumpIndex, bool
--
-- Pump model attributes while a customer is at it (for the HUD):
--   ReqFuel, ReqPesos (0 = full tank), ReqFull, ReqLitres, TankCap, TankStart, BikeKind,
--   FuelLitres, FuelPesos, TankLevel, Spilled, Flow (0..1), FuelProgress (dispensed / requested),
--   CustomerPatience (0..1, set by CustomerDirector), LastGrade
-- From the moment the bike parks until it leaves (R3 waiting tickets and HUD):
--   WaitFuel, WaitPesos (0 = full tank), WaitFull, WaitBike, CustomerMood ("calm" | "annoyed" | "angry"),
--   CustomerLine (the last thing the rider said), CustomerLineAt (workspace:GetServerTimeNow() when said)
--
-- Customer objects (CustomerDirector / RiderCustomer) give the pump:
--   customer.request = { fuel = "Premium", amount = 150 | nil, full = bool }, customer.tank = { kind, capacity, level },
--   customer.cap (Attachment at the tank cap), customer:serviceEvent(kind, data)
--   kinds: "wrongFuel", "fueling", "overfill", "overflow", "spill" {on, litres}, "graded" {result}, "removed", "hungUp"
--
-- Horror hooks: ServerStorage.J_Forecourt (BindableEvent) fires (kind, data) for every step.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local FuelTypes = require(Modules.FuelTypes)
local Util = require(Modules.Util)
local Remotes = require(Modules.Remotes)
local Run = require(ServerStorage:WaitForChild("J_Lib"):WaitForChild("Run"))

local S = FuelTypes.State

local CFG = {
	PROMPT_DISTANCE = 6,
	CHOOSE_TIMEOUT = 25, -- seconds the fuel panel stays open
	REACH_TIME = 0.42, -- arm reach before the nozzle moves
	HOSE_MAX = 15, -- studs from the pump before the hose pulls the nozzle back
	HOLD_DISTANCE = 4.5, -- the Pumper keeps a hand on the nozzle while this close to the tank
	FLOW_LPS = 0.32, -- litres per second at a full squeeze (about 5 s for ₱100 of Unleaded)
	FLOW_RAMP = 0.35, -- seconds from a fresh squeeze to full flow; releasing stops at once
	TOLERANCE = 0.02, -- ±2 % of the request counts as perfect
	TIP = { 5, 20 }, -- pesos, for a perfect fill
	RELEASE_DELAY = 1.2,
}

local rng = Random.new()

local function round2(x: number): number
	return math.floor(x * 100 + 0.5) / 100
end

local PumpStation = {}
PumpStation.__index = PumpStation
PumpStation.CFG = CFG
PumpStation.all = {} :: { [number]: any }

-- ---------------------------------------------------------------- shared plumbing
local events = ServerStorage:FindFirstChild("J_Forecourt") :: BindableEvent?
if not events then
	local e = Instance.new("BindableEvent")
	e.Name = "J_Forecourt"
	e.Parent = ServerStorage
	events = e
end
PumpStation.events = events :: BindableEvent

local remoteFolder = ReplicatedStorage:WaitForChild("RemoteEvents")
local FuelRE = remoteFolder:FindFirstChild(FuelTypes.REMOTE) :: RemoteEvent?
if not FuelRE then
	local r = Instance.new("RemoteEvent")
	r.Name = FuelTypes.REMOTE
	r.Parent = remoteFolder
	FuelRE = r
end
local Fuel = FuelRE :: RemoteEvent

local operatorOf: { [Player]: any } = {}

local function fire(kind: string, data: any)
	(events :: BindableEvent):Fire(kind, data)
end

local function notice(p: Player?, text: string, dur: number?)
	if p and p.Parent then
		pcall(function()
			Remotes.get("Notice"):FireClient(p, text, dur or 4)
		end)
	end
end

function PumpStation.isPumper(p: Player): boolean
	return Run.roleOf(p) == FuelTypes.PUMPER_ROLE
end

local function rootOf(p: Player): BasePart?
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return nil
	end
	return c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- ---------------------------------------------------------------- arm IK (replicates to every client)
local function armIK(p: Player, create: boolean): IKControl?
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return nil
	end
	local ik = hum:FindFirstChild("J_PumpIK") :: IKControl?
	if ik or not create then
		return ik
	end
	local upper = char:FindFirstChild("RightUpperArm")
	local hand = char:FindFirstChild("RightHand")
	local effector: Instance? = nil
	if upper and hand then
		effector = hand:FindFirstChild("RightGripAttachment") or hand
	else
		upper = char:FindFirstChild("Right Arm") -- R6
		effector = upper and (upper:FindFirstChild("RightGripAttachment") or upper)
	end
	if not upper or not effector then
		return nil
	end
	local new = Instance.new("IKControl")
	new.Name = "J_PumpIK"
	new.Type = Enum.IKControlType.Position
	new.ChainRoot = upper
	new.EndEffector = effector
	new.SmoothTime = 0.12
	new.Weight = 0
	new.Parent = hum
	return new
end

local function setIK(p: Player?, target: Instance?, weight: number)
	if not p then
		return
	end
	local ik = armIK(p, weight > 0)
	if not ik then
		return
	end
	if target then
		ik.Target = target
	end
	ik.Weight = weight
end

-- ---------------------------------------------------------------- nozzle moves
local function handOf(p: Player): (BasePart?, CFrame)
	local c = p.Character
	if not c then
		return nil, CFrame.new()
	end
	local hand = c:FindFirstChild("RightHand") :: BasePart?
	if hand then
		return hand, CFrame.new(0, -0.32, -0.12)
	end
	local arm = c:FindFirstChild("Right Arm") :: BasePart?
	return arm, CFrame.new(0, -1.15, -0.2)
end

local function clearWeld(n: any)
	local w = n.handle:FindFirstChild("J_NozzleWeld")
	if w then
		w:Destroy()
	end
end

local function nozzleTo(n: any, cf: CFrame)
	clearWeld(n)
	n.handle.Anchored = true
	n.handle.CFrame = cf
end

local function nozzleToHand(n: any, p: Player): boolean
	local hand, offset = handOf(p)
	if not hand then
		return false
	end
	clearWeld(n)
	n.handle.CFrame = hand.CFrame * offset
	local w = Instance.new("Weld")
	w.Name = "J_NozzleWeld"
	w.Part0 = hand
	w.Part1 = n.handle
	w.C0 = offset
	w.Parent = n.handle
	n.handle.Anchored = false
	return true
end

-- ---------------------------------------------------------------- construction
local function prompt(parent: Instance, name: string): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.Name = name
	pp.Style = Enum.ProximityPromptStyle.Custom -- drawn by StarterGui.InteractionUI
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.RequiresLineOfSight = false
	pp.MaxActivationDistance = CFG.PROMPT_DISTANCE
	pp.Enabled = false -- PumpClient enables it locally for the Pumper (attributes J_Show + OperatorId)
	pp:SetAttribute("J_Show", false)
	pp:SetAttribute("OperatorId", 0)
	pp:AddTag("J_PumpPrompt")
	pp.Parent = parent
	return pp
end

function PumpStation.bind(model: Model)
	local index = model:GetAttribute("PumpIndex") :: number
	if not index or PumpStation.all[index] then
		return PumpStation.all[index]
	end
	local body = model:WaitForChild("Body") :: BasePart
	local screen = model:FindFirstChild("Screen")
	local display = screen and screen:FindFirstChild("Display")
	local self = setmetatable({}, PumpStation)
	self.model = model
	self.index = index
	self.body = body
	self.parkCF = model:GetAttribute("J_ParkCF") :: CFrame
	self.lamp = model:FindFirstChild("StatusLamp") :: BasePart?
	self.light = self.lamp and self.lamp:FindFirstChildOfClass("PointLight")
	self.labels = display and {
		title = display:FindFirstChild("Title"),
		state = display:FindFirstChild("State"),
		main = display:FindFirstChild("Main"),
		meter = display:FindFirstChild("Meter"),
		peso = display:FindFirstChild("Peso"), -- R6 two-window face (ForecourtRetrofit); absent on the plain screen
		litre = display:FindFirstChild("Litre"),
	} or {}
	self.nozzles = {}
	for _, fuel in FuelTypes.list do
		local nm = model:FindFirstChild("Nozzle_" .. fuel) :: Model?
		local handle = nm and nm.PrimaryPart
		if nm and handle then
			local squeeze = handle:FindFirstChild("Squeeze") :: Attachment?
			if not squeeze then
				local a = Instance.new("Attachment")
				a.Name = "Squeeze"
				local grip = handle:FindFirstChild("Grip") :: Attachment?
				a.Position = grip and grip.Position or Vector3.zero
				a.Parent = handle
				squeeze = a
			end
			self.nozzles[fuel] = {
				fuel = fuel,
				model = nm,
				handle = handle,
				grip = handle:FindFirstChild("Grip"),
				squeeze = squeeze,
				squeezeBase = (squeeze :: Attachment).Position,
				holsterCF = nm:GetAttribute("J_HolsterCF") :: CFrame or handle.CFrame,
				out = body:FindFirstChild("HoseOut_" .. fuel),
			}
		end
	end
	local anchor = body:FindFirstChild("PromptAnchor") or body
	self.prompt = prompt(anchor, "ServicePrompt")
	self.prompt.Triggered:Connect(function(p)
		self:onPumpPrompt(p)
	end)
	self.tankPrompt = nil :: ProximityPrompt?
	self.state = S.Available
	self.stage = "none"
	self.customer = nil
	self.operator = nil :: Player?
	self.selected = nil :: string?
	self.token = 0 -- bumps on every hard reset; long loops stop when it changes
	self.pesos = 0
	self.litres = 0
	PumpStation.all[index] = self
	self:resetNozzles()
	self:refresh()
	return self
end

-- ---------------------------------------------------------------- state + visuals
function PumpStation:setState(st: string)
	if self.state == st then
		return
	end
	self.state = st
	self.model:SetAttribute("PumpState", st)
	fire("PumpState", { pump = self.index, state = st })
	self:refresh()
end

function PumpStation:setStage(stage: string)
	self.stage = stage
	self.model:SetAttribute("PumpStage", stage)
	self:refresh()
end

local function requestText(customer: any): string
	local r = customer and customer.request
	if not r then
		return "—"
	end
	if r.full or not r.amount then
		return FuelTypes.label(r.fuel) .. "  FULL TANK"
	end
	return string.format("%s  ₱%d", FuelTypes.label(r.fuel), r.amount)
end

function PumpStation:refresh()
	local st = self.state
	local color = FuelTypes.StateColor[st] or Color3.new(1, 1, 1)
	if self.lamp then
		self.lamp.Color = color
	end
	if self.light then
		self.light.Color = color
	end
	local L = self.labels
	if L.state then
		L.state.Text = FuelTypes.StateLabel[st] or st
		L.state.TextColor3 = color
	end
	if L.main then
		local text, tc = "BAKANTE", Color3.fromRGB(150, 160, 150)
		if st == S.Approaching then
			text = "PARATING NA..."
		elseif st == S.Occupied or st == S.Awaiting then
			text = "ORDER: " .. requestText(self.customer)
			local d = self.customer and FuelTypes.get(self.customer.request.fuel)
			tc = d and d.color or Color3.fromRGB(235, 235, 225)
			if self.stage == "holding" or self.stage == "grabbing" then
				text = FuelTypes.label(self.selected) .. " · ISAKSAK [INSERT]"
			end
		elseif st == S.Fueling then
			text = FuelTypes.label(self.selected)
			local d = FuelTypes.get(self.selected)
			tc = d and d.color or tc
		elseif st == S.Completed then
			text = "SALAMAT PO! · DONE"
			tc = FuelTypes.StateColor.ServiceCompleted
		elseif st == S.Releasing then
			text = "—"
		end
		L.main.Text = text
		L.main.TextColor3 = tc
	end
	if L.meter then
		L.meter.Text = string.format("₱ %.2f    %.3f L", self.pesos, self.litres)
	end
	if L.peso then
		L.peso.Text = string.format("%.2f", self.pesos)
	end
	if L.litre then
		L.litre.Text = string.format("%.3f", self.litres)
	end
	self:refreshPrompts()
end

function PumpStation:refreshPrompts()
	local opId = self.operator and self.operator.UserId or 0
	local pp = self.prompt
	local stage = self.stage
	if stage == "none" and self.state == S.Awaiting then
		pp.ActionText = "Serbisyuhan [Serve]"
		pp.ObjectText = string.format("Pump %d · %s", self.index, requestText(self.customer))
		pp.HoldDuration = 0
		pp:SetAttribute("J_Show", true)
	elseif stage == "holding" or stage == "returning" then
		pp.ActionText = "Ibalik ang nozzle [Hang up]"
		pp.ObjectText = string.format("Pump %d · %s", self.index, FuelTypes.label(self.selected))
		pp.HoldDuration = 0.25
		pp:SetAttribute("J_Show", true)
	else
		pp:SetAttribute("J_Show", false)
	end
	pp:SetAttribute("OperatorId", opId)
	local tp = self.tankPrompt
	if tp then
		if stage == "holding" then
			tp.ActionText = "Isaksak ang nozzle [Insert nozzle]"
			tp.ObjectText = "Tangke · " .. FuelTypes.label(self.selected)
			tp.HoldDuration = 0.3
			tp:SetAttribute("J_Show", true)
		elseif stage == "pumping" and self.operator then
			tp.ActionText = "Tapos na · tanggalin [Done · remove nozzle]"
			tp.ObjectText = "Tangke · " .. FuelTypes.label(self.selected)
			tp.HoldDuration = 0.35
			tp:SetAttribute("J_Show", true)
		elseif stage == "pumping" then
			tp.ActionText = "Ituloy ang karga [Take over]"
			tp.ObjectText = "Tangke · " .. FuelTypes.label(self.selected)
			tp.HoldDuration = 0.3
			tp:SetAttribute("J_Show", true)
		elseif stage == "full" then
			tp.ActionText = "Tanggalin ang nozzle [Remove nozzle]"
			tp.ObjectText = "Tangke · puno na [full]"
			tp.HoldDuration = 0.3
			tp:SetAttribute("J_Show", true)
		else
			tp:SetAttribute("J_Show", false)
		end
		tp:SetAttribute("OperatorId", opId)
	end
	self.model:SetAttribute("OperatorId", opId)
end

-- ---------------------------------------------------------------- customers (called by CustomerDirector)
function PumpStation:isAvailable(): boolean
	return self.state == S.Available and self.customer == nil
end

function PumpStation:reserve(customer: any): boolean
	if not self:isAvailable() then
		return false
	end
	self.customer = customer
	self.pesos, self.litres = 0, 0
	self.fill = nil
	self.model:SetAttribute("LastGrade", nil)
	self:setState(S.Approaching)
	return true
end

-- the bike has stopped beside the pump: the customer now waits for the Pumper
function PumpStation:customerParked(customer: any)
	if self.customer ~= customer then
		return
	end
	self:setState(S.Occupied)
	local m = self.model
	local req = customer.request or {}
	m:SetAttribute("WaitFuel", req.fuel)
	m:SetAttribute("WaitPesos", req.amount or 0)
	m:SetAttribute("WaitFull", req.full == true)
	m:SetAttribute("WaitBike", customer.tank and customer.tank.kind or nil)
	m:SetAttribute("CustomerMood", customer.mood or "calm")
	if customer.cap then
		local tp = prompt(customer.cap, "TankPrompt")
		tp.MaxActivationDistance = 5.5
		tp.Triggered:Connect(function(p)
			self:onTankPrompt(p)
		end)
		self.tankPrompt = tp
	end
	task.delay(0.6, function()
		if self.customer == customer and self.state == S.Occupied then
			self:setState(S.Awaiting)
			fire("RequestShown", { pump = self.index, request = customer.request, customerId = customer and customer.id })
		end
	end)
end

local WAIT_ATTRS = {
	"CustomerPatience", "WaitFuel", "WaitPesos", "WaitFull", "WaitBike", "CustomerMood", "CustomerLine", "CustomerLineAt",
}

-- the customer gave up waiting here (R3). The Pumper's client prints a torn "UMALIS" slip.
function PumpStation:customerLeftImpatient(customer: any)
	if self.customer ~= customer then
		return
	end
	local req = customer.request or {}
	local def = req.fuel and FuelTypes.get(req.fuel)
	local price = def and def.price or 0
	local data = {
		pump = self.index,
		fuel = req.fuel,
		price = price,
		requestedPesos = req.amount or 0,
		requestedLitres = (price > 0 and req.amount) and round2(req.amount / price) or 0,
		full = req.full == true,
		bike = customer.tank and customer.tank.kind or "Motor",
	}
	local p = self.operator or Run.playerFor(FuelTypes.PUMPER_ROLE)
	if p and p.Parent then
		Fuel:FireClient(p, "left", data)
	end
	fire("CustomerImpatient", data)
end

-- the customer drove off (served, impatient, or removed)
function PumpStation:customerGone(customer: any)
	if self.customer ~= customer then
		return
	end
	self.customer = nil
	if self.fill then
		self.fill.holding = false
	end
	self:clearHud()
	for _, a in WAIT_ATTRS do
		self.model:SetAttribute(a, nil)
	end
	if self.tankPrompt then
		self.tankPrompt:Destroy()
		self.tankPrompt = nil
	end
	local stage = self.stage
	if stage == "choosing" then
		self:closeChooser()
		self:releaseOperator()
		self:setStage("none")
	elseif stage == "grabbing" or stage == "inserting" or stage == "pumping" or stage == "full" or stage == "removing" then
		-- the nozzle can't stay in a tank that left
		setIK(self.operator, nil, 0)
		self:resetNozzles()
		self:releaseOperator()
		self:setStage("none")
	end
	-- "holding" / "returning": the nozzle is still in the Pumper's hand; the pump frees itself once it is hung up
	self:tryFree()
end

function PumpStation:tryFree()
	if self.customer ~= nil or self.stage ~= "none" then
		if self.customer == nil then
			self:setState(S.Releasing)
		end
		return
	end
	self:setState(S.Releasing)
	local my = self.token
	task.delay(CFG.RELEASE_DELAY, function()
		if self.token == my and self.customer == nil and self.stage == "none" and self.state == S.Releasing then
			self.pesos, self.litres = 0, 0
			self:setState(S.Available)
			fire("PumpFree", { pump = self.index })
		end
	end)
end

-- ---------------------------------------------------------------- operator
function PumpStation:claim(p: Player): boolean
	if self.operator and self.operator ~= p then
		return false
	end
	local other = operatorOf[p]
	if other and other ~= self then
		return false
	end
	self.operator = p
	operatorOf[p] = self
	return true
end

function PumpStation:releaseOperator()
	local p = self.operator
	if p then
		setIK(p, nil, 0)
		if operatorOf[p] == self then
			operatorOf[p] = nil
		end
	end
	self.operator = nil
	self:refreshPrompts()
end

function PumpStation:closeChooser()
	if self.operator and self.operator.Parent then
		Fuel:FireClient(self.operator, "close", { pump = self.index })
	end
end

-- every nozzle back in its holster, hoses slack
function PumpStation:resetNozzles()
	for _, n in self.nozzles do
		nozzleTo(n, n.holsterCF)
		n.squeeze.Position = n.squeezeBase
	end
end

-- the operator left, died or lost the role: put things in a safe state
function PumpStation:dropOperator(reason: string?)
	local p = self.operator
	local stage = self.stage
	if not p then
		return
	end
	if stage == "choosing" then
		self:closeChooser()
		self:releaseOperator()
		self:setStage("none")
	elseif stage == "grabbing" or stage == "holding" or stage == "inserting" then
		local n = self.selected and self.nozzles[self.selected]
		if n then
			nozzleTo(n, n.holsterCF)
		end
		self:releaseOperator()
		self:setStage("none")
		if reason then
			notice(p, reason, 4)
		end
	elseif stage == "hanging" and not self.hangReturning then
		local n = self.selected and self.nozzles[self.selected]
		if n then
			nozzleTo(n, n.holsterCF)
		end
		self:releaseOperator()
		self:setStage("none")
	elseif stage == "returning" or stage == "removing" or stage == "hanging" then
		local n = self.selected and self.nozzles[self.selected]
		if n then
			nozzleTo(n, n.holsterCF)
		end
		self:releaseOperator()
		self:finishService(p)
		if reason then
			notice(p, reason, 4)
		end
	else
		-- pumping / full: the nozzle stays in the tank, anyone with the role can take over
		if self.fill then
			self.fill.holding = false
		end
		self:releaseOperator()
	end
	self:tryFreeIfIdle()
end

function PumpStation:tryFreeIfIdle()
	if self.customer == nil and self.stage == "none" then
		self:tryFree()
	end
end

-- ---------------------------------------------------------------- the Pumper's sequence
function PumpStation:onPumpPrompt(p: Player)
	if not PumpStation.isPumper(p) then
		notice(p, "Pumper lang ang puwede sa bomba. [Only the Pumper can work the pumps.]", 3)
		return
	end
	if not rootOf(p) then
		return
	end
	local stage = self.stage
	if stage == "none" then
		if self.state ~= S.Awaiting or not self.customer then
			return
		end
		if workspace:GetAttribute("J_PumpsOff") then -- Guard: power failure
			notice(p, "Walang kuryente ang pompa. Hintayin ang pag-ayos. [No power at the pumps. Wait for the repair.]", 4)
			return
		end
		if self.operator and self.operator ~= p then
			notice(p, "May gumagamit na ng bombang ito. [Someone is already using this pump.]", 3)
			return
		end
		if operatorOf[p] and operatorOf[p] ~= self then
			notice(p, "Tapusin mo muna ang kabilang bomba. [Finish the other pump first.]", 3)
			return
		end
		if not self:claim(p) then
			return
		end
		self:setStage("choosing")
		Fuel:FireClient(p, "choose", { pump = self.index, timeout = CFG.CHOOSE_TIMEOUT })
		fire("ServiceStarted", { pump = self.index, player = p, customerId = self.customer and self.customer.id })
		local my = self.token
		task.delay(CFG.CHOOSE_TIMEOUT, function()
			if self.token == my and self.stage == "choosing" and self.operator == p then
				self:closeChooser()
				self:releaseOperator()
				self:setStage("none")
			end
		end)
	elseif (stage == "holding" or stage == "returning") and self.operator == p then
		self:hangUp(p)
	end
end

function PumpStation:onChoose(p: Player, action: string, fuel: any)
	if self.operator ~= p or self.stage ~= "choosing" then
		return
	end
	if action == "cancel" then
		self:releaseOperator()
		self:setStage("none")
		return
	end
	if action ~= "select" or not FuelTypes.isValid(fuel) or not self.customer then
		return
	end
	local wanted = self.customer.request.fuel
	if fuel ~= wanted then
		self.customer.wrongFuel = (self.customer.wrongFuel or 0) + 1
		Fuel:FireClient(p, "wrong", { pump = self.index, chosen = fuel })
		notice(p, string.format("Hindi %s ang hiningi niya. [That's not what they asked for.]", FuelTypes.label(fuel)), 3)
		if self.customer.serviceEvent then
			self.customer:serviceEvent("wrongFuel", { chosen = fuel })
		end
		fire("WrongFuel", { pump = self.index, player = p, chosen = fuel, requested = wanted, customerId = self.customer and self.customer.id })
		return
	end
	self:closeChooser()
	self.selected = fuel
	task.spawn(self.grab, self, p, fuel)
end

-- reach for the nozzle, lift it out of the holster
function PumpStation:grab(p: Player, fuel: string)
	local n = self.nozzles[fuel]
	if not n then
		return
	end
	self:setStage("grabbing")
	setIK(p, n.grip, 1)
	task.wait(CFG.REACH_TIME)
	if self.operator ~= p or self.stage ~= "grabbing" then
		return
	end
	if not nozzleToHand(n, p) then
		self:dropOperator()
		return
	end
	Util.playAt("switch_click", n.holsterCF.Position, { Volume = 0.5, PlaybackSpeed = 0.8 })
	setIK(p, nil, 0)
	self:setStage("holding")
	fire("NozzleLifted", { pump = self.index, player = p, fuel = fuel })
	self:leash(p)
end

-- while the nozzle is in hand: the hose has a length, and the holder must still be a living Pumper
function PumpStation:leash(p: Player)
	local my = self.token
	task.spawn(function()
		while self.token == my and self.operator == p and (self.stage == "holding" or self.stage == "returning") do
			task.wait(0.25)
			if self.operator ~= p then
				break
			end
			local root = rootOf(p)
			local n = self.selected and self.nozzles[self.selected]
			if not root or not p.Parent or not PumpStation.isPumper(p) then
				self:dropOperator()
				break
			end
			if n and n.out and (root.Position - n.out.WorldPosition).Magnitude > CFG.HOSE_MAX then
				self:dropOperator("Masyadong malayo, hinila pabalik ng hose ang nozzle. [Too far: the hose pulled the nozzle back.]")
				break
			end
		end
	end)
end

function PumpStation:onTankPrompt(p: Player)
	if not PumpStation.isPumper(p) or not self.customer then
		return
	end
	if self.stage == "holding" and self.operator == p then
		task.spawn(self.insert, self, p)
	elseif self.stage == "pumping" and self.operator == p then
		task.spawn(self.remove, self, p)
	elseif self.stage == "pumping" and self.operator == nil then
		if self:claim(p) then
			notice(p, "Ikaw na ang magkakarga. Pindutin nang matagal para pumiga. [You're fuelling now. Hold to squeeze.]", 4)
			self:refreshPrompts()
		end
	elseif self.stage == "full" and (self.operator == nil or self.operator == p) then
		if not self:claim(p) then
			return
		end
		task.spawn(self.remove, self, p)
	end
end

local function tankCF(customer: any, from: Vector3): CFrame
	local cap = (customer.cap :: Attachment).WorldPosition
	local side = Vector3.new(from.X - cap.X, 0, from.Z - cap.Z)
	side = side.Magnitude > 0.01 and side.Unit or Vector3.new(1, 0, 0)
	local handlePos = cap + side * 0.55 + Vector3.new(0, 0.75, 0)
	return CFrame.lookAt(handlePos, cap) -- the spout points into the cap
end

function PumpStation:insert(p: Player)
	local customer = self.customer
	local n = self.selected and self.nozzles[self.selected]
	if not customer or not n then
		return
	end
	self:setStage("inserting")
	setIK(p, customer.cap, 1)
	task.wait(CFG.REACH_TIME * 0.8)
	if self.operator ~= p or self.stage ~= "inserting" or self.customer ~= customer then
		return
	end
	local root = rootOf(p)
	nozzleTo(n, tankCF(customer, root and root.Position or self.body.Position))
	setIK(p, n.squeeze, 1)
	Util.playAt("switch_click", n.handle.Position, { Volume = 0.6, PlaybackSpeed = 0.6 })
	self:setStage("pumping")
	self:setState(S.Fueling)
	if customer.serviceEvent then
		customer:serviceEvent("fueling", { fuel = self.selected })
	end
	fire("FuelingStarted", { pump = self.index, player = p, customerId = customer and customer.id })
	self:pump(customer, n)
end

-- ---------------------------------------------------------------- manual fuelling
local HUD_ATTRS = {
	"ReqFuel", "ReqPesos", "ReqFull", "ReqLitres", "TankCap", "TankStart", "BikeKind",
	"FuelLitres", "FuelPesos", "TankLevel", "Spilled", "Flow", "FuelProgress",
}

function PumpStation:clearHud()
	for _, a in HUD_ATTRS do
		self.model:SetAttribute(a, nil)
	end
end

-- the client says the squeeze is held (true) or let go (false)
function PumpStation:onHold(p: Player, on: boolean)
	if self.operator ~= p or self.stage ~= "pumping" or not self.fill or self.fill.graded then
		return
	end
	self.fill.holding = on
end

-- the fuelling itself: fuel flows only while the operator holds the squeeze at the tank
function PumpStation:pump(customer: any, n: any)
	local my = self.token
	local def = FuelTypes.get(self.selected) :: any
	local req = customer.request
	local tank = customer.tank or { kind = "Motor", capacity = 6, level = 1.5 }
	local space = math.max(0, tank.capacity - tank.level)
	local target = req.full and space or ((req.amount or 100) / def.price)
	local f = {
		dispensed = 0,
		spilled = 0,
		flow = 0,
		holding = false,
		graded = false,
		start = tank.level,
		cap = tank.capacity,
		target = target,
		price = def.price,
		fuel = self.selected,
		overfillSaid = false,
		overflowSaid = false,
		spilling = false,
	}
	self.fill = f
	local m = self.model
	m:SetAttribute("ReqFuel", req.fuel)
	m:SetAttribute("ReqPesos", req.amount or 0)
	m:SetAttribute("ReqFull", req.full == true)
	m:SetAttribute("ReqLitres", round2(target))
	m:SetAttribute("TankCap", tank.capacity)
	m:SetAttribute("TankStart", tank.level)
	m:SetAttribute("BikeKind", tank.kind)
	m:SetAttribute("FuelLitres", 0)
	m:SetAttribute("FuelPesos", 0)
	m:SetAttribute("TankLevel", tank.level)
	m:SetAttribute("Spilled", 0)
	m:SetAttribute("Flow", 0)
	m:SetAttribute("FuelProgress", 0)
	notice(self.operator, "Pindutin nang matagal para magkarga, bitawan para tumigil. [Hold to pump, let go to stop.]", 5)

	local hum: Sound? = Util.makeSound("electric_buzz_loop", self.body, { Looped = true, Volume = 0.28, PlaybackSpeed = 0.55, RollOffMaxDistance = 40 })
	local t = 0
	local sinceAttr = 1
	local squeezing = false
	local function stopFx()
		if hum then
			hum:Destroy()
			hum = nil
		end
		if f.spilling and customer.serviceEvent then
			f.spilling = false
			customer:serviceEvent("spill", { on = false, litres = f.spilled })
		end
	end
	while true do
		local dt = task.wait()
		if self.token ~= my or self.customer ~= customer or self.stage ~= "pumping" or f.graded then
			stopFx()
			return
		end
		t += dt
		local p = self.operator
		local root = p and rootOf(p)
		local near = root ~= nil and (root.Position - (customer.cap :: Attachment).WorldPosition).Magnitude <= CFG.HOLD_DISTANCE
		local want = f.holding and near and p ~= nil and not workspace:GetAttribute("J_PumpsOff") -- Guard: no flow without power
		if want then
			f.flow = math.min(1, f.flow + dt / CFG.FLOW_RAMP)
		else
			f.flow = 0
		end
		-- hand and sound follow the squeeze
		if want ~= squeezing then
			squeezing = want
			setIK(p, n.squeeze, near and 1 or 0)
			if hum then
				if want then
					hum:Play()
				else
					hum:Stop()
				end
			end
		end
		if f.flow > 0 then
			local before = f.dispensed
			f.dispensed += CFG.FLOW_LPS * f.flow * dt
			local inTank = f.start + f.dispensed
			f.spilled = math.max(0, inTank - f.cap)
			n.squeeze.Position = n.squeezeBase + Vector3.new(0, math.sin(t * 9) * 0.045, 0)
			-- the customer reacts once to each mistake
			if f.spilled > 0 and not f.overflowSaid then
				f.overflowSaid = true
				if customer.serviceEvent then
					customer:serviceEvent("overflow", { player = p })
				end
				fire("FuelOverflow", { pump = self.index, player = p, customerId = customer.id })
			elseif not req.full and not f.overfillSaid and before <= f.target * (1 + CFG.TOLERANCE) and f.dispensed > f.target * (1 + CFG.TOLERANCE) then
				f.overfillSaid = true
				if customer.serviceEvent then
					customer:serviceEvent("overfill", { player = p })
				end
			end
		end
		local spillingNow = f.flow > 0 and f.spilled > 0
		if spillingNow ~= f.spilling and customer.serviceEvent then
			f.spilling = spillingNow
			customer:serviceEvent("spill", { on = spillingNow, litres = f.spilled })
		end
		sinceAttr += dt
		if sinceAttr >= 0.1 then
			sinceAttr = 0
			self.pesos = f.dispensed * def.price
			self.litres = f.dispensed
			local L = self.labels
			if L.meter then
				L.meter.Text = string.format("₱ %.2f    %.3f L", self.pesos, self.litres)
			end
			if L.peso then
				L.peso.Text = string.format("%.2f", self.pesos)
			end
			if L.litre then
				L.litre.Text = string.format("%.3f", self.litres)
			end
			m:SetAttribute("FuelLitres", round2(f.dispensed * 10) / 10)
			m:SetAttribute("FuelPesos", round2(self.pesos))
			m:SetAttribute("TankLevel", round2(math.min(f.cap, f.start + f.dispensed)))
			m:SetAttribute("Spilled", round2(f.spilled))
			m:SetAttribute("Flow", round2(f.flow))
			m:SetAttribute("FuelProgress", target > 0 and f.dispensed / target or 0)
			if spillingNow and customer.serviceEvent then
				customer:serviceEvent("spill", { on = true, litres = f.spilled })
			end
		end
	end
end

-- ends the fill and works out the result and the pay. Called when the nozzle comes out.
-- grade: "perfect" (within ±2 %), "under" (kulang), "over" (sobra), "overflow" (umapaw: the tank overflowed)
function PumpStation:grade(p: Player?): any
	local f = self.fill
	local customer = self.customer
	if not f or f.graded or not customer then
		return f and f.result
	end
	f.graded = true
	f.holding = false
	f.flow = 0
	local req = customer.request
	local tol = CFG.TOLERANCE
	local space = math.max(0, f.cap - f.start)
	local intoTank = math.min(f.dispensed, space)
	local ratio = f.target > 0 and f.dispensed / f.target or 0
	local kind
	if f.spilled > 0.005 then
		kind = "overflow"
	elseif req.full then
		kind = intoTank >= f.target * (1 - tol) and "perfect" or "under"
	elseif ratio > 1 + tol then
		kind = "over"
	elseif ratio < 1 - tol then
		kind = "under"
	else
		kind = "perfect"
	end
	-- the customer pays for what went in, never more than they asked for; extra fuel is on the house
	local paid
	if req.full then
		paid = round2(intoTank * f.price)
	else
		paid = math.min(round2(math.min(f.dispensed, f.target) * f.price), req.amount or 0)
		if kind == "perfect" then
			paid = req.amount or paid -- within tolerance: they pay the round amount they asked for
		end
	end
	local tip = kind == "perfect" and rng:NextInteger(CFG.TIP[1], CFG.TIP[2]) or 0
	local deduction = 0 -- no penalties yet (kept so the slip and later rules have a place for them)
	local earned = round2(paid + tip - deduction)
	local result = {
		pump = self.index,
		customerId = customer.id,
		fuel = f.fuel,
		price = f.price,
		bike = customer.tank and customer.tank.kind or "Motor",
		tankCap = f.cap,
		tankStart = f.start,
		full = req.full == true,
		requestedPesos = req.amount or 0,
		requestedLitres = round2(f.target),
		dispensedLitres = round2(f.dispensed * 1000) / 1000,
		dispensedPesos = round2(f.dispensed * f.price),
		intoTankLitres = round2(intoTank),
		spilledLitres = round2(f.spilled),
		overLitres = req.full and 0 or round2(math.max(0, f.dispensed - f.target)),
		underLitres = round2(math.max(0, f.target - (req.full and intoTank or f.dispensed))),
		grade = kind,
		paid = paid,
		tip = tip,
		deduction = deduction,
		earned = earned,
		patience = self.model:GetAttribute("CustomerPatience"),
		mood = customer.mood or "calm",
	}
	f.result = result
	self.pesos = f.dispensed * f.price
	self.litres = f.dispensed
	self.model:SetAttribute("FuelProgress", f.target > 0 and f.dispensed / f.target or 0)
	self.model:SetAttribute("Flow", 0)
	self.model:SetAttribute("LastGrade", kind)
	if p and p.Parent then
		p:SetAttribute("J_ShiftPesos", round2((p:GetAttribute("J_ShiftPesos") or 0) + earned))
		Fuel:FireClient(p, "result", result)
		local line = ({
			perfect = "Sakto! [Spot on!]",
			under = "Kulang. [Short.]",
			over = "Sobra. [Over.]",
			overflow = "Umapaw! [It overflowed!]",
		})[kind]
		notice(p, string.format("%s  +₱%.2f%s", line, earned, tip > 0 and string.format(" (tip ₱%d)", tip) or ""), 4)
	end
	if customer.serviceEvent then
		customer:serviceEvent("graded", result)
	end
	local ev = table.clone(result)
	ev.player = p
	fire("FuelGraded", ev)
	-- older listeners (Scene 4 task, survival noise) and the previous "done" event
	fire("FuelingDone", { pump = self.index, player = p, customerId = customer.id, pesos = self.pesos })
	local hg = ServerStorage:FindFirstChild("HG_Signal")
	if hg then
		(hg :: BindableEvent):Fire("J_Pump", self.index, p)
	end
	self:setState(S.Completed)
	return result
end

function PumpStation:remove(p: Player)
	local customer = self.customer
	local n = self.selected and self.nozzles[self.selected]
	if not customer or not n then
		return
	end
	if self.fill and not self.fill.graded then
		self:grade(p)
	end
	self:setStage("removing")
	setIK(p, n.grip, 1)
	task.wait(CFG.REACH_TIME * 0.8)
	if self.operator ~= p or self.stage ~= "removing" then
		return
	end
	if not nozzleToHand(n, p) then
		self:dropOperator()
		return
	end
	setIK(p, nil, 0)
	self:setStage("returning")
	if customer.serviceEvent then
		customer:serviceEvent("removed", { player = p })
	end
	fire("NozzleRemoved", { pump = self.index, player = p, customerId = customer and customer.id })
	self:leash(p)
end

function PumpStation:hangUp(p: Player)
	local n = self.selected and self.nozzles[self.selected]
	local wasReturning = self.stage == "returning"
	if not n then
		return
	end
	local stage = self.stage
	self.hangReturning = wasReturning
	self:setStage("hanging")
	setIK(p, n.squeeze, 0)
	local hold = Instance.new("Attachment")
	hold.Name = "J_HolsterTarget"
	hold.WorldPosition = n.holsterCF.Position
	hold.Parent = self.body
	hold.WorldPosition = n.holsterCF.Position
	setIK(p, hold, 1)
	task.wait(CFG.REACH_TIME)
	hold:Destroy()
	if self.operator ~= p or self.stage ~= "hanging" then
		return
	end
	nozzleTo(n, n.holsterCF)
	Util.playAt("switch_click", n.holsterCF.Position, { Volume = 0.6, PlaybackSpeed = 0.9 })
	setIK(p, nil, 0)
	if wasReturning then
		self:releaseOperator()
		self:finishService(p)
	else
		-- hung up before fuelling: the customer is still waiting, start over
		self:releaseOperator()
		self:setStage("none")
		local _ = stage
	end
	self:tryFreeIfIdle()
end

function PumpStation:finishService(p: Player?)
	local customer = self.customer
	self.selected = nil
	self:setStage("none")
	if customer and customer.serviceEvent then
		customer:serviceEvent("hungUp", { player = p })
	end
	fire("ServiceDone", { pump = self.index, player = p, customerId = customer and customer.id })
end

-- ---------------------------------------------------------------- hard reset (run ended)
function PumpStation:hardReset()
	self.token += 1
	self:closeChooser()
	self:releaseOperator()
	if self.tankPrompt then
		self.tankPrompt:Destroy()
		self.tankPrompt = nil
	end
	self.customer = nil
	self.selected = nil
	self.pesos, self.litres = 0, 0
	self.fill = nil
	self:clearHud()
	self.model:SetAttribute("CustomerPatience", nil)
	self:resetNozzles()
	self.stage = "none"
	self.model:SetAttribute("PumpStage", "none")
	self.state = ""
	self:setState(S.Available)
end

function PumpStation.resetAll()
	for _, pump in PumpStation.all do
		pump:hardReset()
	end
end

-- ---------------------------------------------------------------- module-level wiring
local lastCall: { [Player]: number } = {}
local holdCalls: { [Player]: number } = {}
Fuel.OnServerEvent:Connect(function(p: Player, action: any, index: any, fuel: any)
	local now = os.clock()
	if action == "hold" then
		-- presses and releases come fast; allow ~25 a second
		if holdCalls[p] and now - holdCalls[p] < 0.04 then
			return
		end
		holdCalls[p] = now
		local pump = type(index) == "number" and PumpStation.all[index]
		if pump and PumpStation.isPumper(p) then
			pump:onHold(p, fuel == true)
		end
		return
	end
	if lastCall[p] and now - lastCall[p] < 0.15 then
		return
	end
	lastCall[p] = now
	if type(action) ~= "string" or type(index) ~= "number" then
		return
	end
	local pump = PumpStation.all[index]
	if pump and PumpStation.isPumper(p) then
		pump:onChoose(p, action, fuel)
	end
end)

local function dropEverywhere(p: Player, reason: string?)
	local pump = operatorOf[p]
	if pump then
		pump:dropOperator(reason)
	end
end

Players.PlayerRemoving:Connect(function(p)
	lastCall[p] = nil
	holdCalls[p] = nil
	dropEverywhere(p)
	operatorOf[p] = nil
end)

local function watchCharacter(p: Player)
	p.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		if hum then
			hum.Died:Connect(function()
				dropEverywhere(p)
			end)
		end
	end)
	p.CharacterRemoving:Connect(function()
		dropEverywhere(p)
	end)
end
Players.PlayerAdded:Connect(watchCharacter)
for _, p in Players:GetPlayers() do
	watchCharacter(p)
end

-- someone lost the Pumper role mid-service
Run.changed.Event:Connect(function()
	for p, pump in operatorOf do
		if not PumpStation.isPumper(p) then
			pump:dropOperator()
		end
	end
end)

function PumpStation.operatorOf(p: Player): any
	return operatorOf[p]
end

return PumpStation
