-- JATOT R5 - the one flickering fluorescent tube in the store (StarterPlayer.StarterPlayerScripts.InteriorFXClient)
--
-- InteriorBuilder makes a holder part tagged "J_FlickerTube" with a PointLight and an ObjectValue "Tube" that points at
-- the fixture's neon tube. Every 4-11 s the tube stutters (2-5 quick blinks) with a short electric buzz.
--  * Only while the store lights are on (workspace attribute StoreLightsOn); the light switch still wins.
--  * With the player's "reduce flashing" setting (HG_ReduceFlashing) it never blinks: the tube just stays a little dim.
-- Everything is local and cosmetic; the server never sees the blinks.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Util = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Util"))

local player = Players.LocalPlayer
local rng = Random.new()

local ON_COLOR = Color3.fromRGB(210, 225, 235) -- the same values Interactions uses for the store tubes
local OFF_COLOR = Color3.fromRGB(90, 95, 95)
local DIM_COLOR = Color3.fromRGB(150, 160, 160)

local function lightsOn(): boolean
	return workspace:GetAttribute("StoreLightsOn") ~= false
end

local function setTube(tube: BasePart, light: Light?, state: "on" | "off" | "dim")
	if not lightsOn() then
		return -- the switch owns the tube while the lights are off
	end
	if state == "on" then
		tube.Material = Enum.Material.Neon
		tube.Color = ON_COLOR
	elseif state == "dim" then
		tube.Material = Enum.Material.Neon
		tube.Color = DIM_COLOR
	else
		tube.Material = Enum.Material.SmoothPlastic
		tube.Color = OFF_COLOR
	end
	if light then
		light.Brightness = (state == "on" and 0.7) or (state == "dim" and 0.35) or 0.03
	end
end

local running: { [Instance]: boolean } = {}

local function run(holder: Instance)
	if running[holder] then
		return
	end
	running[holder] = true
	local ref = holder:WaitForChild("Tube", 10) :: ObjectValue?
	local tube = ref and ref.Value
	if not (tube and tube:IsA("BasePart")) then
		running[holder] = nil
		return
	end
	local light = holder:FindFirstChildWhichIsA("Light")
	local buzz = Util.makeSound("electric_buzz_loop", holder, { Looped = true, Volume = 0, PlaybackSpeed = 1.3, RollOffMinDistance = 4, RollOffMaxDistance = 26 })
	if buzz then
		buzz:Play()
	end
	task.spawn(function()
		while holder.Parent and tube.Parent do
			task.wait(rng:NextNumber(4, 11))
			if not lightsOn() then
				continue
			end
			if player:GetAttribute("HG_ReduceFlashing") == true then
				setTube(tube, light, "dim")
				continue
			end
			if buzz then
				buzz.Volume = 0.18
			end
			for _ = 1, rng:NextInteger(2, 5) do
				setTube(tube, light, "off")
				task.wait(rng:NextNumber(0.04, 0.12))
				setTube(tube, light, rng:NextNumber() < 0.3 and "dim" or "on")
				task.wait(rng:NextNumber(0.03, 0.2))
			end
			setTube(tube, light, "on")
			if buzz then
				buzz.Volume = 0
			end
		end
		running[holder] = nil
	end)
end

for _, h in CollectionService:GetTagged("J_FlickerTube") do
	task.spawn(run, h)
end
CollectionService:GetInstanceAddedSignal("J_FlickerTube"):Connect(run)
