-- HATINGGABI - ambient life of the night (ServerScriptService.GameSystems.AtmosphereSystem)
-- Distant dogs, a motorcycle that passes on the highway (sound only, never a vehicle),
-- and occasional wind gusts. Everything here is spatial and subtle.

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Util = require(Modules.Util)

local rng = Random.new()

local function dog()
	local a = rng:NextNumber(0, math.pi * 2)
	local pos = Vector3.new(math.cos(a) * rng:NextNumber(180, 320), 4, math.sin(a) * rng:NextNumber(180, 320))
	Util.playAt("dog_bark_distant", pos, { Volume = 0.6, RollOffMinDistance = 60, RollOffMaxDistance = 600, PlaybackSpeed = rng:NextNumber(0.9, 1.1) })
end

local function motorcyclePass()
	local id = Config.sound("motorcycle_passby")
	if id == "" then
		return
	end
	local dir = rng:NextNumber() > 0.5 and 1 or -1
	local p = Instance.new("Part")
	p.Name = "PhantomMotorcycle"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.Position = Vector3.new(-500 * dir, 3, dir > 0 and -115 or -125)
	p.Parent = workspace
	local s = Util.makeSound("motorcycle_passby", p, { Volume = 0.9, RollOffMinDistance = 30, RollOffMaxDistance = 500 })
	if s then
		s:Play()
	end
	local t = TweenService:Create(p, TweenInfo.new(9, Enum.EasingStyle.Linear), { Position = Vector3.new(500 * dir, 3, p.Position.Z) })
	t:Play()
	t.Completed:Wait()
	p:Destroy()
end

task.spawn(function()
	task.wait(20)
	while true do
		task.wait(rng:NextNumber(Config.AMBIENT_EVENT_GAP[1], Config.AMBIENT_EVENT_GAP[2]))
		if rng:NextNumber() < 0.6 then
			dog()
		else
			task.spawn(motorcyclePass)
		end
	end
end)

print("[HG] AtmosphereSystem ready")
