-- JATOT - one tool per role during survival (ServerStorage.J_Lib.RoleTools)
--   Cashier  "lock"  locks (and shuts) the door nearest Miguel for LOCK_SECONDS; a door shut on him stuns him
--   Pumper   "lure"  starts the big bike: he goes to it and stays for LURE_SECONDS
--   Rider    "exit"  opens the gate farthest from him for EXIT_OPEN_SECONDS and outlines it for everyone
--   Guard    "keys"  locks/unlocks the office and storage; plus the flashlight: battery, and a beam held on him stuns
-- An unfilled role's tool is a pickup at the counter (one charge) so solo/duo runs still have every tool.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local T = require(Modules.SurvivalTuning)
local Remotes = require(Modules.Remotes)
local Roles = require(Modules.Roles)
local Util = require(Modules.Util)
local Run = require(script.Parent.Run)
local Station = require(script.Parent.Station)
local AI = require(script.Parent.MiguelAI)
local Analytics = require(script.Parent.Analytics)

local SurvivalRE = Remotes.get("Survival")
local signal = ServerStorage:WaitForChild("HG_Signal") :: BindableEvent

local RT = {}

local TOOL = {
	Cashier = { action = "lock", label = "I-lock ang pinto [Lock door]", cd = T.LOCK_COOLDOWN },
	Pumper = { action = "lure", label = "Paandarin ang bike [Lure]", cd = T.LURE_COOLDOWN },
	Rider = { action = "exit", label = "Buksan ang exit [Open exit]", cd = T.LURE_COOLDOWN },
	Guard = { action = "keys", label = "Susi [Keys]", cd = 2 },
}
local ACTION_ROLE = { lock = "Cashier", lure = "Pumper", exit = "Rider", keys = "Guard" }

local active = false
local cooldownUntil: { [string]: number } = {} -- per role (shared by owner and pickup holder)
local extra: { [Player]: string } = {} -- one-use pickup charges
local battery: { [Player]: number } = {}
local beamOn: { [Player]: number } = {}
local lastFlash: { [Player]: { on: boolean, look: Vector3, t: number } } = {}
local stunReadyAt = 0
local roomsLocked = false
local cleanup: { Instance } = {}
local doorLockedAt: { [Instance]: boolean } = {}

local function stationRoot(): Instance?
	return workspace:FindFirstChild("JATOT")
end

local function doors(): { Model }
	local out = {}
	for _, root in { workspace:FindFirstChild("Map"), stationRoot() } do
		if root then
			for _, d in root:GetDescendants() do
				if d:IsA("Model") and d:GetAttribute("Interact") == "Door" then
					table.insert(out, d)
				end
			end
		end
	end
	return out
end

local function roleFor(p: Player): string?
	return extra[p] or Run.roleOf(p)
end

function RT.push(p: Player)
	if not active or not Run.inRun(p) then
		SurvivalRE:FireClient(p, "tool", nil)
		return
	end
	local role = roleFor(p)
	local t = role and TOOL[role]
	if not t then
		SurvivalRE:FireClient(p, "tool", nil)
		return
	end
	local label = t.label
	if extra[p] then
		label = "★ " .. label
	end
	if role == "Guard" and Run.roleOf(p) == "Guard" then
		label = string.format("%s · %s · 🔦%d%%", label, roomsLocked and "naka-lock" or "bukas", math.floor(((battery[p] or T.FLASH_BATTERY) / T.FLASH_BATTERY) * 100))
	end
	SurvivalRE:FireClient(p, "tool", { action = t.action, label = label, cooldown = math.max(0, (cooldownUntil[role :: string] or 0) - os.clock()) })
end

local function pushAll()
	for _, p in Run.players do
		RT.push(p)
	end
end

local function lockDoor(d: Model, sec: number)
	d:SetAttribute("J_Locked", true)
	doorLockedAt[d] = true
	if d:GetAttribute("J_Open") then
		signal:Fire("J_ForceDoor", d, false)
	end
	task.delay(sec, function()
		if doorLockedAt[d] and not (d:GetAttribute("J_Lockable") and roomsLocked) then
			d:SetAttribute("J_Locked", nil)
			doorLockedAt[d] = nil
		end
	end)
end

local actions = {}

function actions.lock(p: Player): boolean
	local mpos = AI.position()
	if not mpos then
		Run.say("Wala pa siya. [He's not here yet.]", 3, p)
		return false
	end
	local best, bd = nil, 45
	for _, d in doors() do
		local dist = (d:GetPivot().Position - mpos).Magnitude
		if dist < bd then
			best, bd = d, dist
		end
	end
	if not best then
		Run.say("Walang pinto malapit sa kanya. [No door near him.]", 3, p)
		return false
	end
	lockDoor(best, T.LOCK_SECONDS)
	if bd < 6 then
		AI.stun(T.DOOR_STUN)
	end
	AI.noise(best:GetPivot().Position, T.HEAR_DOOR)
	Run.say(string.format("Na-lock ang %s. [Locked the %s.]", best.Name, best.Name), 3, p)
	return true
end

function actions.lure(p: Player): boolean
	local bike: Model? = nil
	local root = stationRoot()
	if root then
		for _, d in root:GetDescendants() do
			if d:IsA("Model") and d.Name == "BigBike" then
				bike = d
				break
			end
		end
	end
	if not bike then
		return false
	end
	local pos = bike:GetPivot().Position
	AI.lure(pos + Vector3.new(0, 0, 4), T.LURE_SECONDS)
	AI.noise(pos, T.HEAR_TOOL)
	local s = Station.loop("motorcycle_passby", pos, 0.9, 0.55)
	for _, d in bike:GetDescendants() do
		if d:IsA("SpotLight") then
			d.Enabled = true
		end
	end
	task.delay(T.LURE_SECONDS, function()
		if s and s.Parent then
			(s.Parent :: Instance):Destroy()
		end
		if bike and bike.Parent then
			for _, d in bike:GetDescendants() do
				if d:IsA("SpotLight") then
					d.Enabled = false
				end
			end
		end
	end)
	Run.say("Umaandar ang big bike… [The big bike is running…]", 3)
	return true
end

function actions.exit(p: Player): boolean
	local mpos = AI.position() or Vector3.zero
	local best, bd = nil, -1
	for _, g in CollectionService:GetTagged("J_Shutter") do
		if g:IsA("Model") and g:GetAttribute("J_Kind") == "gate" then
			local d = (g:GetPivot().Position - mpos).Magnitude
			if d > bd then
				best, bd = g, d
			end
		end
	end
	if not best then
		return false
	end
	local gate = best :: Model
	Station.shutter(gate, false, 1.2)
	-- the outer wall still holds them in the station grounds; the gate leads to the outer lane
	Run.fire(SurvivalRE, "exitOutline", gate)
	Run.say(string.format("<font color=\"#7ee0a0\">Bukas ang %s nang %ds!</font> [%s open for %ds!]", gate.Name, T.EXIT_OPEN_SECONDS, gate.Name, T.EXIT_OPEN_SECONDS), 4)
	task.delay(T.EXIT_OPEN_SECONDS, function()
		if active then
			Station.shutter(gate, true, 0.6)
		end
		Run.fire(SurvivalRE, "exitOutline", nil)
	end)
	return true
end

function actions.keys(p: Player): boolean
	roomsLocked = not roomsLocked
	for _, d in doors() do
		if d:GetAttribute("J_Lockable") then
			if roomsLocked then
				d:SetAttribute("J_Locked", true)
				doorLockedAt[d] = true
				if d:GetAttribute("J_Open") then
					signal:Fire("J_ForceDoor", d, false)
				end
			else
				d:SetAttribute("J_Locked", nil)
				doorLockedAt[d] = nil
			end
		end
	end
	Run.say(roomsLocked and "Naka-lock na ang opisina at bodega. [Office and storage locked.]" or "Bukas na ang opisina at bodega. [Office and storage unlocked.]", 3)
	return true
end

function RT.use(p: Player, action: any)
	if not active or not Run.inRun(p) or p:GetAttribute("J_Downed") or type(action) ~= "string" then
		return
	end
	local role = roleFor(p)
	if not role or ACTION_ROLE[action] ~= role then
		return
	end
	-- a non-Guard can't toggle keys with a pickup... yes they can: pickups give the full tool, one charge
	if os.clock() < (cooldownUntil[role] or 0) then
		return
	end
	local ok = actions[action](p)
	if ok then
		cooldownUntil[role] = os.clock() + TOOL[role].cd
		Analytics.event(p, "tool_used", Run.elapsed(), { tool = action, role = Run.roleOf(p) or "?" })
		Run.log("tool " .. action .. " by " .. p.Name)
		if extra[p] then
			extra[p] = nil
		end
	end
	pushAll()
end

-- Guard flashlight reports from the client every 0.25 s while on
function RT.flash(p: Player, on: any, look: any)
	if not active or Run.roleOf(p) ~= "Guard" or type(on) ~= "boolean" then
		return
	end
	if typeof(look) ~= "Vector3" or look.Magnitude < 0.5 then
		look = Vector3.new(0, 0, -1)
	end
	lastFlash[p] = { on = on, look = (look :: Vector3).Unit, t = os.clock() }
end

local function tickFlash(dt: number)
	for _, p in Run.players do
		if Run.roleOf(p) == "Guard" then
			local b = battery[p] or T.FLASH_BATTERY
			local f = lastFlash[p]
			local on = f ~= nil and f.on and os.clock() - f.t < 1 and not p:GetAttribute("J_FlashDead")
			if on then
				b = math.max(0, b - dt)
				if b <= 0 then
					p:SetAttribute("J_FlashDead", true)
					Run.say("Ubos na ang baterya. [The battery's dead.]", 3, p)
				end
				-- beam on Miguel?
				local mpos = AI.position()
				local r = Run.root(p)
				if mpos and r and f then
					local to = mpos - r.Position
					if to.Magnitude < 32 and to.Unit:Dot(f.look) > 0.92 then
						beamOn[p] = (beamOn[p] or 0) + dt
						if beamOn[p] >= T.FLASH_STUN_AFTER and os.clock() >= stunReadyAt then
							AI.stun(T.FLASH_STUN)
							stunReadyAt = os.clock() + T.FLASH_STUN_COOLDOWN
							beamOn[p] = 0
							Analytics.event(p, "flash_stun", Run.elapsed(), {})
						end
					else
						beamOn[p] = 0
					end
				end
			else
				b = math.min(T.FLASH_BATTERY, b + T.FLASH_RECHARGE * dt)
				beamOn[p] = 0
				if p:GetAttribute("J_FlashDead") and b > T.FLASH_BATTERY * 0.25 then
					p:SetAttribute("J_FlashDead", nil)
				end
			end
			battery[p] = b
			p:SetAttribute("J_FlashBattery", math.floor(b / T.FLASH_BATTERY * 100)) -- read by GuardClient
		end
	end
end

-- a locked door holds him back (he walks through closed doors otherwise)
local function tickDoors()
	local mpos = AI.position()
	local m = AI.model()
	if not mpos or not m then
		return
	end
	for d in doorLockedAt do
		if d.Parent and d:GetAttribute("J_Locked") then
			local dp = (d :: Model):GetPivot().Position
			local flat = Vector3.new(mpos.X - dp.X, 0, mpos.Z - dp.Z)
			if flat.Magnitude < 3.2 and math.abs(mpos.Y - dp.Y) < 8 then
				local push = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(0, 0, 1)
				m:PivotTo(CFrame.new(mpos + push * 3.5) * (m:GetPivot().Rotation))
				AI.stun(1.5)
				Util.playAt("knock_heavy", dp, { Volume = 0.8, PlaybackSpeed = 0.9 })
			end
		end
	end
end

local function spawnPickups()
	for i, role in Run.unfilled do
		local at = Run.anchor("J_CounterClue_" .. i)
		if at then
			local part = Instance.new("Part")
			part.Name = "J_ToolPickup_" .. role
			part.Size = Vector3.new(1, 0.5, 1)
			part.Anchored = true
			part.CanCollide = false
			part.Material = Enum.Material.Neon
			part.Color = Roles.color(role)
			part.CFrame = at.CFrame * CFrame.new(0, 0.6, 0)
			part.Parent = Station.temp()
			local att = Instance.new("Attachment")
			att.Parent = part
			local pp = Instance.new("ProximityPrompt")
			pp.ActionText = "Kunin [Take]"
			pp.ObjectText = Roles.def[role].toolText
			pp.HoldDuration = 0.5
			pp.MaxActivationDistance = 8
			pp.RequiresLineOfSight = false
			pp.Style = Enum.ProximityPromptStyle.Custom
			pp.Parent = att
			pp.Triggered:Connect(function(p)
				if not Run.inRun(p) or extra[p] then
					return
				end
				extra[p] = role
				part:Destroy()
				Run.say(string.format("Nakuha mo ang gamit ng %s (isang beses). [You took the %s's tool, one use.]", Roles.def[role].label, Roles.def[role].label), 4, p)
				RT.push(p)
			end)
			table.insert(cleanup, part)
		end
	end
end

function RT.begin()
	RT.stop()
	active = true
	cooldownUntil = {}
	extra = {}
	battery = {}
	beamOn = {}
	lastFlash = {}
	roomsLocked = false
	stunReadyAt = 0
	spawnPickups()
	pushAll()
	task.spawn(function()
		local last = os.clock()
		local pushT = 0
		while active do
			task.wait(0.2)
			local now = os.clock()
			local dt = now - last
			last = now
			local ok, err = pcall(function()
				tickFlash(dt)
				tickDoors()
			end)
			if not ok then
				warn("[J] RoleTools: " .. tostring(err))
			end
			pushT += dt
			if pushT >= 1 then
				pushT = 0
				pushAll()
			end
		end
	end)
end

function RT.stop()
	active = false
	for _, i in cleanup do
		i:Destroy()
	end
	cleanup = {}
	for d in doorLockedAt do
		if d.Parent then
			d:SetAttribute("J_Locked", nil)
		end
	end
	doorLockedAt = {}
	roomsLocked = false
	for _, p in Run.players do
		p:SetAttribute("J_FlashDead", nil)
		SurvivalRE:FireClient(p, "tool", nil)
	end
	Run.fire(SurvivalRE, "exitOutline", nil)
end

return RT
