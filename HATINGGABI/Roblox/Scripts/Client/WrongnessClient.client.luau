-- JATOT R7 - the small "wrong" details around the station (StarterPlayer.StarterPlayerScripts.WrongnessClient)
--
-- docs/redesign/ART_DIRECTION.md §5: the station is open and lit; only small things are off, and only for the player
-- who notices. Everything here is local and cosmetic: other players never see the same thing at the same moment,
-- and the server never knows. HorrorDirector stays off in this place; this script does not replace it.
--
--   light   : a tagged light (J_WrongLight) goes out while it is off screen. It stays out until you have looked at
--             it for a couple of seconds, then comes back on the next time you look away.
--   poster  : the missing-person poster (J_WrongPoster) shows YOUR face and name while you are not looking at it.
--             It goes back once you have seen it and looked away.
--   puddle  : a puddle out in the open (J_WrongPuddle) reflects a warm lamp that is not there, with slow drips.
--   rider   : when a customer's bike leaves after being parked, the rider can stay sitting in the air where the bike
--             was. They are gone once you have seen them and looked away, or when you walk close.
--   tuko    : a tokay gecko calls from the trees now and then (normal night life). Late in the night some calls come
--             from inside the store instead.
--   howl    : when the night gets worse a dog howls far away.
--
-- Pacing ("dread", the same value ShiftHUD grades with): 0 = no wrong details, 1..4 = one at a time, every
-- ~140 s at 1 down to ~60 s at 4. The rider needs dread 2+, the tuko-in-the-store dread 3+.
-- The player's HG_ReduceFlashing setting: lights fade back instead of switching, and no light changes in view.
-- Debug (Config.J.DEBUG): set workspace attribute J_Wrong = "light" | "poster" | "puddle" | "rider" | "tuko" | "howl"
-- on the server to force one now (rider: the next bike that leaves).

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Util = require(Modules:WaitForChild("Util"))
local Config = require(Modules:WaitForChild("Config"))

local player = Players.LocalPlayer
local rng = Random.new()

local GAP = { [1] = { 110, 170 }, [2] = { 80, 130 }, [3] = { 60, 100 }, [4] = { 45, 80 } }
local FIRST_DELAY = 60 -- seconds at the station before the first wrong thing
local LOOK_CONE = math.cos(math.rad(28)) -- "looking at it": within 28 degrees of the view centre and not blocked
local MAX_LIFE = 90

-- ---------------------------------------------------------------- state
local function dread(): number
	local scene = workspace:GetAttribute("J_Scene") or 0
	if scene >= 6 then
		return math.min(4, 1 + (workspace:GetAttribute("J_Threat") or 0))
	end
	return if scene >= 3 then 1 else 0
end

local function atStation(): boolean
	return player:GetAttribute("InLobby") ~= true and player:GetAttribute("J_InRun") == true
end

local function reduceFlashing(): boolean
	return player:GetAttribute("HG_ReduceFlashing") == true
end

local function camera(): Camera
	return workspace.CurrentCamera
end

local function offScreen(point: Vector3): boolean
	local v, on = camera():WorldToViewportPoint(point)
	return not on or v.Z <= 0
end

local function lookingAt(point: Vector3, ignore: { Instance }?): boolean
	local cam = camera()
	local dir = point - cam.CFrame.Position
	if dir.Magnitude < 0.1 or cam.CFrame.LookVector:Dot(dir.Unit) < LOOK_CONE then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local list = { player.Character :: any }
	for _, i in ignore or {} do
		table.insert(list, i)
	end
	-- invisible parts (scene bounds, colliders) don't block the view: skip through up to 4 of them
	local origin, reach = cam.CFrame.Position, dir * 0.97
	for _ = 1, 4 do
		params.FilterDescendantsInstances = list
		local hit = workspace:Raycast(origin, reach, params)
		if not hit then
			return true
		end
		if hit.Instance.Transparency < 0.9 then
			return false
		end
		table.insert(list, hit.Instance)
	end
	return false
end

local function playerPos(): Vector3?
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

local function pivotOf(i: Instance): Vector3
	if i:IsA("BasePart") then
		return i.Position
	elseif i:IsA("Model") then
		return i:GetPivot().Position
	end
	return Vector3.zero
end

-- One wrong thing at a time. `current` holds its cleanup so leaving the station can undo it at once.
local current: { name: string, undo: () -> () }? = nil
local function finish()
	if current then
		local c = current
		current = nil
		pcall(c.undo)
	end
end

-- Waits until the thing has been looked at for `need` seconds in total and is then off screen again, or until
-- `life` seconds pass while it is off screen, or until `stop()` says so. Returns false if the shift ended first.
local function waitSeenThenGone(point: () -> Vector3, need: number, life: number, ignore: { Instance }?, stop: (() -> boolean)?): boolean
	local seen, t0 = 0, os.clock()
	while true do
		local dt = task.wait(0.2)
		if not atStation() or not current then
			return false
		end
		if stop and stop() then
			return true
		end
		local p = point()
		if lookingAt(p, ignore) then
			seen += dt
		elseif offScreen(p) and (seen >= need or os.clock() - t0 > life) then
			return true
		end
	end
end

-- ---------------------------------------------------------------- light
local function lightParts(model: Instance): ({ Light }, { BasePart })
	local lights, glows = {}, {}
	local list = model:GetDescendants()
	table.insert(list, model)
	for _, d in list do
		if d:IsA("Light") and d.Enabled then
			table.insert(lights, d)
		elseif d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			table.insert(glows, d)
		end
	end
	return lights, glows
end

local function doLight(): boolean
	local me = playerPos()
	if not me then
		return false
	end
	local pool = {}
	for _, l in CollectionService:GetTagged("J_WrongLight") do
		local p = pivotOf(l)
		local d = (p - me).Magnitude
		if d > 25 and d < 170 and offScreen(p) then
			local lights = lightParts(l)
			if #lights > 0 then
				table.insert(pool, l)
			end
		end
	end
	if #pool == 0 then
		return false
	end
	local target = pool[rng:NextInteger(1, #pool)]
	local lights, glows = lightParts(target)
	local saved = {}
	for _, l in lights do
		saved[l] = l.Brightness
		l.Enabled = false
	end
	local glowSaved = {}
	for _, g in glows do
		glowSaved[g] = g.Color
		g.Material = Enum.Material.SmoothPlastic
		g.Color = g.Color:Lerp(Color3.new(0.12, 0.12, 0.12), 0.75)
	end
	local restored = false
	local function restore()
		if restored then
			return
		end
		restored = true
		for l, b in saved do
			if l.Parent and l:GetAttribute("J_PowerCut") ~= true then -- Guard: not while its circuit is dead
				l.Enabled = true
				if reduceFlashing() then
					l.Brightness = 0
					TweenService:Create(l, TweenInfo.new(1.5), { Brightness = b }):Play()
				end
			end
		end
		for g, c in glowSaved do
			local l = next(lights) and lights[1]
			if g.Parent and not (l and l:GetAttribute("J_PowerCut")) then
				g.Material = Enum.Material.Neon
				g.Color = c
			end
		end
	end
	current = { name = "light", undo = restore }
	local p = pivotOf(target)
	waitSeenThenGone(function()
		return p
	end, 2.0, MAX_LIFE, { target })
	if current and current.name == "light" then
		finish()
	end
	return true
end

-- ---------------------------------------------------------------- poster
local function doPoster(): boolean
	local me = playerPos()
	local poster = CollectionService:GetTagged("J_WrongPoster")[1]
	if not (me and poster) then
		return false
	end
	local p = pivotOf(poster)
	if (p - me).Magnitude < 10 or not offScreen(p) then
		return false
	end
	local gui = poster:FindFirstChild("SignGui", true)
	local frame = gui and gui:FindFirstChild("PhotoFrame", true)
	local photo = frame and frame:FindFirstChild("Photo")
	local name = gui and gui:FindFirstChild("Name", true) :: TextLabel?
	local seenAt = gui and gui:FindFirstChild("LastSeen", true) :: TextLabel?
	if not (photo and photo:IsA("GuiObject") and name and name:IsA("TextLabel")) then
		return false
	end
	local img = Instance.new("ImageLabel")
	img.Name = "J_WrongFace"
	img.BackgroundColor3 = Color3.fromRGB(150, 150, 140)
	img.BorderSizePixel = 0
	img.Position = photo.Position
	img.Size = photo.Size
	img.AnchorPoint = photo.AnchorPoint
	img.ZIndex = photo.ZIndex + 1
	img.Image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", player.UserId)
	img.ImageColor3 = Color3.fromRGB(200, 196, 180) -- a faded print, like the original photo
	img.Parent = frame
	local grade = Instance.new("UIGradient")
	grade.Color = ColorSequence.new(Color3.fromRGB(220, 214, 196), Color3.fromRGB(150, 140, 120))
	grade.Rotation = 90
	grade.Parent = img
	photo.Visible = false
	local oldName = name.Text
	name.Text = "<b>" .. string.upper(player.DisplayName) .. "</b>"
	local oldSeen = seenAt and seenAt:IsA("TextLabel") and seenAt.Text
	if seenAt and seenAt:IsA("TextLabel") then
		seenAt.Text = "HULING KITA: DITO, 2:00 AM"
	end
	current = {
		name = "poster",
		undo = function()
			img:Destroy()
			photo.Visible = true
			name.Text = oldName
			if oldSeen and seenAt and seenAt:IsA("TextLabel") then
				seenAt.Text = oldSeen
			end
		end,
	}
	waitSeenThenGone(function()
		return p
	end, 2.5, MAX_LIFE * 1.5, { poster })
	if current and current.name == "poster" then
		finish()
	end
	return true
end

-- ---------------------------------------------------------------- puddle
local function glowDisc(parent: Instance, x: number, y: number, w: number, h: number, alpha: number, color: Color3)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = alpha
	f.BorderSizePixel = 0
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = parent
	return f
end

local function doPuddle(): boolean
	local me = playerPos()
	if not me then
		return false
	end
	local pool = {}
	for _, p in CollectionService:GetTagged("J_WrongPuddle") do
		if p:IsA("BasePart") then
			local d = (p.Position - me).Magnitude
			if d > 20 and d < 90 and offScreen(p.Position) then
				table.insert(pool, p)
			end
		end
	end
	if #pool == 0 then
		return false
	end
	local puddle = pool[rng:NextInteger(1, #pool)] :: BasePart
	-- the puddle lies flat with its X axis up, so its +X (Right) face is the water surface
	local up = puddle.CFrame.RightVector
	local face = if up.Y > 0.5 then Enum.NormalId.Right elseif up.Y < -0.5 then Enum.NormalId.Left else Enum.NormalId.Top
	local gui = Instance.new("SurfaceGui")
	gui.Name = "J_WrongReflection"
	gui.Face = face
	gui.LightInfluence = 0
	gui.Brightness = 3
	gui.AlwaysOnTop = false
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.ClipsDescendants = true
	local root = Instance.new("Frame")
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	local warm = Color3.fromRGB(255, 196, 120)
	local x, y = rng:NextNumber(0.38, 0.62), rng:NextNumber(0.38, 0.62)
	glowDisc(root, x, y, 0.95, 0.8, 0.88, warm)
	glowDisc(root, x, y, 0.62, 0.5, 0.78, warm)
	glowDisc(root, x, y, 0.32, 0.26, 0.55, warm)
	glowDisc(root, x, y, 0.11, 0.09, 0, Color3.fromRGB(255, 236, 200))
	local streak = glowDisc(root, x, y + 0.22, 0.06, 0.5, 0.6, warm) -- the lamp's long reflection
	streak.Rotation = rng:NextNumber(-8, 8)
	gui.Parent = puddle
	local drips: Sound? = Util.makeSound("water_drip", puddle, { Volume = 0.5, RollOffMinDistance = 3, RollOffMaxDistance = 18, Looped = true })
	if drips then
		drips:Play()
	end
	current = {
		name = "puddle",
		undo = function()
			gui:Destroy()
			if drips then
				drips:Destroy()
			end
		end,
	}
	waitSeenThenGone(function()
		return puddle.Position
	end, 4.0, MAX_LIFE * 1.3, { puddle })
	if current and current.name == "puddle" then
		finish()
	end
	return true
end

-- ---------------------------------------------------------------- rider
-- Rider rigs are server models named "Rider" with a Humanoid (Forecourt RiderCustomer). Each is watched: once it
-- has stood still for 4 s its pivot is remembered, and when it moves 6 studs away the bike is leaving.
local riderWanted = false -- a forced (debug) rider: take the next bike that leaves
local lastRider = 0
local parked: { [Model]: { cf: CFrame, since: number, pos: Vector3 } } = {}

local function ghostOf(rig: Model, cf: CFrame): Model?
	local was = rig.Archivable
	rig.Archivable = true
	local ok, copy = pcall(function()
		return rig:Clone()
	end)
	rig.Archivable = was
	if not ok or not copy then
		return nil
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("IKControl") or d:IsA("Constraint") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local hum = copy:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.EvaluateStateMachine = false
	end
	copy.Name = "J_WrongRider"
	copy:PivotTo(cf)
	return copy
end

local function doRider(rig: Model, cf: CFrame)
	local ghost: Model? = nil
	current = {
		name = "rider",
		undo = function()
			if ghost then
				ghost:Destroy()
			end
		end,
	}
	lastRider = os.clock()
	local spot = cf.Position
	-- appear only while the spot is off screen (give it 12 s), so nobody sees the copy pop in
	local t0 = os.clock()
	while not offScreen(spot) do
		task.wait(0.2)
		if os.clock() - t0 > 12 or not atStation() or not current then
			finish()
			return
		end
	end
	ghost = ghostOf(rig, cf)
	if not ghost then
		finish()
		return
	end
	ghost.Parent = workspace
	local near = function(): boolean
		local me = playerPos()
		return me ~= nil and (me - spot).Magnitude < 9
	end
	local endedByApproach = false
	waitSeenThenGone(function()
		return spot + Vector3.new(0, 2, 0)
	end, 1.5, 45, { ghost }, function()
		endedByApproach = near()
		return endedByApproach
	end)
	if endedByApproach and ghost and current and current.name == "rider" then
		-- too close to vanish unseen: it fades away instead
		for _, d in ghost:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				TweenService:Create(d, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { Transparency = 1 }):Play()
			elseif d:IsA("Decal") then
				TweenService:Create(d, TweenInfo.new(0.8), { Transparency = 1 }):Play()
			end
		end
		task.wait(0.9)
	end
	if current and current.name == "rider" then
		finish()
	end
end

local function track(d: Instance)
	if d:IsA("Model") and d.Name == "Rider" and not parked[d] then
		parked[d] = { cf = d:GetPivot(), since = os.clock(), pos = d:GetPivot().Position }
	end
end

local function watchRiders()
	-- riders live in Workspace.J_Customers (one container per customer: the bike and the rig)
	local folder = workspace:WaitForChild("J_Customers", math.huge) :: Folder
	for _, d in folder:GetDescendants() do
		track(d)
	end
	folder.DescendantAdded:Connect(function(d)
		task.defer(track, d)
	end)
	while true do
		task.wait(0.5)
		local now = os.clock()
		for rig, s in parked do
			if not rig.Parent then
				parked[rig] = nil
				continue
			end
			local pos = rig:GetPivot().Position
			if (pos - s.pos).Magnitude > 0.4 then
				local moved = (pos - s.cf.Position).Magnitude
				local wasParked = now - s.since >= 4
				if wasParked and moved > 6 then
					-- the bike is leaving: maybe the rider stays
					local d = dread()
					local chance = riderWanted and 1 or (d >= 2 and 0.4 or 0)
					if not current and atStation() and (riderWanted or now - lastRider > 120) and rng:NextNumber() < chance then
						riderWanted = false
						local cf = s.cf
						task.spawn(doRider, rig, cf)
					end
					s.cf, s.since = rig:GetPivot(), now
				elseif not wasParked then
					s.cf, s.since = rig:GetPivot(), now
				end
				s.pos = pos
			end
		end
	end
end

-- ---------------------------------------------------------------- tuko and howl
local STORE_INSIDE = Vector3.new(0, 11, 10)
local function tukoCall(inside: boolean)
	local me = playerPos()
	if not me then
		return
	end
	local at: Vector3
	if inside then
		at = STORE_INSIDE + Vector3.new(rng:NextNumber(-12, 12), 0, rng:NextNumber(-8, 8))
	else
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(70, 130)
		at = Vector3.new(math.cos(a) * r, rng:NextNumber(6, 16), -10 + math.sin(a) * r)
	end
	Util.playAt("tuko_call", at, { Volume = inside and 0.55 or 0.75, RollOffMinDistance = inside and 6 or 20, RollOffMaxDistance = inside and 45 or 220, PlaybackSpeed = rng:NextNumber(0.94, 1.06) })
end

local function howl()
	local me = playerPos()
	if not me then
		return
	end
	local a = rng:NextNumber(0, math.pi * 2)
	Util.playAt("dog_howl_distant", me + Vector3.new(math.cos(a) * 170, 10, math.sin(a) * 170), { Volume = 0.8, RollOffMinDistance = 60, RollOffMaxDistance = 500 })
end

task.spawn(function() -- night life: a tuko every 60-140 s while at the station
	while true do
		task.wait(rng:NextNumber(60, 140))
		if atStation() then
			tukoCall(dread() >= 3 and rng:NextNumber() < 0.3)
		end
	end
end)

local lastThreat = workspace:GetAttribute("J_Threat") or 0
workspace:GetAttributeChangedSignal("J_Threat"):Connect(function()
	local t = workspace:GetAttribute("J_Threat") or 0
	if t > lastThreat and atStation() and rng:NextNumber() < 0.6 then
		task.delay(rng:NextNumber(2, 10), howl)
	end
	lastThreat = t
end)

-- ---------------------------------------------------------------- scheduler
local EVENTS = { light = doLight, poster = doPoster, puddle = doPuddle }
local WEIGHTS = { { "light", 4 }, { "puddle", 3 }, { "poster", 2 } }

local function pickAndRun(): boolean
	local order = {}
	local pool = table.clone(WEIGHTS)
	while #pool > 0 do -- weighted shuffle; try each kind until one finds a valid target
		local total = 0
		for _, w in pool do
			total += w[2]
		end
		local r = rng:NextNumber(0, total)
		for i, w in pool do
			r -= w[2]
			if r <= 0 then
				table.insert(order, w[1])
				table.remove(pool, i)
				break
			end
		end
	end
	for _, kind in order do
		if EVENTS[kind]() then
			return true
		end
	end
	return false
end

task.spawn(watchRiders)

task.spawn(function()
	local arrived: number? = nil
	while true do
		task.wait(1)
		if not atStation() then
			arrived = nil
			finish()
			continue
		end
		arrived = arrived or os.clock()
		local d = dread()
		if d < 1 or current or os.clock() - (arrived :: number) < FIRST_DELAY then
			continue
		end
		local g = GAP[d]
		task.wait(rng:NextNumber(g[1], g[2]))
		if atStation() and not current and dread() >= 1 then
			if not pickAndRun() then
				task.wait(10) -- nothing valid right now (everything in view); try again soon
			end
		end
	end
end)

-- leaving the station undoes whatever is showing
player:GetAttributeChangedSignal("InLobby"):Connect(function()
	if not atStation() then
		finish()
	end
end)

-- debug: force one
if Config.J and Config.J.DEBUG then
	workspace:GetAttributeChangedSignal("J_Wrong"):Connect(function()
		local kind = workspace:GetAttribute("J_Wrong")
		if type(kind) ~= "string" or kind == "" then
			return
		end
		if kind == "tuko" then
			tukoCall(false)
		elseif kind == "tuko_inside" then
			tukoCall(true)
		elseif kind == "howl" then
			howl()
		elseif kind == "rider" then
			riderWanted = true
			lastRider = 0
		elseif EVENTS[kind] then
			finish()
			task.spawn(function()
				if not EVENTS[kind]() then
					warn("[J] wrongness: no valid target for " .. kind .. " right now (it must be off screen)")
				end
			end)
		end
	end)
end
