-- HATINGGABI - interaction system (ServerScriptService.InteractionSystems.Interactions)
-- Every Model in Workspace with an "Interact" attribute gets a ProximityPrompt and a handler.
-- Other server systems talk to this script through ServerStorage.HG_Signal (BindableEvent):
--   Fire("RadioMessage", textOrNil, perPlayerTemplateOrNil)   Fire("RestroomKnock", true/false)
--   Fire("TaskProgress", taskId, key)                          (sent by this script to ShiftManager)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Util = require(Modules.Util)
local Lines = require(Modules.HorrorLines)
local Remotes = ReplicatedStorage:WaitForChild("RemoteEvents")
local SubtitleRE = Remotes:WaitForChild("Subtitle")
local CCTVRE = Remotes:WaitForChild("CCTVState")

local signal = ServerStorage:FindFirstChild("HG_Signal") or Instance.new("BindableEvent")
signal.Name = "HG_Signal"
signal.Parent = ServerStorage

local function say(player: Player?, text: string, duration: number?)
	if player then
		SubtitleRE:FireClient(player, text, duration or 5)
	else
		SubtitleRE:FireAllClients(text, duration or 5)
	end
end

local function sayNear(position: Vector3, radius: number, text: string, duration: number?)
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - position).Magnitude <= radius then
			say(p, text, duration)
		end
	end
end

local function mainPart(m: Model): BasePart?
	local p = m:FindFirstChild(m.Name)
	if p and p:IsA("BasePart") then
		return p
	end
	return m:FindFirstChildWhichIsA("BasePart", true)
end

local function makePrompt(m: Model, action: string, object: string, hold: number?): ProximityPrompt?
	local p = mainPart(m)
	if not p then
		return nil
	end
	local cf, _ = m:GetBoundingBox()
	local att = Instance.new("Attachment")
	att.Name = "PromptAttachment"
	att.Parent = p -- parent first: WorldPosition is only meaningful once attached to a part
	att.WorldPosition = cf.Position
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = hold or 0
	pp.MaxActivationDistance = Config.INTERACT_DISTANCE
	pp.RequiresLineOfSight = false
	pp.Style = Enum.ProximityPromptStyle.Custom
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.Parent = att
	return pp
end

local function soundOn(m: Model, soundName: string, props: { [string]: any }?): Sound?
	local p = mainPart(m)
	if not p then
		return nil
	end
	local s = p:FindFirstChild(soundName) :: Sound?
	if not s then
		s = Util.makeSound(soundName, p, props)
	end
	return s
end

-- ======================================================================================
-- Handlers
-- ======================================================================================

local handlers = {}
local restroomKnocking = false

function handlers.Door(m: Model)
	local isRestroom = m:GetAttribute("Restroom") == true
	local pp = makePrompt(m, "Buksan [Open]", isRestroom and "Pinto ng CR" or "Pinto")
	if not pp then
		return
	end
	local closedCF = m:GetPivot()
	local angle = math.rad(m:GetAttribute("OpenAngle") or 95)
	local openCF = closedCF * CFrame.Angles(0, angle, 0)
	local alpha = Instance.new("NumberValue")
	alpha.Changed:Connect(function(a)
		m:PivotTo(closedCF:Lerp(openCF, a))
	end)
	local open = false
	local busy = false
	local autoCloseToken = 0
	local function setOpen(v: boolean)
		open = v
		busy = true
		pp.ActionText = open and "Isara [Close]" or "Buksan [Open]"
		local t = TweenService:Create(alpha, TweenInfo.new(open and 0.9 or 0.7, Enum.EasingStyle.Sine), { Value = open and 1 or 0 })
		t:Play()
		local snd = m:GetAttribute("DoorSound")
		if snd then
			if snd == "door_chime" and not open then
				Util.playAt("door_glass_shut", m:GetPivot().Position, { Volume = 0.7 })
			else
				Util.playAt(snd, m:GetPivot().Position, { Volume = 0.8 })
			end
		end
		t.Completed:Wait()
		busy = false
	end
	pp.Triggered:Connect(function(player)
		if busy then
			return
		end
		if isRestroom and m:GetAttribute("Locked") then
			Util.playAt("knock", m:GetPivot().Position, { Volume = 0.4, PlaybackSpeed = 1.6 })
			say(player, "Naka-lock... mula sa loob. [Locked... from the inside.]", 4)
			return
		end
		setOpen(not open)
		if open and isRestroom then
			signal:Fire("TaskProgress", "restroom", "door")
			if restroomKnocking then
				signal:Fire("RestroomKnock", false)
				task.delay(1.0, function()
					say(player, Lines.Thoughts.RestroomEmpty, 4)
				end)
			end
		end
		if open and not isRestroom then
			autoCloseToken += 1
			local my = autoCloseToken
			task.delay(6, function()
				if open and my == autoCloseToken and not busy then
					setOpen(false)
				end
			end)
		end
	end)
end

local pumpChecked: { [number]: boolean } = {}
function handlers.Pump(m: Model)
	local pp = makePrompt(m, "Suriin [Inspect]", "Bomba " .. tostring(m:GetAttribute("PumpIndex")))
	if not pp then
		return
	end
	pp.Triggered:Connect(function(player)
		local i = m:GetAttribute("PumpIndex") or 1
		say(player, Lines.Inspect.Pump[i] or Lines.Inspect.Pump[1], 5)
		if not pumpChecked[i] then
			pumpChecked[i] = true
			signal:Fire("TaskProgress", "pumps", "pump" .. i)
		end
	end)
end

-- Radio ------------------------------------------------------------------------------
local radioModel: Model? = nil
local radioOn = false
local radioIndex = 0
local radioLoopToken = 0

local function radioSet(on: boolean)
	local m = radioModel
	if not m then
		return
	end
	radioOn = on
	m:SetAttribute("On", on)
	local static = soundOn(m, "radio_static_loop", { Looped = true, Volume = 0.35, RollOffMaxDistance = 45 })
	if static then
		if on then
			static:Play()
		else
			static:Stop()
		end
	end
	radioLoopToken += 1
	local my = radioLoopToken
	if on then
		task.spawn(function()
			while radioOn and my == radioLoopToken do
				task.wait(math.random(18, 34))
				if not radioOn or my ~= radioLoopToken then
					break
				end
				radioIndex = radioIndex % #Lines.Radio + 1
				local voice = soundOn(m, "radio_voice", { Volume = 0.55, RollOffMaxDistance = 50 })
				if voice then
					voice:Play()
				end
				sayNear(m:GetPivot().Position, 45, "📻 " .. Lines.Radio[radioIndex], 7)
			end
		end)
	end
end

local function radioMessage(template: string)
	local m = radioModel
	if not m then
		return
	end
	if not radioOn then
		radioSet(true)
	end
	local voice = soundOn(m, "radio_voice", { Volume = 0.7, RollOffMaxDistance = 60 })
	if voice then
		voice.PlaybackSpeed = 0.85
		voice:Play()
	end
	for _, p in Players:GetPlayers() do
		say(p, "📻 " .. string.gsub(template, "{NAME}", p.DisplayName), 8)
	end
end

function handlers.Radio(m: Model)
	radioModel = m
	local pp = makePrompt(m, "Buksan [Turn on]", "Radyo")
	if not pp then
		return
	end
	pp.Triggered:Connect(function(_player)
		radioSet(not radioOn)
		pp.ActionText = radioOn and "Patayin [Turn off]" or "Buksan [Turn on]"
		Util.playAt("switch_click", m:GetPivot().Position, { Volume = 0.6 })
		if radioOn then
			signal:Fire("TaskProgress", "radio", "radio")
		end
	end)
	m:GetAttributeChangedSignal("On"):Connect(function()
		pp.ActionText = m:GetAttribute("On") and "Patayin [Turn off]" or "Buksan [Turn on]"
	end)
end

function handlers.Bell(m: Model)
	local pp = makePrompt(m, "Pindutin [Ring]", "Bell")
	if not pp then
		return
	end
	pp.MaxActivationDistance = 6
	local last = 0
	pp.Triggered:Connect(function()
		if os.clock() - last < 0.6 then
			return
		end
		last = os.clock()
		Util.playAt("cashier_bell", m:GetPivot().Position, { Volume = 0.8 })
		signal:Fire("BellRung")
	end)
end

function handlers.CCTV(m: Model)
	local pp = makePrompt(m, "Tingnan [View]", "CCTV")
	if not pp then
		return
	end
	pp.Triggered:Connect(function(player)
		CCTVRE:FireClient(player, true)
		signal:Fire("TaskProgress", "cctv", "cctv")
	end)
end

function handlers.LightSwitch(m: Model)
	local pp = makePrompt(m, "Patayin ang ilaw [Lights off]", "Switch")
	if not pp then
		return
	end
	local toggle = m:FindFirstChild(m.Name .. "_Toggle") :: BasePart?
	local on = true
	workspace:SetAttribute("StoreLightsOn", true)
	pp.Triggered:Connect(function()
		on = not on
		workspace:SetAttribute("StoreLightsOn", on)
		pp.ActionText = on and "Patayin ang ilaw [Lights off]" or "Buksan ang ilaw [Lights on]"
		Util.playAt("switch_click", m:GetPivot().Position, { Volume = 0.8 })
		for _, l in CollectionService:GetTagged("HG_StoreLight") do
			(l :: Light).Enabled = on
		end
		for _, p in CollectionService:GetTagged("HG_StoreLightPart") do
			local bp = p :: BasePart
			bp.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
			bp.Color = on and Color3.fromRGB(210, 225, 235) or Color3.fromRGB(90, 95, 95)
		end
		if toggle then
			toggle.CFrame = toggle.CFrame * CFrame.Angles(math.rad(on and -25 or 25), 0, 0)
		end
	end)
end

function handlers.TV(m: Model)
	local pp = makePrompt(m, "Buksan [Turn on]", "TV")
	if not pp then
		return
	end
	local function apply()
		local on = m:GetAttribute("On") == true
		pp.ActionText = on and "Patayin [Turn off]" or "Buksan [Turn on]"
		local s = soundOn(m, "tv_static_loop", { Looped = true, Volume = 0.25, RollOffMaxDistance = 35 })
		if s then
			if on then
				s:Play()
			else
				s:Stop()
			end
		end
	end
	m:GetAttributeChangedSignal("On"):Connect(apply)
	pp.Triggered:Connect(function()
		m:SetAttribute("On", not m:GetAttribute("On"))
		m:SetAttribute("Message", nil)
		Util.playAt("switch_click", m:GetPivot().Position, { Volume = 0.6 })
	end)
	apply()
end

function handlers.SantoNino(m: Model)
	local pp = makePrompt(m, "Tingnan [Look]", "Santo Niño")
	if not pp then
		return
	end
	pp.Triggered:Connect(function(player)
		say(player, m:GetAttribute("Turned") and Lines.Inspect.SantoNinoTurned or Lines.Inspect.SantoNino, 5)
	end)
end

function handlers.Tricycle(m: Model)
	local pp = makePrompt(m, "Suriin [Inspect]", "Tricycle")
	if not pp then
		return
	end
	pp.Triggered:Connect(function(player)
		say(player, m:GetAttribute("LightsOn") and Lines.Inspect.TricycleOn or Lines.Inspect.Tricycle, 5)
	end)
end

function handlers.Read(m: Model)
	local key = m:GetAttribute("Line")
	local pp = makePrompt(m, "Basahin [Read]", "")
	if not pp then
		return
	end
	pp.Triggered:Connect(function(player)
		say(player, Lines.Inspect[key] or "...", 6)
	end)
end

-- ======================================================================================
-- Signals from other systems
-- ======================================================================================

signal.Event:Connect(function(kind: string, a: any, b: any)
	if kind == "RadioMessage" then
		radioMessage(a or Lines.Radio[1])
	elseif kind == "RadioOff" then
		radioSet(false)
	elseif kind == "RestroomKnock" then
		restroomKnocking = a == true
	end
end)

-- Wall fan: E toggles it; the client spins the blades and sweeps the head.
function handlers.WallFan(m: Model)
	local pp = makePrompt(m, "Buksan [Turn on]", "Bentilador")
	if not pp then
		return
	end
	local function apply(on: boolean)
		m:SetAttribute("On", on)
		pp.ActionText = on and "Patayin [Turn off]" or "Buksan [Turn on]"
		local hum = soundOn(m, "fridge_hum_loop", { Looped = true, Volume = 0.22, PlaybackSpeed = 1.55, RollOffMaxDistance = 30 })
		if hum then
			if on then
				hum:Play()
			else
				hum:Stop()
			end
		end
	end
	apply(m:GetAttribute("On") == true)
	pp.Triggered:Connect(function(_player)
		apply(not (m:GetAttribute("On") == true))
		Util.playAt("switch_click", m:GetPivot().Position, { Volume = 0.6 })
	end)
end

-- ======================================================================================
-- Bind everything (and anything streamed/added later)
-- ======================================================================================

local bound: { [Instance]: boolean } = {}
local function tryBind(m: Instance)
	if bound[m] or not m:IsA("Model") then
		return
	end
	local kind = m:GetAttribute("Interact")
	if kind and handlers[kind] then
		bound[m] = true
		handlers[kind](m)
	end
end

for _, d in workspace:GetDescendants() do
	tryBind(d)
end
workspace.DescendantAdded:Connect(tryBind)
print("[HG] Interactions ready")
