-- JATOT - station emergencies (ServerScriptService.GuardSystems.GuardEmergencies)
-- Every ModuleScript in the folder Emergencies is one emergency:
--
--   return { id = "power", canStart = function(): boolean, start = function(finish: () -> ()), stop = function(),
--            sync = function(player) }
--
-- start() sets it going and calls finish() once when it is solved; stop() puts the station back at any moment (the shift
-- ended); sync() resends its screen to a player who reconnected. One runs at a time, and the Guard's ordinary tasks wait.
-- To add one (generator emergency, gate lockdown, radio restoration...), drop a new module in the folder.

local Kit = require(script.Parent:WaitForChild("GuardKit"))
local Tasks = require(script.Parent:WaitForChild("GuardTasks"))
local G = Kit.G

local E = {}
E.defs = {} :: { [string]: any }
E.current = nil :: any
local token = 0

function E.load()
	for _, m in script.Parent:WaitForChild("Emergencies"):GetChildren() do
		if m:IsA("ModuleScript") then
			local ok, def = pcall(require, m)
			if ok then
				E.defs[def.id] = def
			else
				warn("[J] emergency " .. m.Name .. ": " .. tostring(def))
			end
		end
	end
end

function E.start(id: string): boolean
	local def = E.defs[id]
	if E.current or not def or not Kit.shiftOn() or not def.canStart() then
		return false
	end
	E.current = def
	Tasks.pause(true)
	Kit.Run.log("emergency " .. id)
	local ok, err = pcall(def.start, function()
		if E.current == def then
			E.current = nil
			Tasks.pause(false)
			Kit.Run.log("emergency over " .. id)
		end
	end)
	if not ok then
		warn("[J] emergency " .. id .. ": " .. tostring(err))
		E.stop()
		return false
	end
	return true
end

function E.stop()
	local def = E.current
	E.current = nil
	if def then
		pcall(def.stop)
		Tasks.pause(false)
	end
end

function E.sync(p: Player)
	if E.current then
		E.current.sync(p)
	end
end

-- at most one a night, at a random time. progress() is 0..1 of the night.
function E.schedule(progress: () -> number)
	token += 1
	local my = token
	if Kit.rng:NextNumber() > G.Pace.OUTAGE_CHANCE then
		return
	end
	local at = Kit.rng:NextNumber(G.Pace.OUTAGE_WINDOW[1], G.Pace.OUTAGE_WINDOW[2])
	task.spawn(function()
		while my == token and Kit.shiftOn() do
			task.wait(2)
			if my == token and progress() >= at then
				local ids = {}
				for id in E.defs do
					table.insert(ids, id)
				end
				if #ids > 0 and E.start(Kit.pick(ids)) then
					return
				end
			end
			if progress() > 0.9 then
				return
			end
		end
	end)
end

function E.cancelSchedule()
	token += 1
end

return E
