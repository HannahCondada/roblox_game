-- HATINGGABI - horror director (ServerScriptService.HorrorEvents.HorrorDirector)
-- Picks subtle events based on the story stage and keeps them spaced out.
-- Visual apparitions are executed per-client (HorrorClient) so they can react to where each
-- player is looking; shared physical events (knocking, tricycle lights, radio, TV) run here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Util = require(Modules.Util)
local Lines = require(Modules.HorrorLines)
local Remotes = ReplicatedStorage:WaitForChild("RemoteEvents")
local HorrorRE = Remotes:WaitForChild("Horror")
local SubtitleRE = Remotes:WaitForChild("Subtitle")
local signal = ServerStorage:WaitForChild("HG_Signal") :: BindableEvent

local rng = Random.new()
local anchors = workspace:WaitForChild("HorrorObjects"):WaitForChild("Anchors")

local function anchor(name: string): BasePart?
	return anchors:FindFirstChild(name) :: BasePart?
end

local function findModel(name: string, attr: string?): Model?
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d.Name == name and (not attr or d:GetAttribute(attr) ~= nil) then
			return d
		end
	end
	return nil
end

-- ======================================================================================
-- server-side events
-- ======================================================================================
local server = {}

function server.RestroomKnock()
	local a = anchor("RestroomKnock")
	local door = findModel("RestroomDoor")
	if not a or not door then
		return
	end
	door:SetAttribute("Locked", true)
	signal:Fire("RestroomKnock", true)
	local knocking = true
	local conn
	conn = signal.Event:Connect(function(kind, v)
		if kind == "RestroomKnock" and v == false then
			knocking = false
		end
	end)
	for i = 1, rng:NextInteger(3, 5) do
		if not knocking then
			break
		end
		Util.playAt(i >= 3 and "knock_heavy" or "knock", a.Position, { Volume = 0.9, RollOffMinDistance = 10, RollOffMaxDistance = 80 })
		if i == 1 then
			for _, p in Players:GetPlayers() do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r and (r.Position - a.Position).Magnitude < 90 then
					SubtitleRE:FireClient(p, Lines.Thoughts.Restroom, 5)
				end
			end
		end
		task.wait(rng:NextNumber(5, 9))
		if i == 2 then
			door:SetAttribute("Locked", false) -- it unlocks itself after a while...
		end
	end
	door:SetAttribute("Locked", false)
	signal:Fire("RestroomKnock", false)
	if conn then
		conn:Disconnect()
	end
end

function server.TricycleLights()
	local tri = findModel("Tricycle", "Interact")
	if not tri then
		return
	end
	tri:SetAttribute("LightsOn", true)
	for _, l in CollectionService:GetTagged("HG_TricycleLight") do
		(l :: SpotLight).Enabled = true
		local p = l.Parent :: BasePart
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(255, 220, 150)
	end
	task.wait(rng:NextNumber(60, 120))
	for _, l in CollectionService:GetTagged("HG_TricycleLight") do
		(l :: SpotLight).Enabled = false
		local p = l.Parent :: BasePart
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(80, 75, 60)
	end
	tri:SetAttribute("LightsOn", false)
end

function server.RadioMessage()
	signal:Fire("RadioMessage", Lines.Radio[rng:NextInteger(1, #Lines.Radio)])
end

function server.TVOn()
	local tv = findModel("OldTV", "Interact")
	if not tv then
		return
	end
	tv:SetAttribute("On", true)
	tv:SetAttribute("Message", Lines.TV[rng:NextInteger(1, #Lines.TV)])
	task.delay(rng:NextNumber(8, 14), function()
		tv:SetAttribute("Message", nil)
	end)
end

function server.SantoNinoTurn()
	local n = findModel("SantoNino", "Interact")
	if n and not n:GetAttribute("Turned") then
		n:SetAttribute("Turned", true)
		HorrorRE:FireAllClients("SantoNinoTurn")
	end
end

-- ======================================================================================
-- catalogue: name -> { stage, weight, cooldown, server fn or client-only }
-- ======================================================================================
local EVENTS = {
	HighwayFigure = { stage = 1, weight = 3, cooldown = 120 },
	CoconutPerson = { stage = 1, weight = 2, cooldown = 180 },
	SantoNinoTurn = { stage = 1, weight = 2, cooldown = 9999, fn = server.SantoNinoTurn },
	Footsteps = { stage = 1, weight = 2, cooldown = 150 },
	TVOn = { stage = 1, weight = 1, cooldown = 200, fn = server.TVOn },
	RadioMessage = { stage = 1, weight = 1, cooldown = 160, fn = server.RadioMessage },
	RestroomKnock = { stage = 2, weight = 3, cooldown = 200, fn = server.RestroomKnock },
	TricycleLights = { stage = 2, weight = 2, cooldown = 260, fn = server.TricycleLights },
	WindowShadow = { stage = 2, weight = 2, cooldown = 150 },
	GhostCustomer = { stage = 2, weight = 2, cooldown = 400 },
	WhiteLady = { stage = 2, weight = 1, cooldown = 300 },
	LightsSurge = { stage = 2, weight = 2, cooldown = 160 },
	ForestFigure = { stage = 2, weight = 1, cooldown = 200 },
	BehindYou = { stage = 3, weight = 2, cooldown = 180 },
}

local lastFired: { [string]: number } = {}
local lastScare = -math.huge

local function fire(name: string)
	local e = EVENTS[name]
	lastFired[name] = os.clock()
	lastScare = os.clock()
	print("[HG] horror event", name)
	if e and e.fn then
		task.spawn(e.fn)
	end
	-- clients always get told (they decide what to show for their own view)
	HorrorRE:FireAllClients(name, { seed = rng:NextInteger(1, 1e6) })
end

local function pick(stage: number): string?
	local total = 0
	local pool = {}
	for name, e in EVENTS do
		if stage >= e.stage and os.clock() - (lastFired[name] or -math.huge) > e.cooldown then
			table.insert(pool, name)
			total += e.weight
		end
	end
	if total == 0 then
		return nil
	end
	local r = rng:NextNumber(0, total)
	for _, name in pool do
		r -= EVENTS[name].weight
		if r <= 0 then
			return name
		end
	end
	return pool[#pool]
end

-- scripted beat: the radio calls your name once the night reaches stage 3
local calledName = false
workspace:GetAttributeChangedSignal("HG_Stage"):Connect(function()
	local s = workspace:GetAttribute("HG_Stage") or 0
	if s >= 3 and not calledName then
		calledName = true
		task.delay(5, function()
			for i, line in Lines.RadioName do
				signal:Fire("RadioMessage", line)
				task.wait(i == #Lines.RadioName and 0 or 12)
			end
			task.wait(2)
			fire("BehindYou")
		end)
	end
	if s >= 4 then
		signal:Fire("RadioOff")
	end
end)

-- debug hook: workspace:SetAttribute("HG_ForceEvent", "RestroomKnock")
workspace:GetAttributeChangedSignal("HG_ForceEvent"):Connect(function()
	local n = workspace:GetAttribute("HG_ForceEvent")
	if n and n ~= "" then
		workspace:SetAttribute("HG_ForceEvent", "")
		fire(n)
	end
end)

task.spawn(function()
	task.wait(45)
	while true do
		task.wait(rng:NextNumber(12, 22))
		local stage = workspace:GetAttribute("HG_Stage") or 0
		if stage >= 4 then
			break
		end
		local gap = Config.MIN_GAP_BETWEEN_SCARES * (stage >= 2 and 0.75 or 1)
		if stage >= 1 and os.clock() - lastScare > gap and #Players:GetPlayers() > 0 then
			local n = pick(stage)
			if n then
				fire(n)
			end
		end
	end
end)

print("[HG] HorrorDirector ready")
