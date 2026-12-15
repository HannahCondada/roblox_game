-- JATOT - the two restricted rooms and the rear gate (ServerScriptService.GuardSystems.GuardDoors)
-- The Guard carries the security keys: locked rooms open only for the Guard. During a power failure everybody may
-- enter (Doors.everyone). When nobody plays the Guard, nothing is locked.

local TweenService = game:GetService("TweenService")

local Kit = require(script.Parent:WaitForChild("GuardKit"))

local Doors = {}
Doors.all = {} :: { [string]: any }
Doors.everyone = false

local function leaves(model: Instance): { Model }
	local out = {}
	for _, d in model:GetChildren() do
		if d:IsA("Model") and d:GetAttribute("ClosedCF") then
			table.insert(out, d)
		end
	end
	return out
end

local function collide(d: any, on: boolean)
	for _, l in d.leaves do
		for _, p in l:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("LeafCollider") then
				p.CanCollide = on
			end
		end
	end
end

local function pose(d: any, a: number)
	d.alpha = a
	for _, l in d.leaves do
		local closed = l:GetAttribute("ClosedCF") :: CFrame
		l:PivotTo(closed * CFrame.Angles(0, math.rad((l:GetAttribute("OpenAngle") :: number) * a), 0))
	end
end

local function label(d: any)
	local pp = d.handle and d.handle.prompt
	if pp then
		pp.ActionText = d.locked and "Buksan gamit ang susi [Unlock]" or d.open and "Isara [Close]" or "Buksan [Open]"
		pp.HoldDuration = d.locked and 0.6 or 0
	end
end

function Doors.setLocked(id: string, on: boolean)
	local d = Doors.all[id]
	d.locked = on
	if d.padlock then
		for _, p in d.padlock:GetDescendants() do
			if p:IsA("BasePart") then
				p.Transparency = on and 0 or 1
			end
		end
	end
	label(d)
end

-- amount: 1 = wide open, less = ajar
function Doors.set(id: string, open: boolean, amount: number?, quiet: boolean?)
	local d = Doors.all[id]
	d.open = open
	d.token += 1
	local my = d.token
	if open then
		Doors.setLocked(id, false)
	end
	label(d)
	collide(d, false)
	local v = Instance.new("NumberValue")
	v.Value = d.alpha
	v.Changed:Connect(function(a)
		if d.token == my then
			pose(d, a)
		end
	end)
	local tw = TweenService:Create(v, TweenInfo.new(0.9, Enum.EasingStyle.Sine), { Value = open and (amount or 1) or 0 })
	tw.Completed:Once(function()
		v:Destroy()
		if d.token == my then
			pose(d, open and (amount or 1) or 0)
			collide(d, not open) -- an open leaf never blocks the way
			if not open and not quiet then
				Kit.sound("door_glass_shut", d.at, { Volume = 0.6, PlaybackSpeed = 0.6, RollOffMaxDistance = 60 })
			end
		end
	end)
	tw:Play()
	if not quiet then
		Kit.sound("door_creak", d.at, { Volume = 0.7, PlaybackSpeed = 0.8, RollOffMaxDistance = 70 })
	end
end

-- something pulls at it from the other side
function Doors.rattle(id: string, times: number)
	local d = Doors.all[id]
	if d.open then
		return
	end
	local my = d.token
	for _ = 1, times do
		if d.token ~= my then
			return
		end
		Kit.sound("metal_rattle", d.at, { Volume = 0.9, PlaybackSpeed = Kit.rng:NextNumber(0.85, 1.1), RollOffMaxDistance = 90 })
		for i = 1, 4 do
			if d.token ~= my then
				return
			end
			pose(d, i % 2 == 0 and 0 or 0.035)
			task.wait(0.07)
		end
		task.wait(Kit.rng:NextNumber(0.3, 0.8))
	end
	if d.token == my then
		pose(d, 0)
	end
end

-- a task shows its own prompts at this door, so the everyday one steps aside
function Doors.suspend(id: string, on: boolean)
	local d = Doors.all[id]
	if d.handle then
		d.handle:show(not on)
	end
end

function Doors.reset()
	Doors.everyone = false
	local filled = Kit.guard() ~= nil
	for id, d in Doors.all do
		d.open = false
		d.token += 1
		pose(d, 0)
		collide(d, true)
		Doors.setLocked(id, filled or id == "RearGate")
		Doors.suspend(id, false)
	end
end

function Doors.init()
	local function add(id: string, name: string, model: Instance, at: Vector3, padlock: Instance?)
		local d: any = { id = id, name = name, leaves = leaves(model), at = at, open = false, locked = false, alpha = 0, token = 0, padlock = padlock }
		Doors.all[id] = d
		d.handle = Kit.prompt({
			at = at,
			action = "Buksan [Open]",
			object = name,
			who = "Any",
			dist = 7,
			fn = function(p: Player)
				if d.locked and not Doors.everyone and Kit.guard() ~= nil and not Kit.isGuard(p) then
					Kit.sound("knock", at, { Volume = 0.5, PlaybackSpeed = 1.3 })
					Kit.notice(p, "Naka-lock. Nasa Guard ang susi. [Locked. The Guard has the key.]", 3)
					return
				end
				if d.locked then
					Kit.sound("keys_jingle", at, { Volume = 0.6, RollOffMaxDistance = 40 })
				end
				local closing = d.open
				Doors.set(id, not d.open)
				if closing and Kit.isGuard(p) and not Doors.everyone then
					task.delay(1, function()
						if not d.open then
							Doors.setLocked(id, true) -- the Guard locks up behind them
						end
					end)
				end
			end,
		})
	end
	local rooms = Kit.root.Rooms
	add("ElectricalRoom", "Main Electrical Room", rooms.ElectricalRoom, (rooms.ElectricalRoom:GetPivot() * CFrame.new(-1.2, 3.6, -6.5)).Position)
	add("GeneratorRoom", "Generator Room", rooms.GeneratorRoom, (rooms.GeneratorRoom:GetPivot() * CFrame.new(-6.9, 3.6, -7.7)).Position)
	local gate = Kit.root.Gate.RearGate
	add("RearGate", "Likod na gate [Rear gate]", gate, Vector3.new(-1, 3.6, 73.5), gate.Padlock)
end

return Doors
