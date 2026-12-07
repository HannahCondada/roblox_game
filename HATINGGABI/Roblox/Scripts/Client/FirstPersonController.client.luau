-- HATINGGABI - first-person feel (StarterPlayerScripts.FirstPersonController)
-- head bob, sprint + stamina, flashlight (F / mobile button), footsteps on concrete.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Config"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local stamina = 1
local sprinting = false
local flashlightOn = false
local bobT = 0
local stepAccum = 0

player:SetAttribute("Stamina", 1)
player:SetAttribute("Flashlight", false)

local function getChar()
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return c, h, r
end

-- flashlight lives on the camera locally (other players don't need it)
local flashPart = Instance.new("Part")
flashPart.Name = "HG_Flashlight"
flashPart.Size = Vector3.new(0.2, 0.2, 0.2)
flashPart.Transparency = 1
flashPart.Anchored = true
flashPart.CanCollide = false
flashPart.CanQuery = false
flashPart.CanTouch = false
local spot = Instance.new("SpotLight")
spot.Angle = 55
spot.Range = 42
spot.Brightness = 2.2
spot.Color = Color3.fromRGB(255, 238, 205)
spot.Shadows = true
spot.Enabled = false
spot.Parent = flashPart
flashPart.Parent = camera

local function setFlashlight(on: boolean)
	flashlightOn = on
	spot.Enabled = on
	player:SetAttribute("Flashlight", on)
	local click = ReplicatedStorage:FindFirstChild("HG_ClickSound")
	if click then
		(click :: Sound):Play()
	end
end

ContextActionService:BindAction("HG_Flashlight", function(_, state)
	if state == Enum.UserInputState.Begin then
		setFlashlight(not flashlightOn)
	end
	return Enum.ContextActionResult.Sink
end, true, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
ContextActionService:SetTitle("HG_Flashlight", "Ilaw")
ContextActionService:SetPosition("HG_Flashlight", UDim2.new(1, -150, 1, -150))

ContextActionService:BindAction("HG_Sprint", function(_, state)
	sprinting = state == Enum.UserInputState.Begin
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
ContextActionService:SetTitle("HG_Sprint", "Takbo")
ContextActionService:SetPosition("HG_Sprint", UDim2.new(1, -210, 1, -90))

-- allow other scripts (CCTV) to freeze control
local frozen = false
player:GetAttributeChangedSignal("HG_Frozen"):Connect(function()
	frozen = player:GetAttribute("HG_Frozen") == true
end)

local function footstep(root: BasePart, speed: number)
	local id = Config.sound("footstep_concrete")
	if id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = 0.18 + speed / 80
	s.PlaybackSpeed = 0.9 + math.random() * 0.2
	s.Parent = root
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
end

player.CharacterAdded:Connect(function(c)
	local h = c:WaitForChild("Humanoid") :: Humanoid
	h.WalkSpeed = Config.WALK_SPEED
	-- silence default running sound; we use our own footsteps
	task.defer(function()
		local root = c:WaitForChild("HumanoidRootPart", 5)
		if root then
			for _, s in root:GetChildren() do
				if s:IsA("Sound") and s.Name == "Running" then
					s.Volume = 0
				end
			end
		end
	end)
end)

camera.FieldOfView = Config.FIELD_OF_VIEW

RunService:BindToRenderStep("HG_FirstPerson", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local _, h, root = getChar()
	if not h or not root then
		return
	end
	if frozen then
		h.WalkSpeed = 0
		return
	end
	local moving = h.MoveDirection.Magnitude > 0.1 and h.FloorMaterial ~= Enum.Material.Air
	local wantSprint = sprinting and moving and stamina > 0.05
	if wantSprint then
		stamina = math.max(0, stamina - dt / Config.STAMINA_SECONDS)
	else
		stamina = math.min(1, stamina + dt / (Config.STAMINA_SECONDS * 1.6))
	end
	if stamina <= 0.01 then
		sprinting = false
	end
	player:SetAttribute("Stamina", stamina)
	h.WalkSpeed = wantSprint and Config.SPRINT_SPEED or Config.WALK_SPEED

	-- fov breathing with sprint
	local targetFov = Config.FIELD_OF_VIEW + (wantSprint and 6 or 0)
	camera.FieldOfView += (targetFov - camera.FieldOfView) * math.min(1, dt * 6)

	-- head bob (only in camera space, does not affect the character)
	local speed = root.AssemblyLinearVelocity.Magnitude
	if moving then
		bobT += dt * (wantSprint and 13 or 8.5)
		stepAccum += dt * speed
		local stride = wantSprint and 6.2 or 5
		if stepAccum >= stride then
			stepAccum = 0
			footstep(root, speed)
		end
	else
		bobT += dt * 1.2
	end
	local amp = moving and (wantSprint and 0.11 or 0.06) or 0.012
	local bobY = math.sin(bobT) * amp
	local bobX = math.cos(bobT * 0.5) * amp * 0.7
	camera.CFrame = camera.CFrame * CFrame.new(bobX, bobY, 0) * CFrame.Angles(0, 0, math.rad(bobX * 6))

	-- flashlight follows camera with a little lag
	local target = camera.CFrame * CFrame.new(0.6, -0.5, -0.4)
	flashPart.CFrame = flashPart.CFrame:Lerp(target, math.min(1, dt * 18))
end)
