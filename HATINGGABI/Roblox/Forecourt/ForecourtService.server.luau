-- JATOT - forecourt entry point (ServerScriptService.ForecourtSystems.ForecourtService)
-- Binds the two pump stations and runs customers while a shift is on.
--   Shift on  = Run.active and workspace attribute J_Survival == true (set by SurvivalDirector)
--   Shift off = every customer leaves the map at once and every pump resets.
-- Roles come from the existing RoleService / Run (only "Pumper" may fuel); nothing here picks roles.
--
-- Debug (Config.J.DEBUG): workspace:SetAttribute("J_SpawnCustomer", true)  -> one customer now
--                         workspace:SetAttribute("J_SpawnCustomer", "Rider") -> a given profile id

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
if not Config.isJatot() then
	return
end
local Run = require(ServerStorage:WaitForChild("J_Lib"):WaitForChild("Run"))
local PumpStation = require(script.Parent:WaitForChild("PumpStation"))
local Director = require(script.Parent:WaitForChild("CustomerDirector"))

local function bind(m: Instance)
	if m:IsA("Model") and m:IsDescendantOf(workspace) then
		local ok, err = pcall(PumpStation.bind, m)
		if not ok then
			warn("[J] forecourt: pump bind failed for " .. m:GetFullName() .. ": " .. tostring(err))
		end
	end
end
for _, m in CollectionService:GetTagged("J_FuelPump") do
	bind(m)
end
CollectionService:GetInstanceAddedSignal("J_FuelPump"):Connect(bind)

local count = 0
for _ in PumpStation.all do
	count += 1
end
print(string.format("[J] forecourt ready: %d pumps", count))

local function shiftOn(): boolean
	return Run.active and workspace:GetAttribute("J_Survival") == true
end

task.spawn(function()
	while true do
		task.wait(1)
		local on = shiftOn()
		if on and not Director.auto then
			Director.manualOutsideRun = false
			-- takings start from zero every shift (player attribute J_ShiftPesos, pesos earned at the pumps)
			for _, p in game:GetService("Players"):GetPlayers() do
				p:SetAttribute("J_ShiftPesos", 0)
			end
			Director.start(true)
		elseif not on and Director.active and (Director.auto or not Run.active) and not Director.manualOutsideRun then
			Director.stop()
			PumpStation.resetAll()
		end
	end
end)

workspace:GetAttributeChangedSignal("J_SpawnCustomer"):Connect(function()
	local v = workspace:GetAttribute("J_SpawnCustomer")
	if v == nil then
		return
	end
	workspace:SetAttribute("J_SpawnCustomer", nil)
	if not Config.J.DEBUG then
		warn("[J] J_SpawnCustomer ignored (Config.J.DEBUG is off)")
		return
	end
	-- a debug customer outside a run stays until the next shift change
	Director.manualOutsideRun = not Run.active
	Director.spawn(type(v) == "string" and v or nil)
end)
