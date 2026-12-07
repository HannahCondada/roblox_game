-- HATINGGABI - client-side apparitions (StarterPlayerScripts.HorrorClient)
-- The server's HorrorDirector decides WHEN; this script decides HOW, per player, based on
-- where that player is looking. Apparitions are local-only clones of HorrorProps assets.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Util = require(Modules.Util)
local Lines = require(Modules.HorrorLines)
local HorrorRE = Util.remote("Horror")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local rng = Random.new()

local active: { [string]: boolean } = {}

-- ---------------------------------------------------------------- local buses (from UI controllers)
local function bus(guiName: string, child: string): Instance?
	local pg = player:WaitForChild("PlayerGui")
	local gui = pg:WaitForChild(guiName, 20)
	return gui and gui:WaitForChild(child, 20)
end

local function think(text: string, duration: number?)
	local b = bus("GameUI", "LocalSubtitle") :: BindableEvent?
	if b then
		b:Fire(text, duration or 4)
	end
end

local function fx(kind: string, ...)
	local b = bus("GameUI", "LocalFX") :: BindableEvent?
	if b then
		b:Fire(kind, ...)
	end
end

-- ---------------------------------------------------------------- helpers
local function anchorsFolder(): Instance?
	local h = workspace:FindFirstChild("HorrorObjects")
	return h and h:FindFirstChild("Anchors")
end

local function anchor(name: string): BasePart?
	local a = anchorsFolder()
	return a and a:FindFirstChild(name) :: BasePart?
end

local function template(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("HorrorProps")
	return folder and folder:FindFirstChild(name) :: Model?
end

local function root(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function spawnFigure(kind: string, cf: CFrame, tags: { string }?): Model?
	local t = template(kind)
	if not t then
		warn("[HG] missing apparition template", kind)
		return nil
	end
	local m = t:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	m:PivotTo(cf)
	for _, tag in tags or {} do
		CollectionService:AddTag(m, tag)
	end
	m.Parent = workspace:FindFirstChild("HorrorObjects") or workspace
	return m
end

local function focusPoint(m: Model): Vector3
	local cf, size = m:GetBoundingBox()
	return cf.Position + Vector3.new(0, size.Y * 0.25, 0)
end

local function isSeen(m: Model, maxAngle: number?, maxDist: number?): boolean
	local p = focusPoint(m)
	if Util.lookAngle(camera, p) > (maxAngle or 32) then
		return false
	end
	return Util.canSee(camera, p, { m, player.Character :: Instance }, maxDist)
end

local function fadeOut(m: Model, t: number)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			TweenService:Create(d, TweenInfo.new(t), { Transparency = 1 }):Play()
		end
	end
	task.delay(t + 0.05, function()
		m:Destroy()
	end)
end

local function faceTowardPlayer(pos: Vector3): CFrame
	local r = root()
	if not r then
		return CFrame.new(pos)
	end
	local target = Vector3.new(r.Position.X, pos.Y, r.Position.Z)
	return CFrame.lookAt(pos, target)
end

-- Generic "watcher" apparition: stands still. If the player looks at it for `stare`
-- seconds it vanishes; if the player saw it and then looks away, it is gone when they look back.
local function watcher(name: string, kind: string, cf: CFrame, opts: { stare: number?, life: number?, thought: string?, maxDist: number? }?)
	if active[name] then
		return
	end
	active[name] = true
	local o = opts or {}
	local m = spawnFigure(kind, cf)
	if not m then
		active[name] = false
		return
	end
	local seenTime = 0
	local everSeen = false
	local started = os.clock()
	while m.Parent do
		task.wait(0.1)
		local seen = isSeen(m, 30, o.maxDist or 600)
		if seen then
			everSeen = true
			seenTime += 0.1
			if seenTime >= (o.stare or 2.5) then
				fx("Glitch", 0.25)
				m:Destroy()
				break
			end
		elseif everSeen and seenTime > 0.3 then
			-- looked away: it's gone
			m:Destroy()
			task.delay(1.5, function()
				think(o.thought or Lines.Thoughts.LookedAway, 4)
			end)
			break
		end
		if os.clock() - started > (o.life or 45) then
			fadeOut(m, 2)
			break
		end
	end
	active[name] = false
end

-- ---------------------------------------------------------------- events
local events = {}

function events.HighwayFigure()
	local r = root()
	local choices = {}
	for i = 1, 5 do
		local a = anchor("HighwayFigure" .. i)
		if a and (not r or (a.Position - r.Position).Magnitude > 70) then
			table.insert(choices, a)
		end
	end
	if #choices == 0 then
		return
	end
	local a = choices[rng:NextInteger(1, #choices)]
	watcher("HighwayFigure", "Silhouette", faceTowardPlayer(a.Position), { stare = 3, life = 50 })
end

function events.CoconutPerson()
	local a = anchor("CoconutPerson")
	if a then
		watcher("CoconutPerson", "Silhouette", faceTowardPlayer(a.Position), { stare = 4, life = 60 })
	end
end

function events.ForestFigure()
	local i = rng:NextInteger(1, 3)
	local a = anchor("ForestFigure" .. i)
	if a then
		watcher("ForestFigure", "Silhouette", faceTowardPlayer(a.Position), { stare = 2, life = 40 })
	end
end

function events.WindowShadow()
	local a = anchor("WindowShadow")
	if not a or active.WindowShadow then
		return
	end
	active.WindowShadow = true
	local m = spawnFigure("Silhouette", a.CFrame)
	if m then
		local start = os.clock()
		while m.Parent and os.clock() - start < 40 do
			task.wait(0.1)
			if isSeen(m, 28, 120) then
				task.wait(0.6)
				-- it steps sideways out of view
				local cf = m:GetPivot()
				local alpha = Instance.new("NumberValue")
				alpha.Changed:Connect(function(v)
					if m.Parent then
						m:PivotTo(cf * CFrame.new(-v * 9, 0, 0))
					end
				end)
				local tw = TweenService:Create(alpha, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 1 })
				tw:Play()
				tw.Completed:Wait()
				break
			end
		end
		if m.Parent then
			m:Destroy()
		end
	end
	active.WindowShadow = false
end

function events.WhiteLady()
	local a, b = anchor("WhiteLadyStart"), anchor("WhiteLadyEnd")
	if not a or not b or active.WhiteLady then
		return
	end
	active.WhiteLady = true
	local m = spawnFigure("WhiteLady", CFrame.lookAt(a.Position, b.Position))
	if m then
		local dur = 30
		local t0 = os.clock()
		local stare = 0
		while m.Parent do
			local k = (os.clock() - t0) / dur
			if k >= 1 then
				break
			end
			local p = a.Position:Lerp(b.Position, k)
			-- gliding: no bob, very slight hover
			m:PivotTo(CFrame.lookAt(p, b.Position) * CFrame.new(0, 0.3 + math.sin(os.clock() * 1.3) * 0.08, 0))
			if isSeen(m, 25, 500) then
				stare += RunService.Heartbeat:Wait()
				if stare > 2.2 then
					-- she stops and turns to you, then she's gone
					m:PivotTo(faceTowardPlayer(m:GetPivot().Position))
					task.wait(0.9)
					fx("Glitch", 0.35)
					break
				end
			else
				RunService.Heartbeat:Wait()
			end
		end
		if m.Parent then
			m:Destroy()
		end
	end
	active.WhiteLady = false
end

function events.Footsteps()
	local r = root()
	if not r or active.Footsteps then
		return
	end
	active.Footsteps = true
	think(Lines.Thoughts.Footsteps, 4)
	for _ = 1, rng:NextInteger(5, 8) do
		r = root()
		if not r then
			break
		end
		local behind = r.Position - camera.CFrame.LookVector * Vector3.new(1, 0, 1) * 7
		Util.playAt("footstep_concrete", behind, { Volume = 0.5, RollOffMinDistance = 4, RollOffMaxDistance = 40, PlaybackSpeed = 0.85 })
		task.wait(0.55)
	end
	active.Footsteps = false
end

function events.BehindYou()
	local r = root()
	if not r or active.BehindYou then
		return
	end
	active.BehindYou = true
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	look = look.Unit
	local pos = r.Position - look * 6 - Vector3.new(0, 3, 0)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local down = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -20, 0), params)
	if down then
		pos = down.Position
	end
	local m = spawnFigure("Silhouette", CFrame.lookAt(pos, Vector3.new(r.Position.X, pos.Y, r.Position.Z)))
	Util.playAt("whisper", r.Position - look * 3 + Vector3.new(0, 2, 0), { Volume = 0.8, RollOffMinDistance = 2, RollOffMaxDistance = 25 })
	if m then
		local t0 = os.clock()
		while m.Parent and os.clock() - t0 < 7 do
			task.wait(0.05)
			if Util.lookAngle(camera, focusPoint(m)) < 40 then
				Util.playAt("stinger_soft", camera.CFrame.Position, { Volume = 0.7 })
				fx("Glitch", 0.5)
				fx("Shake", 0.4)
				task.wait(0.12)
				break
			end
		end
		if m.Parent then
			m:Destroy()
		end
	end
	active.BehindYou = false
end

function events.LightsSurge()
	fx("LightsSurge", 3.5)
	Util.playAt("electric_buzz_loop", camera.CFrame.Position, { Volume = 0.25 })
end

-- Ghost customer: talks to you at the door, but the CCTV shows nobody (tag HG_NoCCTV).
function events.GhostCustomer()
	local a = anchor("Customer")
	local r = root()
	if not a or not r or active.GhostCustomer then
		return
	end
	-- only if the player is inside / near the store
	if (r.Position - a.Position).Magnitude > 60 then
		return
	end
	active.GhostCustomer = true
	Util.playAt("door_chime", a.Position, { Volume = 0.6 })
	local m = spawnFigure("Customer", faceTowardPlayer(a.Position), { "HG_NoCCTV" })
	if not m then
		active.GhostCustomer = false
		return
	end
	player:SetAttribute("HG_CustomerPresent", true)
	-- wait until the player comes close and looks at her
	local t0 = os.clock()
	local talked = false
	while m.Parent and os.clock() - t0 < 90 do
		task.wait(0.2)
		local rr = root()
		if rr and (rr.Position - a.Position).Magnitude < 16 and isSeen(m, 35, 30) then
			talked = true
			break
		end
		if m.Parent then
			m:PivotTo(faceTowardPlayer(a.Position))
		end
	end
	if talked then
		local ask = bus("InteractionUI", "ShowDialogue") :: BindableFunction?
		local choice = 1
		if ask then
			choice = ask:Invoke("Babae [Woman]", Lines.Customer.Greeting, Lines.Customer.Choices)
		end
		if choice == 1 then
			ask = bus("InteractionUI", "ShowDialogue") :: BindableFunction?
			if ask then
				ask:Invoke("Babae [Woman]", Lines.Customer.AfterOpen, { "..." })
			end
		else
			if ask then
				ask:Invoke("Babae [Woman]", Lines.Customer.AfterClosed, { "..." })
			end
			fx("LightsSurge", 1.5)
		end
		-- she's gone the moment you look away
		local t1 = os.clock()
		while m.Parent and os.clock() - t1 < 20 do
			task.wait(0.1)
			if not isSeen(m, 35, 60) then
				break
			end
		end
	end
	if m.Parent then
		m:Destroy()
	end
	player:SetAttribute("HG_CustomerPresent", false)
	active.GhostCustomer = false
end

HorrorRE.OnClientEvent:Connect(function(name: string, _data: any)
	local fn = events[name]
	if fn then
		task.spawn(fn)
	end
end)

-- dev helper: in a local test, run `game.Players.LocalPlayer:SetAttribute("HG_TestEvent","WhiteLady")`
player:GetAttributeChangedSignal("HG_TestEvent"):Connect(function()
	local n = player:GetAttribute("HG_TestEvent")
	if n and events[n] then
		task.spawn(events[n])
	end
end)

local _ = Config
