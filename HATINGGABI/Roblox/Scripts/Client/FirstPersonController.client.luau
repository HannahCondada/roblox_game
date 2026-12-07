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
local bobAmp = 0 -- smoothed head-bob amplitude (no sudden jumps)

-- Settings: player attribute "HG_HeadBob" (true/false), toggled from the settings menu
if player:GetAttribute("HG_HeadBob") == nil then
	player:SetAttribute("HG_HeadBob", true)
end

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

	-- head bob synced to footsteps (only in camera space, does not affect the character)
	-- one gentle dip per step, a soft left/right sway every two steps, tiny roll.
	local flatVel = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local speed = flatVel.Magnitude
	local stride = wantSprint and 5.6 or 4.4 -- studs per step
	if moving then
		local prevStep = math.floor(bobT / math.pi + 0.5)
		bobT += speed * dt * math.pi / stride
		-- footstep lands at the bottom of each dip
		if math.floor(bobT / math.pi + 0.5) ~= prevStep then
			footstep(root, speed)
		end
	end
	local bobOn = player:GetAttribute("HG_HeadBob") ~= false
	local targetAmp = 0
	if bobOn and moving then
		targetAmp = wantSprint and 0.085 or 0.055
	end
	-- ease in/out so starting and stopping never jerk the view
	bobAmp += (targetAmp - bobAmp) * math.min(1, dt * 6)
	if bobAmp > 0.0005 then
		local dip = math.abs(math.sin(bobT))          -- 0 at mid-stride, 1 when the foot lands
		local bobY = -dip * bobAmp
		local bobX = math.sin(bobT) * bobAmp * 0.45   -- sway toward the stepping foot
		local roll = math.rad(math.sin(bobT) * bobAmp * 6)
		camera.CFrame = camera.CFrame * CFrame.new(bobX, bobY, 0) * CFrame.Angles(0, 0, roll)
	end

	-- flashlight follows camera with a little lag
	local target = camera.CFrame * CFrame.new(0.6, -0.5, -0.4)
	flashPart.CFrame = flashPart.CFrame:Lerp(target, math.min(1, dt * 18))
end)
