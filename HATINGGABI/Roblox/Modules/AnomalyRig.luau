-- JATOT - draws and animates one anomaly on this client (ReplicatedStorage.Modules.AnomalyRig)
-- The models in ReplicatedStorage.AnomalyAssets are skinned meshes (Blender/Entities). Their poses are written here as code, in the
-- creature's own space, and go into Bone.Transform every frame, so an idle can breathe, a head can follow the player and a jumpscare can
-- keep the face exactly in front of this player's camera.
--
--   local r = AnomalyRig.new("Kapre", parent)
--   r:play("walk") | r:step(dt, rootCFrame) | r:facePoint() | r:fade(to, seconds) | r:Destroy()
--   r.lookAt = Vector3?     the head follows this point
--   r.speed = number        studs/s, sets the pace of the steps
--
-- Axes while reading the poses: the creature faces -Z. x+ swings a hanging limb forward and tilts a head up, a standing spine back;
-- y+ turns to its left; z+ lifts a limb outward (mirrored for the other side).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local sin, cos, abs, max, min, clamp, rad = math.sin, math.cos, math.abs, math.max, math.min, math.clamp, math.rad

local Rig = {}
Rig.__index = Rig

type Pose = { [string]: CFrame }

-- ---------------------------------------------------------------- pose helpers
local function A(x: number, y: number?, z: number?): CFrame
	return CFrame.Angles(rad(x), rad(y or 0), rad(z or 0))
end
local function both(P: Pose, bone: string, x: number, y: number?, z: number?)
	P[bone .. "R"] = A(x, -(y or 0), z) -- R is at +X
	P[bone .. "L"] = A(x, y, -(z or 0))
end
local function ease(k: number): number
	k = clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end
-- piecewise value over time: { t0, v0, t1, v1, ... }
local function key(t: number, list: { number }): number
	if t <= list[1] then
		return list[2]
	end
	for i = 3, #list, 2 do
		if t < list[i] then
			return list[i - 1] + (list[i + 1] - list[i - 1]) * ease((t - list[i - 2]) / (list[i] - list[i - 2]))
		end
	end
	return list[#list]
end
local function shake(t: number, s: number): number
	return (sin(t * 47 * s) + sin(t * 71 * s + 1.3)) * 0.5
end

-- the mouths are modelled half open: SHUT closes one, WIDE opens it as far as the skin allows
local SHUT = { Watcher = 12, LampWoman = 14, Manananggal = 10, Kapre = 9, Tikbalang = 10, OtherGuard = 2 }
local WIDE = { Watcher = -30, LampWoman = -26, Manananggal = -30, Kapre = -20, Tikbalang = -24, OtherGuard = -22 }

-- steps. ph = phase in radians, k = size of the stride
local function legs(P: Pose, ph: number, k: number, horse: boolean)
	for side, o in { L = 0, R = math.pi } do
		local a = ph + o
		local lift = max(0, cos(a)) -- the leg that travels forward bends
		P["UpperLeg" .. side] = A(sin(a) * 30 * k + lift * 14 * k)
		P["LowerLeg" .. side] = A(-(8 + lift * 46) * k)
		P["Foot" .. side] = A((horse and lift * 34 or lift * 16 - sin(a) * 8) * k)
		if horse then
			P["Hoof" .. side] = A(-lift * 30 * k)
		end
	end
end

-- ---------------------------------------------------------------- shared animations: fn(P, t, rig)
-- t = seconds since the animation started
local base = {}

function base.idle(P: Pose, t: number, r: any)
	local b = sin(t * 1.5)
	P.Spine = A(b * 0.8)
	P.Chest = A(b * 1.6, sin(t * 0.5) * 1.5)
	P.Neck = A(-b * 0.8)
	P.Head = A(0, sin(t * 0.37) * 3, sin(t * 0.23) * 4)
	P.Jaw = A(SHUT[r.kind])
	both(P, "UpperArm", b * 1.2, 0, sin(t * 0.8) * 1.5)
	both(P, "LowerArm", 3)
	both(P, "FingA", 6 + sin(t * 2.1) * 5)
end

function base.walk(P: Pose, t: number, r: any)
	local ph = r.phase
	local horse = r.kind == "Tikbalang"
	legs(P, ph, 0.85, horse)
	P.Hips = A(0, sin(ph) * 4) + Vector3.new(0, abs(cos(ph)) * 0.16 * r.h / 7, 0)
	P.Spine = A(-5, -sin(ph) * 5)
	P.Chest = A(-3, -sin(ph) * 4)
	P.Head = A(6, 0, sin(ph) * 3)
	P.Jaw = A(SHUT[r.kind] * 0.6)
	P.UpperArmL = A(-sin(ph) * 16, 0, -2)
	P.UpperArmR = A(sin(ph) * 16, 0, 2)
	both(P, "LowerArm", 12)
	both(P, "FingA", 10)
	local _ = t
end

function base.run(P: Pose, t: number, r: any)
	local ph = r.phase
	local horse = r.kind == "Tikbalang"
	legs(P, ph, 1.35, horse)
	P.Hips = A(-10, sin(ph) * 6) + Vector3.new(0, abs(cos(ph)) * 0.3 * r.h / 7, 0)
	P.Spine = A(-14, -sin(ph) * 7)
	P.Chest = A(-8, -sin(ph) * 6)
	P.Neck = A(14)
	P.Head = A(18, 0, sin(ph) * 5)
	P.Jaw = A(WIDE[r.kind] * (0.6 + 0.3 * sin(t * 9)))
	-- the arms reach for the player, one after the other
	P.UpperArmL = A(62 + sin(ph) * 26, 0, -8)
	P.UpperArmR = A(62 - sin(ph) * 26, 0, 8)
	P.LowerArmL = A(28 - sin(ph) * 18)
	P.LowerArmR = A(28 + sin(ph) * 18)
	both(P, "Hand", -22)
	both(P, "FingA", -14)
	both(P, "FingB", 24)
end

-- a blow: 0.35 s up, 0.18 s down
function base.attack(P: Pose, t: number, r: any)
	local up = key(t, { 0, 0, 0.35, 1, 0.53, 0, 0.9, 0 })
	local hit = key(t, { 0.35, 0, 0.53, 1, 0.75, 1, 1.2, 0 })
	P.Hips = A(-12 * hit)
	P.Spine = A(16 * up - 26 * hit)
	P.Chest = A(10 * up - 16 * hit)
	P.Head = A(-8 * up + 30 * hit)
	P.Jaw = A(WIDE[r.kind] * max(up, hit))
	both(P, "UpperArm", 150 * up + 74 * hit, 0, 16 * up)
	both(P, "LowerArm", 40 * up + 8 * hit)
	both(P, "Hand", 30 * up - 30 * hit)
	both(P, "FingA", -24 * up + 20 * hit)
end

-- in front of the camera: the head shakes, the jaw drops, the hands come up round the view
function base.scare(P: Pose, t: number, r: any)
	local k = key(t, { 0, 0, 0.10, 1 })
	local s = shake(t, 1) * k * r.shake
	P.Spine = A(-10 * k)
	P.Chest = A(-6 * k + s * 2)
	P.Neck = A(10 * k, s * 5)
	P.Head = A(8 * k + s * 4, shake(t + 5, 0.8) * 7 * k * r.shake, shake(t + 9, 0.6) * 12 * k * r.shake)
	P.Jaw = A(WIDE[r.kind] * k + s * 4)
	both(P, "UpperArm", 96 * k, -6, 26 * k)
	both(P, "LowerArm", 30 * k, 20 * k)
	both(P, "Hand", -34 * k + s * 8)
	both(P, "FingA", -22 * k)
	both(P, "FingB", 18 * k + s * 10)
end

-- it noticed: the head snaps round and tilts too far
function base.notice(P: Pose, t: number, r: any)
	base.idle(P, t, r)
	P.Head = A(-4, 0, key(t, { 0, 0, 0.16, 34, 1.4, 38 }))
	P.Jaw = A(key(t, { 0.5, SHUT[r.kind], 1.6, WIDE[r.kind] * 0.5 }))
	both(P, "FingA", key(t, { 0, 6, 0.5, -22 }))
end

-- sinks into the dark it came from
function base.vanish(P: Pose, t: number, r: any)
	base.idle(P, t, r)
	local k = ease(t / 0.8)
	P.Hips = A(-14 * k) + Vector3.new(0, -0.10 * r.h * k, 0)
	P.Spine = A(-22 * k)
	P.Head = A(-26 * k, 0, 20 * k)
end

-- ---------------------------------------------------------------- what makes each one itself
local own: { [string]: any } = { Watcher = {}, LampWoman = {}, Manananggal = {}, Kapre = {}, Tikbalang = {}, OtherGuard = {} }

-- Watcher: never breathes. It only twitches
function own.Watcher.idle(P: Pose, t: number, r: any)
	local tick = (t % 5.3) < 0.14 and 1 or 0
	P.Head = A(0, tick * 14, 9 + tick * 8)
	P.Jaw = A(SHUT.Watcher)
	both(P, "UpperArm", -2)
	both(P, "FingA", tick * -20)
	local _ = r
end
function own.Watcher.walk(P: Pose, t: number, r: any)
	base.walk(P, t, r)
	P.Head = A(0, 0, 10) -- the arms stay down and the head stays level: wrong for something that walks
	both(P, "UpperArm", -4)
	both(P, "LowerArm", 2)
end

-- Woman under the lamp: the dress and the hair hang and sway, the feet never show
local function cloth(P: Pose, t: number, k: number)
	P.Skirt1 = A(sin(t * 0.9) * 2 * k, 0, sin(t * 0.7) * 2 * k)
	P.Skirt2 = A(sin(t * 0.9 - 0.8) * 4 * k, 0, sin(t * 0.7 - 0.9) * 4 * k)
	P.HairB1 = A(sin(t * 0.8) * 2 * k)
	P.HairB2 = A(sin(t * 0.8 - 0.7) * 4 * k)
	P.HairF1 = A(sin(t * 0.7 + 1) * 2 * k)
end
function own.LampWoman.idle(P: Pose, t: number, r: any)
	base.idle(P, t, r)
	P.Neck = A(-10)
	P.Head = A(-16 + sin(t * 0.5) * 2, 0, sin(t * 0.31) * 7)
	cloth(P, t, 1)
end
function own.LampWoman.walk(P: Pose, t: number, r: any) -- she glides
	own.LampWoman.idle(P, t, r)
	cloth(P, t * 2, 2)
	P.Skirt1 = A(-8)
	P.Skirt2 = A(-12 + sin(t * 3) * 4)
end
function own.LampWoman.run(P: Pose, t: number, r: any)
	base.run(P, t, r)
	P.Hips = A(-16)
	P.Skirt1 = A(-16 + sin(t * 8) * 3)
	P.Skirt2 = A(-22 + sin(t * 8 - 1) * 7)
	P.HairB1 = A(-30 + sin(t * 9) * 6)
	P.HairB2 = A(-24 + sin(t * 9 - 1) * 9)
	P.HairF1 = A(-12)
end
function own.LampWoman.scare(P: Pose, t: number, r: any)
	base.scare(P, t, r)
	P.HairF1 = A(-10, shake(t, 0.5) * 10, 0)
	P.HairB1 = A(-16, shake(t, 0.7) * 14)
	P.HairB2 = A(-10, shake(t + 2, 0.7) * 20)
end

-- Manananggal: w = wing beats per second, up/down sizes in degrees
local function wings(P: Pose, t: number, w: number, size: number, sweep: number)
	local ph = t * w * math.pi * 2
	both(P, "Wing1", 0, sweep, 12 + sin(ph) * size)
	both(P, "Wing2", 0, sweep * 0.5, sin(ph - 0.8) * size * 0.7)
	both(P, "Wing3", 0, sweep * 0.3, sin(ph - 1.5) * size * 0.8)
	return sin(ph)
end
local function trail(P: Pose, t: number, x: number) -- the roots and cloth that hang where the body ends, the hair, the tongue
	P.Root1 = A(x + sin(t * 2.1) * 6, 0, sin(t * 1.7) * 5)
	P.Root2 = A(x * 1.2 + sin(t * 2.1 - 0.9) * 11, 0, sin(t * 1.7 - 0.9) * 9)
	P.HairB1 = A(-x * 0.5 + sin(t * 2.6) * 5)
	P.Tongue1 = A(sin(t * 3) * 6, sin(t * 2.3) * 8)
	P.Tongue2 = A(sin(t * 3 - 1) * 12, sin(t * 2.3 - 1) * 14)
end
function own.Manananggal.idle(P: Pose, t: number, r: any) -- hangs in the air upright
	local b = wings(P, t, 1.25, 26, 8)
	P.Hips = A(-12) + Vector3.new(0, -b * 0.35, 0)
	P.Head = A(8, sin(t * 0.6) * 12, sin(t * 0.4) * 10)
	P.Jaw = A(SHUT.Manananggal * 0.5)
	both(P, "UpperArm", 18 + sin(t * 1.3) * 5, 0, 10)
	both(P, "LowerArm", 34)
	both(P, "Hand", -20)
	both(P, "FingA", -8 + sin(t * 2.2) * 8)
	trail(P, t, 6)
	local _ = r
end
function own.Manananggal.walk(P: Pose, t: number, r: any) -- circles: body laid forward, the head keeps looking down at you
	own.Manananggal.idle(P, t, r)
	local b = wings(P, t, 1.05, 30, 14)
	P.Hips = A(-46) + Vector3.new(0, -b * 0.5, 0)
	P.Neck = A(22)
	P.Head = A(22, 0, sin(t * 0.7) * 8)
	trail(P, t, 22)
end
function own.Manananggal.run(P: Pose, t: number, r: any) -- the dive: wings back, claws first
	wings(P, t, 3.2, 8, 44)
	P.Hips = A(-84)
	P.Neck = A(34)
	P.Head = A(36, 0, shake(t, 0.3) * 4)
	P.Jaw = A(WIDE.Manananggal)
	both(P, "UpperArm", 146 + sin(t * 14) * 8, 0, 8)
	both(P, "LowerArm", 18)
	both(P, "Hand", -26)
	both(P, "FingA", -26)
	trail(P, t * 3, 26)
	local _ = r
end
function own.Manananggal.attack(P: Pose, t: number, r: any)
	base.attack(P, t, r)
	wings(P, t, 2.2, 34, 4)
	trail(P, t * 2, 10)
end
function own.Manananggal.scare(P: Pose, t: number, r: any)
	base.scare(P, t, r)
	wings(P, t, 2.6, 24, -24) -- the wings close round you
	trail(P, t * 3, 6)
	P.Tongue1 = A(-10 + shake(t, 0.5) * 14, shake(t + 1, 0.4) * 20)
	P.Tongue2 = A(16 + shake(t + 2, 0.5) * 22, shake(t, 0.4) * 26)
end
function own.Manananggal.vanish(P: Pose, t: number, r: any)
	own.Manananggal.idle(P, t, r)
	wings(P, t, 2.4, 40, 10)
end

-- Kapre: slow and heavy. While it watches, a hand goes to the tabako
function own.Kapre.idle(P: Pose, t: number, r: any)
	base.idle(P, t * 0.7, r)
	P.Spine = A(-10)
	P.Chest = A(-7 + sin(t) * 1.6)
	P.Neck = A(6)
	local puff = key(t % 9, { 4.2, 0, 5.2, 1, 6.6, 1, 7.6, 0 })
	P.UpperArmR = A(46 * puff, 22 * puff, 2)
	P.LowerArmR = A(6 + 104 * puff, 20 * puff)
	P.Head = A(7 + 3 * puff, sin(t * 0.3) * 4, 0)
	P.Jaw = A(SHUT.Kapre - 5 * puff)
end
function own.Kapre.walk(P: Pose, t: number, r: any)
	base.walk(P, t, r)
	P.Spine = A(-12, -sin(r.phase) * 8, sin(r.phase) * 5)
	both(P, "LowerArm", 8)
end
function own.Kapre.scare(P: Pose, t: number, r: any) -- bends down to you, then roars
	base.scare(P, t, r)
	local k = key(t, { 0, 0, 0.16, 1 })
	P.Hips = A(-16 * k)
	P.Spine = A(-26 * k)
	P.Chest = A(-16 * k)
	P.Neck = A(26 * k)
	both(P, "UpperArm", 70 * k, 0, 40 * k)
end

-- Tikbalang: the mane and the tail, hooves that cannot stand still, a laugh that shakes the shoulders
local function tail(P: Pose, t: number, k: number)
	P.Tail1 = A(-8 * k + sin(t * 2.2) * 5, 0, sin(t * 1.4) * 16)
	P.Tail2 = A(-6 * k + sin(t * 2.2 - 0.8) * 9, 0, sin(t * 1.4 - 0.8) * 24)
end
function own.Tikbalang.idle(P: Pose, t: number, r: any)
	base.idle(P, t, r)
	tail(P, t, 1)
	local toss = key(t % 6, { 0, 0, 0.25, 1, 0.6, 0.2, 0.9, 1, 1.4, 0 })
	P.Head = A(toss * 14, 0, sin(t * 0.5) * 6)
	P.Neck = A(toss * 8)
	local paw = key((t + 2) % 7, { 0, 0, 0.3, 1, 0.6, 0, 0.9, 1, 1.2, 0 })
	P.UpperLegR = A(paw * 24)
	P.LowerLegR = A(-paw * 40)
end
function own.Tikbalang.walk(P: Pose, t: number, r: any)
	base.walk(P, t, r)
	tail(P, t * 2, 1.5)
end
function own.Tikbalang.run(P: Pose, t: number, r: any)
	base.run(P, t, r)
	tail(P, t * 3, 5)
end
function own.Tikbalang.scare(P: Pose, t: number, r: any) -- a long face: lifted and turned a little, so an eye and the teeth show
	base.scare(P, t, r)
	local k = key(t, { 0, 0, 0.12, 1 })
	local s = shake(t, 1) * k * r.shake
	P.Neck = A(16 * k, 10 * k + s * 4)
	P.Head = A(24 * k + s * 4, 20 * k + shake(t + 5, 0.8) * 7 * k * r.shake, shake(t + 9, 0.6) * 11 * k * r.shake)
	tail(P, t * 3, 2)
end
function own.Tikbalang.notice(P: Pose, t: number, r: any) -- the laugh
	own.Tikbalang.idle(P, t, r)
	local h = abs(sin(t * 9))
	P.Chest = A(6 + h * 5)
	P.Head = A(16 + h * 8, 0, 8)
	P.Jaw = A(WIDE.Tikbalang * (0.35 + 0.65 * h))
	both(P, "UpperArm", 4, 0, 8 + h * 4)
end

-- Other Guard: only a head on a guard's body (the body uses the normal R15 animations)
function own.OtherGuard.idle(P: Pose, t: number, r: any)
	P.Head = A(0, 0, sin(t * 0.8) * 5 + ((t % 2.7) < 0.1 and 16 or 0))
	P.Jaw = A(0)
	local _ = r
end
function own.OtherGuard.scare(P: Pose, t: number, r: any)
	local k = key(t, { 0, 0, 0.08, 1 })
	P.Neck = A(0, shake(t, 0.9) * 8 * k * r.shake)
	P.Head = A(shake(t + 3, 1) * 5 * r.shake, 0, shake(t, 0.7) * 22 * k * r.shake)
	P.Jaw = A(WIDE.OtherGuard * k)
end
own.OtherGuard.run = own.OtherGuard.scare
own.OtherGuard.walk = own.OtherGuard.idle

-- how quickly the bones follow a new pose (bigger = snappier)
local SNAP = { scare = 32, attack = 26, run = 16, notice = 14, walk = 10, idle = 6, vanish = 9 }
local STRIDE = { Watcher = 5.2, LampWoman = 3.6, Kapre = 7.5, Tikbalang = 6.4, Manananggal = 6, OtherGuard = 4 } -- studs per full cycle / 2

-- ---------------------------------------------------------------- the rig
function Rig.has(kind: string): boolean
	local f = ReplicatedStorage:FindFirstChild("AnomalyAssets")
	return f ~= nil and f:FindFirstChild(kind) ~= nil
end

function Rig.new(kind: string, parent: Instance): any
	local f = ReplicatedStorage:FindFirstChild("AnomalyAssets")
	local template = f and f:FindFirstChild(kind) :: Model?
	if not template then
		warn("[J] no anomaly model " .. kind)
		return nil
	end
	local m = (template :: Model):Clone()
	local pivot = m:GetPivot()
	local self = setmetatable({
		kind = kind, model = m, anim = "idle", t = math.random() * 4, phase = 0, speed = 0, shake = 1, lookAt = nil, transparency = 0,
		h = m:GetAttribute("Height") or 7, face = m:GetAttribute("Face") or Vector3.new(0, 6, 0), order = {}, bones = {}, world = {}, glow = {}, root = pivot, done = false,
	}, Rig)
	-- bones, parents first
	local function walk(inst: Instance, parentName: string?)
		for _, c in inst:GetChildren() do
			if c:IsA("Bone") then
				local rest = pivot:ToObjectSpace(c.WorldCFrame)
				local R = rest.Rotation
				self.bones[c.Name] = { bone = c, parent = parentName, pos = rest.Position, R = R, Ri = R:Inverse(), cur = CFrame.identity }
				table.insert(self.order, c.Name)
				walk(c, c.Name)
			elseif c:IsA("BasePart") or c:IsA("Model") then
				walk(c, parentName)
			end
		end
	end
	walk(m, nil)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			local at = d:GetAttribute("Glow") -- an eye or the tabako: stays on its bone
			if at then
				table.insert(self.glow, { part = d, at = d:GetAttribute("At"), bone = at, light = d:FindFirstChildWhichIsA("Light") })
			end
		end
	end
	m.Parent = parent
	self:step(0, pivot)
	return self
end

function Rig:play(anim: string)
	if self.anim ~= anim then
		self.anim = anim
		self.t = 0
	end
end

function Rig:step(dt: number, root: CFrame)
	if self.done then
		return
	end
	self.root = root
	self.t += dt
	self.phase += dt * self.speed / (STRIDE[self.kind] * self.h / 7) * math.pi
	local P: Pose = {}
	local fn = own[self.kind][self.anim] or base[self.anim] or own[self.kind].idle or base.idle
	fn(P, self.t, self)
	-- the head follows the player, as far as a neck goes (and a little further)
	local look = self.lookAt
	if look and self.bones.Head then
		local to = root:PointToObjectSpace(look) - self.face
		local yaw = clamp(math.deg(math.atan2(-to.X, -to.Z)), -82, 82)
		local pitch = clamp(math.deg(math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z))), -40, 40)
		P.Neck = A(pitch * 0.35, yaw * 0.4) * (P.Neck or CFrame.identity)
		P.Head = A(pitch * 0.65, yaw * 0.6) * (P.Head or CFrame.identity)
	end
	local k = dt == 0 and 1 or 1 - math.exp(-dt * (SNAP[self.anim] or 8))
	for _, name in self.order do
		local b = self.bones[name]
		b.cur = b.cur:Lerp(P[name] or CFrame.identity, k)
		b.bone.Transform = b.Ri * b.cur * b.R
		-- the same movement in the creature's space, for the eyes and the camera
		local local_ = CFrame.new(b.pos) * b.cur * CFrame.new(-b.pos)
		self.world[name] = b.parent and self.world[b.parent] * local_ or local_
	end
	self.model:PivotTo(root)
	for _, g in self.glow do
		local w = self.world[g.bone] or CFrame.identity
		g.part.CFrame = root * (w * g.at)
	end
end

-- where a point of the rest pose is now, moving with a bone
function Rig:point(bone: string, at: Vector3): Vector3
	return self.root * ((self.world[bone] or CFrame.identity) * at)
end
function Rig:facePoint(): Vector3
	return self:point("Head", self.face)
end

function Rig:set(transparency: number)
	self.transparency = transparency
	for _, d in self.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = transparency
		elseif d:IsA("Light") then
			d.Enabled = transparency < 0.6
		elseif d:IsA("ParticleEmitter") then
			d.Enabled = transparency < 0.6
		end
	end
end

function Rig:fade(to: number, seconds: number)
	for _, d in self.model:GetDescendants() do
		if d:IsA("BasePart") then
			TweenService:Create(d, TweenInfo.new(seconds), { Transparency = to }):Play()
		elseif d:IsA("Light") or d:IsA("ParticleEmitter") then
			(d :: any).Enabled = to < 0.6
		end
	end
	self.transparency = to
end

function Rig:Destroy()
	self.done = true
	self.model:Destroy()
end

local _ = min
return Rig
