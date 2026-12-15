-- Everyone on a shift carries a baton (slot 1) and a flashlight (slot 2). Nothing in the lobby.
-- The Roblox hotbar shows the slots and handles the 1 / 2 keys, touch and gamepad.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local ClassData = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("ClassData"))
local gear = ServerStorage:WaitForChild("J_Gear")
local lightRemote = game:GetService("ReplicatedStorage"):WaitForChild("RemoteEvents"):WaitForChild("GearLight")
local ORDER = { "Baton", "Flashlight", "Pistol", "Medkit", "Toolbox" }

local function held(p: Player, name: string): Instance?
	local backpack = p:FindFirstChildOfClass("Backpack")
	return (backpack and backpack:FindFirstChild(name)) or (p.Character and p.Character:FindFirstChild(name))
end

local function sync(p: Player)
	local inRun = p:GetAttribute("J_InRun") == true
	local backpack = p:FindFirstChildOfClass("Backpack")
	for _, name in ORDER do
		local tool = held(p, name)
		local wanted = inRun
		if name == "Pistol" then
			local class = ClassData.of(p)
			wanted = inRun and class ~= nil and class.hasGun == true -- Police only
		elseif name == "Medkit" then
			local class = ClassData.of(p)
			wanted = inRun and class ~= nil and class.hasKit == true -- Medic only
		elseif name == "Toolbox" then
			wanted = inRun and p:GetAttribute("J_Role") == "Guard" -- for repairs (GuardSystems)
		end
		if wanted and not tool and backpack then
			local copy = gear:WaitForChild(name):Clone() :: Tool
			if name == "Pistol" then
				p:SetAttribute("J_Ammo", 6)
				p:SetAttribute("J_Reloading", false)
			end
			copy.Parent = backpack
		elseif not wanted and tool then
			tool:Destroy()
		end
	end
end

-- the owner switches the light with a click; the server shows it to the others
local function setLight(tool: Instance, on: boolean)
	local handle = tool:FindFirstChild("Handle")
	local beam = handle and handle:FindFirstChild("Beam")
	if beam and beam:IsA("SpotLight") then
		beam.Enabled = on
	end
	local lens = tool:FindFirstChild("Lens")
	if lens and lens:IsA("BasePart") then
		lens.Material = if on then Enum.Material.Neon else Enum.Material.Glass
	end
	local glow = tool:FindFirstChild("Glow")
	if glow and glow:IsA("BasePart") then
		glow.Transparency = if on then 0.35 else 1
	end
end

lightRemote.OnServerEvent:Connect(function(p: Player, on: any)
	if type(on) ~= "boolean" then
		return
	end
	local tool = held(p, "Flashlight")
	if tool then
		setLight(tool, on and tool.Parent == p.Character and p:GetAttribute("J_FlashDead") ~= true)
	end
end)

local function watch(p: Player)
	p:GetAttributeChangedSignal("J_InRun"):Connect(function()
		sync(p)
	end)
	p:GetAttributeChangedSignal("J_Class"):Connect(function()
		sync(p)
	end)
	p:GetAttributeChangedSignal("J_Role"):Connect(function()
		sync(p)
	end)
	local function onCharacter()
		task.wait(0.5) -- the new Backpack is in place
		sync(p)
	end
	p.CharacterAdded:Connect(onCharacter)
	if p.Character then
		task.spawn(onCharacter, p.Character)
	end
end

Players.PlayerAdded:Connect(watch)
for _, p in Players:GetPlayers() do
	task.spawn(watch, p)
end
