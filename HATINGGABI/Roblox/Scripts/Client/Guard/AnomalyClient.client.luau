-- JATOT - what the player sees of the anomalies (StarterPlayerScripts.AnomalyClient)
--   * draws every server hitbox (tag AnomalyConfig.TAG) as an animated creature, smoothly between the server's updates
--   * plays the five jumpscares in front of this player's own camera: face, lunge, behind, cctv, ambush
--   * breaking free, chases, the black oil after a hit, and the personal effects (flashlight, shadow, radio, losing the way)
-- The server decides everything that matters. Player settings are respected: HG_ReduceFlashing (no flashes, steady light) and
-- HG_CameraShake. No blood: a hit leaves krudo (black oil) and soot on the view.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules:WaitForChild("Config"))
local C = require(Modules:WaitForChild("AnomalyConfig"))
local Rig = require(Modules:WaitForChild("AnomalyRig"))
local Util = require(Modules:WaitForChild("Util"))
local JUI = require(Modules:WaitForChild("JUI"))
local remote = ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild(C.REMOTE) :: RemoteEvent

local rng = Random.new()
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

local function cam(): Camera
	return workspace.CurrentCamera
end
local function calm(): boolean
	return player:GetAttribute("HG_ReduceFlashing") == true
end
local function shaking(): boolean
	return player:GetAttribute("HG_CameraShake") ~= false
end
local function inCCTV(): boolean
	return player:GetAttribute("HG_InCCTV") == true
end
local function hudFX(kind: string, ...)
	local pg = player:FindFirstChild("PlayerGui")
	local gui = pg and pg:FindFirstChild("GameUI")
	local b = gui and gui:FindFirstChild("LocalFX")
	if b and b:IsA("BindableEvent") then
		b:Fire(kind, ...)
	end
end
-- a sound inside the player's head
local function play(name: string, volume: number, speed: number?, life: number?): Sound?
	local s = Util.makeSound(name, SoundService, { Volume = volume, PlaybackSpeed = speed or 1 })
	if s then
		s:Play()
		Debris:AddItem(s, life or 8)
	end
	return s
end
local function humanoid(): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function ghost(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

local stage = Instance.new("Folder")
stage.Name = "J_AnomalyView"
stage.Parent = workspace

-- ======================================================================================
-- the double: a copy of a player's real character, with the standard walk and idle
-- ======================================================================================
local function makeDouble(userId: number): any
	local who = Players:GetPlayerByUserId(userId)
	local char = who and who.Character
	if not char then
		return nil
	end
	local old = char.Archivable
	char.Archivable = true
	local m = char:Clone()
	char.Archivable = old
	local hum = m:FindFirstChildOfClass("Humanoid")
	local hrp = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = m:FindFirstChild("Head") :: BasePart?
	if not hum or not hrp or not head then
		m:Destroy()
		return nil
	end
	local anims = {}
	local animate = m:FindFirstChild("Animate")
	for _, name in { "idle", "walk", "run" } do
		local v = animate and animate:FindFirstChild(name)
		local a = v and v:FindFirstChildWhichIsA("Animation")
		if a then
			anims[name] = a.AnimationId
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Tool") or d:IsA("Sound") or d:IsA("BillboardGui") or d:IsA("ProximityPrompt")
			or d:IsA("ForceField") or d:IsA("Light") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.LocalTransparencyModifier = 0 -- the original hides its own body in first person
		end
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath = false
	hum.EvaluateStateMachine = false -- it is a puppet: no falling, no getting up
	hrp.Anchored = true
	m.Name = "Double"
	m.Parent = stage
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = hum
	local tracks: { [string]: AnimationTrack } = {}
	for name, id in anims do
		local a = Instance.new("Animation")
		a.AnimationId = id
		local ok, t = pcall(animator.LoadAnimation, animator, a)
		if ok then
			t.Looped = true
			tracks[name] = t
		end
	end
	local self: any = { model = m, hrp = hrp, head = head, playing = "", lift = hum.HipHeight + hrp.Size.Y / 2, revealed = nil }
	function self.play(name: string, speed: number)
		local t = tracks[name] or tracks.idle
		if self.playing ~= name then
			self.playing = name
			for _, o in tracks do
				if o ~= t then
					o:Stop(0.2)
				end
			end
			if t then
				t:Play(0.2)
			end
		end
		if t then
			t:AdjustSpeed(speed)
		end
	end
	function self.reveal() -- the face comes off
		if self.revealed then
			return
		end
		local rig = Rig.new("OtherGuard", stage)
		if not rig then
			return
		end
		self.revealed = rig
		head.Transparency = 1
		for _, d in head:GetChildren() do
			if d:IsA("Decal") then
				d.Transparency = 1
			end
		end
		for _, a in m:GetChildren() do
			if a:IsA("Accessory") then
				local h = a:FindFirstChild("Handle")
				if h and h:IsA("BasePart") and (h.Position - head.Position).Magnitude < 1.6 then
					a:Destroy()
				end
			end
		end
	end
	function self.fade(to: number, sec: number)
		for _, d in m:GetDescendants() do
			local onHead = d == head or d.Parent == head
			if (d:IsA("BasePart") or d:IsA("Decal")) and d ~= hrp and not (onHead and self.revealed) then
				TweenService:Create(d, TweenInfo.new(sec), { Transparency = to }):Play()
			end
		end
		if self.revealed then
			self.revealed:fade(to, sec)
		end
	end
	function self.Destroy()
		if self.revealed then
			self.revealed:Destroy()
		end
		m:Destroy()
	end
	return self
end

-- ======================================================================================
-- creatures on the server's hitboxes
-- ======================================================================================
type View = { part: BasePart, kind: string, cf: CFrame, rig: any, double: any, speed: number, shown: boolean, sound: Sound?, animN: number, fading: boolean }
local views: { [BasePart]: View } = {}
local scare: any = nil -- the jumpscare that is playing

local function feet(part: BasePart): CFrame
	return part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0)
end

local function showParts(m: Instance, on: boolean)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = on and 0 or 1
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = on and 0 or 1
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") then
			(d :: any).Enabled = on
		end
	end
end
local function show(v: View, on: boolean)
	if v.shown == on then
		return
	end
	v.shown = on
	if v.rig then
		showParts(v.rig.model, on)
	end
	if v.double then
		showParts(v.double.model, on)
		if v.double.revealed then
			showParts(v.double.revealed.model, on)
		end
	end
	if v.sound then
		v.sound.Volume = on and (C.Voice[v.kind].loopVolume or 0.5) or 0
	end
end

local function drop(part: BasePart)
	local v = views[part]
	if v then
		views[part] = nil
		if v.rig then
			v.rig:Destroy()
		end
		if v.double then
			v.double.Destroy()
		end
	end
end

local function add(part: Instance)
	if not part:IsA("BasePart") or views[part] or not part:IsDescendantOf(workspace) then
		return
	end
	local only = part:GetAttribute("Only")
	if only and only ~= player.UserId then
		return -- this one is not for our eyes
	end
	local kind = part:GetAttribute("Kind")
	local clone = part:GetAttribute("Clone")
	local rig, double = nil, nil
	if clone then
		double = makeDouble(clone)
	else
		rig = Rig.new(kind, stage)
	end
	if not rig and not double then
		return
	end
	local v: View = {
		part = part, kind = kind, cf = feet(part), rig = rig, double = double, speed = 0, shown = true, sound = nil,
		animN = part:GetAttribute("AnimN") or 0, fading = false,
	}
	views[part] = v
	if rig then
		rig:set(1)
		rig:fade(0, 0.5)
	end
	local voice = C.Voice[kind]
	if voice and voice.loop and not part:GetAttribute("CCTV") then
		v.sound = Util.makeSound(voice.loop, part, { Looped = true, Volume = voice.loopVolume, RollOffMinDistance = 9, RollOffMaxDistance = 75 })
		if v.sound then
			v.sound:Play()
		end
	end
	if part:GetAttribute("CCTV") then
		show(v, inCCTV())
	end
end

CollectionService:GetInstanceAddedSignal(C.TAG):Connect(add)
CollectionService:GetInstanceRemovedSignal(C.TAG):Connect(function(p)
	drop(p :: BasePart)
end)
for _, p in CollectionService:GetTagged(C.TAG) do
	task.spawn(add, p)
end

local function targetHead(id: any): Vector3?
	if id == player.UserId then
		return cam().CFrame.Position
	end
	local q = type(id) == "number" and Players:GetPlayerByUserId(id)
	local h = q and q.Character and q.Character:FindFirstChild("Head") :: BasePart?
	return h and h.Position or nil
end

local function stepViews(dt: number)
	for part, v in views do
		if not part.Parent then
			drop(part)
			continue
		end
		local goal = feet(part)
		local jump = (goal.Position - v.cf.Position).Magnitude
		local new = jump > 14 and goal or v.cf:Lerp(goal, 1 - math.exp(-dt * 13)) -- far jumps are meant to be jumps
		if jump <= 14 and dt > 0 then
			v.speed += ((new.Position - v.cf.Position).Magnitude / dt - v.speed) * math.min(1, dt * 8)
		end
		v.cf = new
		local anim = part:GetAttribute("Anim") or "idle"
		local n = part:GetAttribute("AnimN") or 0
		local again = n ~= v.animN
		v.animN = n
		if anim == "vanish" and not v.fading then
			v.fading = true
			local sec = part:GetAttribute("Fade") or 0.7
			if v.rig then
				v.rig:fade(1, sec)
			end
			if v.double then
				v.double.fade(1, sec)
			end
			if v.sound then
				TweenService:Create(v.sound, TweenInfo.new(sec), { Volume = 0 }):Play()
			end
		end
		-- while the jumpscare holds a copy in front of our camera, the one in the world stays out of the way
		local hidden = scare ~= nil and scare.kind == v.kind
		if not v.fading then
			show(v, not hidden and (not part:GetAttribute("CCTV") or inCCTV()))
		end
		if v.rig then
			if again then
				v.rig.anim = ""
			end
			v.rig:play(anim)
			v.rig.speed = v.speed
			v.rig.lookAt = part:GetAttribute("Look") and targetHead(part:GetAttribute("Target")) or nil
			v.rig:step(dt, v.cf)
		end
		if v.double then
			local d = v.double
			d.model:PivotTo(v.cf * CFrame.new(0, d.lift, 0))
			if v.speed > 8 then
				d.play("run", v.speed / 14)
			elseif v.speed > 1 then
				d.play("walk", v.speed / 9)
			else
				d.play("idle", 1)
			end
			if anim == "notice" or anim == "run" or anim == "scare" or anim == "attack" then
				d.reveal()
			end
			if d.revealed then
				if again then
					d.revealed.anim = ""
				end
				d.revealed:play(anim == "notice" and "idle" or "scare")
				d.revealed:step(dt, d.head.CFrame)
			end
		end
	end
end

-- ======================================================================================
-- screen: grade, blur, krudo, struggle
-- ======================================================================================
local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "J_AnomalyGrade"
grade.Enabled = false
grade.Parent = Lighting
local blur = Instance.new("BlurEffect")
blur.Name = "J_AnomalyBlur"
blur.Size = 0
blur.Enabled = false
blur.Parent = Lighting

local gui = Instance.new("ScreenGui")
gui.Name = "AnomalyUI"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 40
gui.Parent = player:WaitForChild("PlayerGui")

local function cover(class: string, name: string, z: number): any
	local f = Instance.new(class) :: any
	f.Name = name
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = gui
	return f
end
local edge: ImageLabel = cover("ImageLabel", "Soot", 5) -- soot closing in from the sides
edge.Image = Config.image("vignette")
edge.ImageColor3 = Color3.new(0, 0, 0)
edge.ImageTransparency = 1
local noise: ImageLabel = cover("ImageLabel", "Static", 18) -- a burst of bad signal
noise.Image = Config.image("grain_a")
noise.ScaleType = Enum.ScaleType.Tile
noise.TileSize = UDim2.fromOffset(340, 340)
noise.ImageTransparency = 1
local black: Frame = cover("Frame", "Black", 20)
black.BackgroundColor3 = Color3.fromRGB(4, 4, 5)

local function blackout(sec: number)
	black.BackgroundTransparency = 0
	TweenService:Create(black, TweenInfo.new(sec, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 }):Play()
end
local noiseRun = 0
local function bad(sec: number, strength: number)
	noiseRun += 1
	local my = noiseRun
	task.spawn(function()
		local t0 = os.clock()
		local s = calm() and strength * 0.5 or strength
		while noiseRun == my and os.clock() - t0 < sec do
			noise.ImageTransparency = 1 - s * (calm() and 0.7 or rng:NextNumber(0.6, 1))
			noise.TileSize = UDim2.fromOffset(rng:NextInteger(260, 420), rng:NextInteger(200, 420))
			task.wait(calm() and 0.12 or 0.045)
		end
		if noiseRun == my then
			noise.ImageTransparency = 1
		end
	end)
end

-- black oil on the view: blots that run down and fade
local function dark(parent: Instance, size: UDim2, pos: UDim2, color: Color3, see: number, z: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color
	f.BackgroundTransparency = see
	f.BorderSizePixel = 0
	f.ZIndex = z
	local r = Instance.new("UICorner")
	r.CornerRadius = UDim.new(1, 0)
	r.Parent = f
	f.Parent = parent
	return f
end
local OIL = Color3.fromRGB(9, 8, 8)
local function krudo(n: number)
	local h = cam().ViewportSize.Y
	for _ = 1, n do
		local x = rng:NextNumber() < 0.5 and rng:NextNumber(0, 0.28) or rng:NextNumber(0.72, 1)
		local d = rng:NextNumber(0.03, 0.10) * h
		local thin = math.max(d * 0.2, 3)
		local blot = dark(gui, UDim2.fromOffset(d, d * rng:NextNumber(0.9, 1.3)), UDim2.fromScale(x, rng:NextNumber(-0.05, 0.55)), OIL, 0.06, 6)
		local shine = dark(blot, UDim2.fromScale(0.22, 0.10), UDim2.fromScale(0.36, 0.16), Color3.fromRGB(120, 118, 112), 0.6, 7)
		local run = dark(blot, UDim2.fromOffset(thin, 0), UDim2.fromScale(0.5, 0.5), OIL, 0.06, 6)
		local long = rng:NextNumber(2.2, 3.6)
		TweenService:Create(run, TweenInfo.new(long, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(thin, rng:NextNumber(0.1, 0.3) * h) }):Play()
		task.delay(long * 0.7, function()
			for _, f in { blot, run, shine } do
				TweenService:Create(f, TweenInfo.new(1.6), { BackgroundTransparency = 1 }):Play()
			end
		end)
		Debris:AddItem(blot, long + 2.4)
	end
end

local daze = 0 -- seconds of blur and unsteady view left after a hit
local lost = false
local held = false -- grabbed: no walking

local ui: any = nil
local function closeUI()
	if ui then
		ui.root:Destroy()
		ui = nil
	end
end
-- one box for both "break free" (many presses) and "do this" (one press)
local function openUI(text: string, sec: number, need: number, onPress: () -> ())
	closeUI()
	local root = Instance.new("Frame")
	root.Name = "Press"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.72)
	root.Size = UDim2.fromOffset(460, 96)
	root.BackgroundTransparency = 1
	root.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = math.clamp(math.min(cam().ViewportSize.Y / 800, cam().ViewportSize.X / 520), 0.7, 1.3)
	scale.Parent = root
	local b = JUI.button(root, { name = "Act", label = "[F]  " .. text, size = UDim2.fromOffset(460, 62), order = 1, cap = JUI.C.Amber })
	local rail = Instance.new("Frame")
	rail.Position = UDim2.fromOffset(0, 72)
	rail.Size = UDim2.fromOffset(460, 10)
	rail.BackgroundColor3 = Color3.fromRGB(20, 20, 18)
	rail.BorderSizePixel = 0
	rail.Parent = root
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(need > 1 and 0 or 1, 1)
	bar.BackgroundColor3 = JUI.C.Amber
	bar.BorderSizePixel = 0
	bar.Parent = rail
	local me: any = { root = root, n = 0 }
	ui = me
	function me.press()
		if ui ~= me then
			return
		end
		me.n += 1
		if need > 1 then
			bar.Size = UDim2.fromScale(math.min(1, me.n / need), 1)
		end
		onPress()
	end
	b.Activated:Connect(me.press)
	if need == 1 then
		TweenService:Create(bar, TweenInfo.new(sec, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
	end
	task.delay(sec + 0.4, function()
		if ui == me then
			closeUI()
		end
	end)
end

local ctx = Instance.new("InputContext")
ctx.Name = "AnomalyContext"
local act = Instance.new("InputAction")
act.Name = "BreakFree"
act.Type = Enum.InputActionType.Bool
act.Parent = ctx
for _, k in { Enum.KeyCode.F, Enum.KeyCode.ButtonY } do
	local b = Instance.new("InputBinding")
	b.KeyCode = k
	b.Parent = act
end
ctx.Parent = script
act.Pressed:Connect(function()
	if ui then
		ui.press()
	end
end)

-- ======================================================================================
-- jumpscares
-- ======================================================================================
-- how far the face stops from the camera, and when the scream lands
local NEAR = { Watcher = 1.5, LampWoman = 1.25, Manananggal = 1.4, Kapre = 2.6, Tikbalang = 2.5, OtherGuard = 1.3 }
local IMPACT = { face = 0.12, lunge = 0.40, behind = 0.34, cctv = 0.75, ambush = 0.26 }

local function endScare()
	local s = scare
	if not s then
		return
	end
	scare = nil
	s.rig:Destroy()
	s.lamp:Destroy()
	grade.Enabled = false
	blur.Enabled = false
	blur.Size = 0
end

-- the direction with room for a body in it, as near as possible to the wanted one
local function freeDirection(from: Vector3, want: Vector3): Vector3
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = { stage, player.Character :: Instance }
	p.RespectCanCollide = true
	local best, most = want, -1
	for _, deg in { 0, 25, -25, 50, -50, 80, -80, 120, -120, 170 } do
		local d = CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(want)
		local hit = workspace:Raycast(from, d * 6, p)
		local room = hit and hit.Distance or 6
		if room > 5 then
			return d
		elseif room > most then
			best, most = d, room
		end
	end
	return best
end

local function startScare(d: any)
	endScare()
	local rig = Rig.new(d.kind, stage)
	if not rig then
		return
	end
	if d.style ~= "cctv" and inCCTV() and _G.HG_CloseCCTV then
		_G.HG_CloseCCTV()
	end
	local c = cam()
	rig.shake = calm() and 0.35 or 1
	local look = c.CFrame.LookVector * FLAT
	look = look.Magnitude > 0.05 and look.Unit or Vector3.new(0, 0, -1)
	local want = d.style == "behind" and -look or look
	local lamp = Instance.new("Part") -- a cold light from below, so the face reads in any darkness
	lamp.Name = "ScareLight"
	lamp.Size = Vector3.one * 0.1
	lamp.Transparency = 1
	ghost(lamp)
	local l = Instance.new("PointLight")
	l.Color = d.kind == "Kapre" and Color3.fromRGB(255, 176, 110) or Color3.fromRGB(206, 222, 232)
	l.Range = 9
	l.Brightness = 0
	l.Shadows = false
	l.Parent = lamp
	lamp.Parent = stage
	scare = {
		style = d.style, kind = d.kind, dur = d.dur, t = 0, rig = rig, lamp = lamp, light = l, from = c.CFrame.Rotation,
		dir = d.style == "cctv" and look or freeDirection(c.CFrame.Position, want), hit = false, cut = 0, near = NEAR[d.kind] or 2, rel = rig.face,
	}
	rig:play(d.style == "lunge" and d.kind ~= "OtherGuard" and "run" or "scare")
	grade.Brightness, grade.Contrast, grade.Saturation = 0, 0, 0
	grade.Enabled = true
	blur.Enabled = true
	if d.style == "behind" then
		play("ent_breath", 0.9, 1.1)
	elseif d.style == "lunge" then
		play(C.Voice[d.kind].scream, 0.75)
	elseif d.style == "cctv" then
		play("tv_static_loop", 0.5, 1, d.dur)
		bad(0.5, 0.75)
	end
end

local function impact(s: any)
	s.hit = true
	play("ent_hit", 0.9)
	if s.style ~= "lunge" then
		play(C.Voice[s.kind].scream, 0.85)
	end
	s.rig:play("scare")
	hudFX("Glitch", calm() and 0.15 or 0.4)
	if s.kind == "Manananggal" or s.kind == "LampWoman" or s.kind == "OtherGuard" then
		krudo(4) -- it drips off them
	end
end

local function easeIn(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * k
end
local function easeOut(k: number): number
	k = math.clamp(k, 0, 1)
	return 1 - (1 - k) ^ 3
end

-- runs right after the game's own camera, every frame of a jumpscare
local function stepScare(dt: number)
	local s = scare
	s.t += dt
	local c = cam()
	local t, at = s.t, c.CFrame.Position
	if t >= s.dur or (s.style ~= "cctv" and not humanoid()) or (s.style == "cctv" and not inCCTV()) then
		blackout(0.35)
		endScare()
		return
	end
	local land = IMPACT[s.style]
	if not s.hit and t >= land then
		impact(s)
	end
	local after = math.max(0, t - land)

	-- 1. where the face is: dist in front of the eyes, side = how far it still is to the right, low = below
	local dist, side, low = s.near, 0, 0
	if s.style == "face" then
		dist = t < land and 7 or s.near * (1.18 - 0.3 * easeOut(after / 0.9)) -- dark, and then it is simply there
	elseif s.style == "lunge" then
		dist = t < land and s.near + 15 * (1 - easeIn(t / land)) or s.near * (1 - 0.16 * easeOut(after / 0.5))
		low = t < land and 0.8 * (1 - t / land) or 0
	elseif s.style == "behind" then
		dist = s.near * (1.5 - 0.6 * easeOut(after / 0.35))
	elseif s.style == "cctv" then -- nearer with every break in the signal
		local n = t < 0.35 and 0 or t < land and 1 or 2
		dist = n == 0 and 13 or n == 1 and 6 or s.near * (1.05 - 0.2 * easeOut(after / 0.6))
		if n ~= s.cut then
			s.cut = n
			bad(0.16, 0.85)
		end
	elseif s.style == "ambush" then
		side = 3.4 * (1 - easeOut(t / land))
		dist = s.near * (1.1 - 0.15 * easeOut(after / 0.4))
	end

	-- 2. the camera turns to it (the normal camera carries on from there afterwards)
	local look, right = s.dir, s.dir:Cross(UP)
	if s.style == "cctv" then
		look, right = c.CFrame.LookVector, c.CFrame.RightVector
	else
		local turn = s.style == "behind" and easeOut(t / land) or easeOut(t / 0.16)
		local rot = s.from:Lerp(CFrame.lookAt(Vector3.zero, s.dir), turn)
		if shaking() and s.hit then
			local a = math.exp(-after * 2.6) * (calm() and 1.2 or 3.2)
			rot *= CFrame.Angles(math.rad(math.sin(t * 61) * a), math.rad(math.sin(t * 47 + 1) * a), math.rad(math.sin(t * 39 + 2) * a * 1.3))
		end
		c.CFrame = CFrame.new(at) * rot
		c.FieldOfView = 70 - 13 * (s.hit and math.exp(-after * 2.2) or 0)
		local h = humanoid()
		if h then
			h.WalkSpeed = 0
		end
	end

	-- 3. put the creature so that its face is exactly there, whatever its pose does
	local eye = at + look * dist + right * side - UP * low
	local back = (at - eye) * (s.style == "cctv" and Vector3.one or FLAT)
	local root = CFrame.lookAt(Vector3.zero, back.Magnitude > 0.01 and back or -s.dir)
	s.rig.speed = 16
	s.rig:step(dt, root + (eye - root * s.rel))
	s.rel = s.rig.root:PointToObjectSpace(s.rig:facePoint())

	-- 4. light and lens
	s.lamp.CFrame = CFrame.new(at + look * 0.5 - UP * 0.9)
	local lit = t < land and (s.style == "face" and 0 or 0.7) or 2.3
	s.light.Brightness = lit * ((calm() or not s.hit or math.sin(t * 17) > -0.7) and 1 or 0.5)
	local k = s.hit and math.exp(-after * 2.4) or 0
	grade.Saturation = -0.55 * math.min(1, t / 0.1)
	grade.Contrast = 0.12 + 0.3 * k
	grade.Brightness = s.style == "face" and t < land and -0.75 or (calm() and 0 or 0.06 * k)
	blur.Size = s.hit and 16 * math.exp(-after * 9) or 0
end

-- ======================================================================================
-- chase, hits, and the small personal effects
-- ======================================================================================
local chaseSound: Sound? = nil
local function chase(on: boolean)
	if on and not chaseSound then
		chaseSound = Util.makeSound("ent_chase_loop", SoundService, { Looped = true, Volume = 0 })
		if chaseSound then
			chaseSound:Play()
			TweenService:Create(chaseSound, TweenInfo.new(0.5), { Volume = 0.55 }):Play()
		end
		TweenService:Create(edge, TweenInfo.new(0.6), { ImageTransparency = 0.25 }):Play()
	elseif not on and chaseSound then
		local s = chaseSound
		chaseSound = nil
		TweenService:Create(s, TweenInfo.new(1.6), { Volume = 0 }):Play()
		Debris:AddItem(s, 1.8)
		TweenService:Create(edge, TweenInfo.new(1.6), { ImageTransparency = 1 }):Play()
	end
end

local function hurt(d: any)
	krudo(d.down and 14 or 9)
	play("knock_heavy", 0.9, 0.7)
	hudFX("Shake", 0.6)
	daze = d.down and 6 or 4
	edge.ImageTransparency = 0
	TweenService:Create(edge, TweenInfo.new(daze), { ImageTransparency = chaseSound and 0.25 or 1 }):Play()
end

local flashUntil = 0
local flashBase: number? = nil
local function stepFlash()
	local holder = cam():FindFirstChild("HG_Flashlight")
	local spot = holder and holder:FindFirstChildOfClass("SpotLight")
	if not spot then
		return
	end
	if os.clock() < flashUntil then
		local full = flashBase or spot.Brightness
		flashBase = full
		local t = os.clock()
		if calm() then
			spot.Brightness = full * 0.2 -- dim instead of stuttering
		else
			local on = math.noise(t * 3.1, 3.7) + math.noise(t * 1.3, 9.1) * 0.6
			spot.Brightness = full * (on > -0.05 and 0.8 or 0.06)
		end
	elseif flashBase then
		spot.Brightness = flashBase
		flashBase = nil
	end
end

local fx: { [string]: (any) -> () } = {}
function fx.flashlight(sec: number)
	flashUntil = os.clock() + sec
	play("electric_buzz_loop", 0.12, 1.5, math.min(sec, 1.2))
end
function fx.shake(sec: number)
	if shaking() then
		hudFX("Shake", sec)
	end
end
function fx.static(sec: number)
	local s = play("radio_static_loop", 0.3, rng:NextNumber(0.85, 1.1), sec)
	if s and rng:NextNumber() < 0.5 then
		task.delay(sec * 0.3, function()
			play("ent_radio_other", 0.35, rng:NextNumber(0.8, 1))
		end)
	end
end
function fx.cctvGlitch(sec: number)
	bad(sec, 0.8)
	play("tv_static_loop", 0.35, 1, sec)
end
function fx.lost(on: boolean)
	lost = on == true
	player:SetAttribute("J_Lost", lost or nil) -- GuardClient: the marker points the wrong way meanwhile
end
function fx.smoke(at: Vector3)
	local p = Instance.new("Part")
	p.Size = Vector3.new(4, 7, 4)
	p.Transparency = 1
	ghost(p)
	p.Position = at
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(92, 90, 86))
	e.Lifetime = NumberRange.new(2.5, 4.5)
	e.Speed = NumberRange.new(1, 4)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Acceleration = Vector3.new(0, 0.8, 0)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-30, 30)
	e.Size = NumberSequence.new(3, 9)
	e.Transparency = NumberSequence.new(0.35, 1)
	e.Enabled = false
	e.Parent = p
	p.Parent = stage
	e:Emit(34)
	Debris:AddItem(p, 6)
end
-- a person's shadow crosses the ground in front of you. Nobody casts it
function fx.shadow()
	local char = player.Character
	local r = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local look = cam().CFrame.LookVector * FLAT
	if not char or not r or look.Magnitude < 0.05 then
		return
	end
	look = look.Unit
	local side = look:Cross(UP)
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = { stage, char }
	p.RespectCanCollide = true
	local bits: { { part: Part, along: number } } = {}
	for _, b in { { 0, 2.4, 1.5 }, { 1.9, 1.3, 1.0 }, { -2.0, 3.2, 0.9 } } do -- shoulders, head, legs: offset along, length, width
		local q = Instance.new("Part")
		q.Shape = Enum.PartType.Cylinder
		q.Size = Vector3.new(0.05, b[2], b[3])
		q.Color = Color3.new(0, 0, 0)
		q.Material = Enum.Material.SmoothPlastic
		q.Transparency = 1
		ghost(q)
		q.Parent = stage
		table.insert(bits, { part = q, along = b[1] })
	end
	local from = r.Position + look * 11 - side * 13
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 3.4 do
			local k = (os.clock() - t0) / 3.4
			for _, b in bits do
				local at = from + side * 26 * k + look * b.along
				local hit = workspace:Raycast(Vector3.new(at.X, r.Position.Y + 2, at.Z), Vector3.new(0, -9, 0), p)
				if hit and hit.Normal.Y > 0.7 then
					local z = hit.Normal:Cross(look).Unit
					b.part.CFrame = CFrame.fromMatrix(hit.Position + hit.Normal * 0.03, hit.Normal, z:Cross(hit.Normal), z)
					b.part.Transparency = 1 - 0.55 * math.sin(k * math.pi)
				else
					b.part.Transparency = 1
				end
			end
			RunService.Heartbeat:Wait()
		end
		for _, b in bits do
			b.part:Destroy()
		end
	end)
end

-- ======================================================================================
-- messages and the frame loop
-- ======================================================================================
local function clear()
	closeUI()
	held = false
	chase(false)
	fx.lost(false)
end

remote.OnClientEvent:Connect(function(kind: string, d: any, v: any)
	if kind == "scare" then
		startScare(d)
	elseif kind == "struggle" then
		held = true
		openUI(d.text, d.sec, d.need, function()
			remote:FireServer("press")
		end)
	elseif kind == "struggleEnd" then
		held = false
		closeUI()
		if d then
			play("stinger_soft", 0.4)
		end
	elseif kind == "offer" then
		openUI(d.text, d.sec, 1, function()
			remote:FireServer("act")
			closeUI()
		end)
	elseif kind == "offerEnd" then
		closeUI()
	elseif kind == "chase" then
		chase(d == true)
	elseif kind == "hurt" then
		hurt(d)
	elseif kind == "fx" then
		local fn = fx[d]
		if fn then
			fn(v)
		end
	elseif kind == "clear" then
		clear()
	end
end)

local function safely(dt: number)
	local ok, err = pcall(stepScare, dt)
	if not ok then
		warn("[J] jumpscare: " .. tostring(err))
		endScare()
	end
end

local swayT = 0
RunService:BindToRenderStep("J_Anomaly", Enum.RenderPriority.Camera.Value + 2, function(dt)
	stepViews(dt)
	stepFlash()
	if scare and scare.style ~= "cctv" then
		safely(dt)
	end
	if held then
		local h = humanoid()
		if h then
			h.WalkSpeed = 0
		end
	end
	-- unsteady after a hit, and while the Tikbalang has hold of the road
	if daze > 0 then
		daze -= dt
		if not scare then
			blur.Enabled = daze > 0
			blur.Size = math.max(0, daze) * 2.2
		end
	end
	if (daze > 0 or lost) and not inCCTV() and not scare and shaking() then
		swayT += dt
		local a = lost and 1.6 or math.min(daze, 2)
		cam().CFrame *= CFrame.Angles(math.rad(math.sin(swayT * 1.1) * a * 0.5), 0, math.rad(math.sin(swayT * 0.8) * a * 1.6))
	end
end)
-- the monitor's camera is placed on RenderStepped (CCTVClient), so that jumpscare follows it there
RunService.RenderStepped:Connect(function(dt)
	if scare and scare.style == "cctv" then
		safely(dt)
	end
end)

player.CharacterAdded:Connect(function()
	endScare()
	clear()
	daze = 0
end)
player:GetAttributeChangedSignal("J_InRun"):Connect(function()
	if player:GetAttribute("J_InRun") ~= true then
		clear()
	end
end)

-- testing in Studio without the server part: set the attribute J_ScareTest on the LocalPlayer to "Kapre lunge"
player:GetAttributeChangedSignal("J_ScareTest"):Connect(function()
	local kind, style = string.match(player:GetAttribute("J_ScareTest") or "", "^(%a+) (%a+)$")
	if kind and RunService:IsStudio() and C.Kinds[kind] and IMPACT[style] then
		startScare({ kind = kind, style = style, dur = 1.5 })
	end
end)
