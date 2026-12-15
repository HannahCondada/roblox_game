-- JATOT - the Guard role (ServerScriptService.GuardSystems.GuardService)
-- Starts and stops the Guard systems with the shift and routes the one RemoteEvent "Guard".
--
-- server -> client: tasks, alert, taskDone, radio, ask, askClose, repairOpen, repairUpdate, repairClose, power, outage
-- client -> server: hello | repair (session, a, b) | leave | answer (taskId, option) | radio (line id) | cam (index, 0 = closed)
--
-- Studio testing (Config.J.DEBUG only): set workspace attribute J_GuardDebug on the SERVER during a shift to
--   "outage"            start the power failure now
--   "task:<kind>"       start one task (kinds are the keys of GuardConfig.Tasks, e.g. "task:light")
--   "anomaly:<Kind> <tier>"  one encounter, e.g. "anomaly:Kapre attack" (tiers: sight, warn, attack)
--   "scare:<name>"      play one scare on the Guard (behind, figure, voice, knock, scratch, name, rattle, otherlight)

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local here = script.Parent
local Kit = require(here:WaitForChild("GuardKit"))
local Power = require(here:WaitForChild("GuardPower"))
local Repairs = require(here:WaitForChild("GuardRepairs"))
local Doors = require(here:WaitForChild("GuardDoors"))
local Horror = require(here:WaitForChild("GuardHorror"))
local Tasks = require(here:WaitForChild("GuardTasks"))
local Activities = require(here:WaitForChild("GuardActivities"))
local Emergencies = require(here:WaitForChild("GuardEmergencies"))
local Anomaly = require(here:WaitForChild("GuardAnomaly"))
local S = require(ServerStorage:WaitForChild("J_Lib"):WaitForChild("Survival"))
local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Config"))

local G = Kit.G
local on = false
local hadGuard = false

Power.init()
Doors.init()
Emergencies.load()

-- the radio and the key ring hang on the Guard's belt, where the others can see them
local function wearBelt()
	local p = on and Kit.guard()
	local c = p and p.Character
	local hip = c and (c:FindFirstChild("LowerTorso") or c:FindFirstChild("Torso")) :: BasePart?
	if not c or not hip or c:FindFirstChild("GuardBelt") then
		return
	end
	local belt = Instance.new("Folder")
	belt.Name = "GuardBelt"
	for name, at in { WalkieTalkie = CFrame.new(-0.95, -0.1, -0.15) * CFrame.Angles(0, math.rad(90), 0), KeyRing = CFrame.new(0.95, -0.35, -0.1) * CFrame.Angles(0, math.rad(-90), 0) } do
		local t = Kit.assets:FindFirstChild(name) :: Model?
		if t then
			local m = t:Clone()
			m:PivotTo(hip.CFrame * at)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Massless = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					local w = Instance.new("WeldConstraint")
					w.Part0 = hip
					w.Part1 = d
					w.Parent = d
					d.Anchored = false
				end
			end
			m.Parent = belt
		end
	end
	belt.Parent = c
end
task.spawn(function()
	while true do
		task.wait(3)
		local ok, err = pcall(wearBelt)
		if not ok then
			warn("[J] guard belt: " .. tostring(err))
		end
	end
end)

local function resetWorld()
	Anomaly.stop()
	Emergencies.cancelSchedule()
	Emergencies.stop()
	Repairs.reset()
	Tasks.stop()
	Horror.reset()
	Activities.reset()
	Power.reset()
end

local function begin()
	resetWorld()
	on = true
	hadGuard = Kit.guard() ~= nil
	Doors.reset()
	Tasks.begin()
	Emergencies.schedule(S.progress)
	Anomaly.begin()
	Kit.Run.log("guard systems on, guard: " .. (hadGuard and "yes" or "nobody"))
end

local function finish()
	if not on then
		return
	end
	on = false
	resetWorld()
	Doors.reset()
	Kit.sendAll("power", { phase = "off" })
end

S.events.Event:Connect(function(kind: string)
	if kind == "started" then
		begin()
	elseif kind == "ended" then
		finish()
	end
end)
workspace:GetAttributeChangedSignal("J_Survival"):Connect(function()
	if workspace:GetAttribute("J_Survival") ~= true then
		finish()
	end
end)

-- the Guard left for good, or somebody took the role
Kit.Run.changed.Event:Connect(function()
	if not on then
		return
	end
	if not Kit.Run.active then
		finish()
		return
	end
	local has = Kit.guard() ~= nil
	local held = Kit.Run.isFilled(G.ROLE) -- still true while a dropped Guard may come back
	if not has and not held and hadGuard then
		hadGuard = false
		for _, t in table.clone(Tasks.active) do
			t:cancel()
		end
		for id in Doors.all do
			if id ~= "RearGate" then
				Doors.setLocked(id, false)
			end
		end
	elseif has then
		hadGuard = true
		Tasks.push()
	end
end)

-- ---------------------------------------------------------------- messages from the clients
local lastRadio: { [Player]: number } = {}
local lastAny: { [Player]: { t: number, n: number } } = {}

local handle = {}
function handle.hello(p: Player)
	if Kit.isGuard(p) then
		Tasks.push(p)
		for _, card in Activities.cards do
			Kit.send(p, "ask", card)
		end
	end
	Emergencies.sync(p)
end
function handle.repair(p: Player, id: any, a: any, b: any)
	Repairs.move(p, id, a, b)
end
function handle.leave(p: Player)
	Repairs.close(p)
end
function handle.answer(p: Player, id: any, choice: any)
	local fn = type(id) == "number" and type(choice) == "string" and Activities.waitingChoice[id]
	if fn and Kit.isGuard(p) then
		fn(p, choice)
	end
end
function handle.radio(p: Player, id: any)
	local line = type(id) == "string" and G.RadioCalls[id]
	if not line or not Kit.isGuard(p) or not Kit.able(p) or os.clock() - (lastRadio[p] or -99) < 6 then
		return
	end
	lastRadio[p] = os.clock()
	local r = Kit.able(p)
	local place = r and Kit.placeName(r.Position) or ""
	Kit.radio(nil, "GUARD " .. p.DisplayName, line .. (id == "help" and " — " .. place or ""))
end
function handle.cam(p: Player, i: any)
	if type(i) ~= "number" or not Kit.isGuard(p) then
		return
	end
	if i == 0 or p:GetAttribute("J_Downed") == true then
		Activities.viewing[p] = nil
	else
		Activities.viewing[p] = { cam = i, since = os.clock() }
	end
end

Kit.remote.OnServerEvent:Connect(function(p: Player, kind: any, ...)
	local fn = type(kind) == "string" and handle[kind]
	if not fn or not Kit.Run.inRun(p) then
		return
	end
	-- at most 20 messages a second from anyone
	local w = lastAny[p]
	local now = os.clock()
	if not w or now - w.t > 1 then
		w = { t = now, n = 0 }
		lastAny[p] = w
	end
	w.n += 1
	if w.n > 20 or not Kit.shiftOn() then
		return
	end
	fn(p, ...)
end)

Players.PlayerRemoving:Connect(function(p)
	lastRadio[p] = nil
	lastAny[p] = nil
	Activities.viewing[p] = nil
end)

-- ---------------------------------------------------------------- testing
if Config.J and Config.J.DEBUG then
	workspace:GetAttributeChangedSignal("J_GuardDebug"):Connect(function()
		local cmd = workspace:GetAttribute("J_GuardDebug")
		if type(cmd) ~= "string" or cmd == "" then
			return
		end
		workspace:SetAttribute("J_GuardDebug", nil)
		if not Kit.shiftOn() then
			warn("[J] J_GuardDebug: start a shift first")
			return
		end
		local kind, arg = string.match(cmd, "^(%a+):?(.*)$")
		if kind == "anomaly" then
			Anomaly.test(arg)
		end
		if kind == "outage" then
			Emergencies.start("power")
		elseif kind == "task" then
			if not Tasks.start(arg) then
				warn("[J] J_GuardDebug: can't start task " .. arg .. " right now")
			end
		elseif kind == "scare" then
			local g = Kit.guard()
			local r = g and Kit.able(g)
			if g and r then
				Horror.play(arg, g, r.Position)
			end
		end
	end)
end

print("[J] guard systems ready")
