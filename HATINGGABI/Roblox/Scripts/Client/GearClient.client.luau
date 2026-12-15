-- The baton / flashlight hotbar (slots 1 and 2), the first-person view of the held item and the baton swing.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

-- where each item sits relative to the camera
local POSE = {
	Baton = CFrame.new(1.15, -1.25, -2.2) * CFrame.Angles(math.rad(52), math.rad(10), math.rad(-8)),
	Flashlight = CFrame.new(1.05, -0.95, -2.7) * CFrame.Angles(math.rad(10), math.rad(24), 0),
	Pistol = CFrame.new(0.62, -0.5, -2.0) * CFrame.Angles(math.rad(3), math.rad(3), 0),
	Medkit = CFrame.new(0.5, -0.05, -2.0) * CFrame.Angles(math.rad(6), math.rad(-22), math.rad(-4)),
	Toolbox = CFrame.new(0.75, -0.35, -2.2) * CFrame.Angles(math.rad(4), math.rad(-16), 0),
}
local useStart = -10
local medRemote = game:GetService("ReplicatedStorage"):WaitForChild("RemoteEvents"):WaitForChild("MedUse") :: RemoteEvent
local RECOIL_TIME = 0.2
local fireRemote = game:GetService("ReplicatedStorage"):WaitForChild("RemoteEvents"):WaitForChild("GunFire") :: RemoteEvent
local recoilStart = -10
local reloadStart = -10
player:GetAttributeChangedSignal("J_Reloading"):Connect(function()
	if player:GetAttribute("J_Reloading") == true then
		reloadStart = os.clock()
	end
end)
local ammoLabels: { [string]: TextLabel } = {}
local SWING_TIME = 0.38

local view: Model? = nil
local viewParts: { [BasePart]: CFrame } = {}
local current: Tool? = nil
local activated: RBXScriptConnection? = nil
local swingStart = -10
------------------------------------------------------------------------------ hotbar
local SLOTS = {
	{
		name = "Baton",
		key = Enum.KeyCode.One,
		pad = Enum.KeyCode.DPadLeft,
		-- seen from the side, laid diagonally across the slot
		view = CFrame.lookAt(Vector3.new(7.4, 0, -1.55), Vector3.new(0, 0, -1.55)) * CFrame.Angles(0, 0, math.rad(45)),
	},
	{
		name = "Flashlight",
		key = Enum.KeyCode.Two,
		pad = Enum.KeyCode.DPadRight,
		-- from the front side, so the lit lens shows
		view = CFrame.lookAt(Vector3.new(3.4, 1.1, -3.4), Vector3.new(0, 0, -0.22)) * CFrame.Angles(0, 0, math.rad(-18)),
	},
	{
		name = "Pistol",
		key = Enum.KeyCode.Three,
		pad = Enum.KeyCode.DPadUp,
		-- from the side, the barrel pointing right
		view = CFrame.lookAt(Vector3.new(3.6, 0.05, -0.42), Vector3.new(0, 0.05, -0.42)),
	},
	{
		name = "Medkit",
		key = Enum.KeyCode.Three,
		pad = Enum.KeyCode.DPadUp,
		-- the front of the case, slightly from the side and above
		view = CFrame.lookAt(Vector3.new(1.0, 0.45, 3.3), Vector3.new(0, -0.22, 0)),
	},
	{
		name = "Toolbox", -- the Guard's; the server also takes it out when a repair starts
		key = Enum.KeyCode.Four,
		view = CFrame.lookAt(Vector3.new(3.4, 0.3, -1.3), Vector3.new(0, -0.5, 0)),
	},
}

local bar = Instance.new("ScreenGui")
bar.Name = "GearBar"
bar.ResetOnSpawn = false
bar.DisplayOrder = 12
bar.Enabled = false
local row = Instance.new("Frame")
row.Name = "Row"
row.AnchorPoint = Vector2.new(0.5, 1)
row.Position = UDim2.new(0.5, 0, 1, -14)
row.Size = UDim2.fromOffset(190, 54)
row.BackgroundTransparency = 1
row.Parent = bar
local uiScale = Instance.new("UIScale")
uiScale.Parent = row
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 8)
layout.Parent = row

local slotUI: { [string]: any } = {}
local equipName: (string) -> ()

local context = Instance.new("InputContext")
context.Name = "GearContext"
context.Parent = script

for index, slot in SLOTS do
	local button = Instance.new("TextButton")
	button.Name = slot.name
	button.LayoutOrder = index
	button.Size = UDim2.fromOffset(54, 54)
	button.BackgroundColor3 = Color3.fromRGB(86, 88, 96)
	button.BackgroundTransparency = 0.3
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = ""
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.75
	stroke.Parent = button
	local view = Instance.new("ViewportFrame")
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(190, 190, 190)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-1, -1, -0.5)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = slot.view
	camera.Parent = view
	view.CurrentCamera = camera
	view.Parent = button
	local number = Instance.new("TextLabel")
	number.BackgroundTransparency = 1
	number.Position = UDim2.fromOffset(5, 1)
	number.Size = UDim2.fromOffset(12, 14)
	number.Font = Enum.Font.GothamBold
	number.TextSize = 12
	number.TextColor3 = Color3.new(1, 1, 1)
	number.TextStrokeTransparency = 0.4
	number.TextXAlignment = Enum.TextXAlignment.Left
	number.Text = if slot.name == "Medkit" then "3" elseif slot.name == "Toolbox" then "4" else tostring(index)
	number.ZIndex = 3
	number.Parent = button
	if slot.name == "Pistol" then
		local ammo = Instance.new("TextLabel")
		ammo.Name = "Ammo"
		ammo.BackgroundTransparency = 1
		ammo.AnchorPoint = Vector2.new(1, 1)
		ammo.Position = UDim2.new(1, -5, 1, -2)
		ammo.Size = UDim2.fromOffset(40, 14)
		ammo.Font = Enum.Font.GothamBold
		ammo.TextSize = 12
		ammo.TextColor3 = Color3.fromRGB(255, 226, 150)
		ammo.TextStrokeTransparency = 0.4
		ammo.TextXAlignment = Enum.TextXAlignment.Right
		ammo.Text = "6/6"
		ammo.ZIndex = 3
		ammo.Parent = button
		ammoLabels.Pistol = ammo
		button.Visible = false -- only the Police carry one
	elseif slot.name == "Medkit" or slot.name == "Toolbox" then
		button.Visible = false -- only the Medic / the Guard carries one
	end
	button.Parent = row
	button.Activated:Connect(function()
		equipName(slot.name)
	end)
	slotUI[slot.name] = { stroke = stroke, view = view, filled = nil }

	local action = Instance.new("InputAction")
	action.Name = slot.name
	action.Parent = context
	for _, key in { slot.key, slot.pad } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Pressed:Connect(function()
		if bar.Enabled then
			equipName(slot.name)
		end
	end)
end
bar.Parent = player:WaitForChild("PlayerGui")

local function findTool(name: string): Tool?
	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	local found = (character and character:FindFirstChild(name)) or (backpack and backpack:FindFirstChild(name))
	return if found and found:IsA("Tool") then found else nil
end

-- same number again puts the item away
equipName = function(name: string)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local tool = findTool(name)
	if not humanoid or not tool then
		return
	end
	if tool.Parent == character then
		humanoid:UnequipTools()
	else
		humanoid:EquipTool(tool)
	end
end

-- put a copy of the real item into its slot picture
local function fillSlot(name: string, tool: Tool)
	local ui = slotUI[name]
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end
	local model = Instance.new("Model")
	local count = 0
	for _, part in tool:GetChildren() do
		if part:IsA("BasePart") and part ~= handle and part.Name ~= "Glow" then
			local copy = part:Clone()
			copy:ClearAllChildren()
			copy.Anchored = true
			copy.LocalTransparencyModifier = 0
			copy.Transparency = 0
			copy.CFrame = handle.CFrame:ToObjectSpace(part.CFrame)
			if part.Name == "Lens" then
				copy.Material = Enum.Material.Neon
			end
			copy.Parent = model
			count += 1
		end
	end
	if count < (if name == "Toolbox" then 1 else 5) then
		model:Destroy()
		return -- not all parts have arrived yet
	end
	local old = ui.view:FindFirstChildOfClass("Model")
	if old then
		old:Destroy()
	end
	model.Parent = ui.view
	ui.filled = tool
end

local function clearView()
	if view then
		view:Destroy()
		view = nil
	end
	table.clear(viewParts)
	if activated then
		activated:Disconnect()
		activated = nil
	end
end

local function viewPart(source: BasePart, offset: CFrame)
	local part = source:Clone()
	part:ClearAllChildren()
	part.Anchored = true
	part.CastShadow = false
	part.LocalTransparencyModifier = 0
	part.Parent = view
	viewParts[part] = offset
end

local function buildView(tool: Tool)
	local handle = tool:WaitForChild("Handle", 5) :: BasePart?
	if not handle or current ~= tool then
		return
	end
	view = Instance.new("Model")
	assert(view)
	view.Name = "HeldItemView"
	for _, part in tool:GetChildren() do
		if part:IsA("BasePart") and part ~= handle then
			viewPart(part, handle.CFrame:ToObjectSpace(part.CFrame))
		end
	end
	-- a simple hand and forearm under the baton (the flashlight shows by itself)
	local character = player.Character
	local skin = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	local color = if skin and skin:IsA("BasePart") then skin.Color else Color3.fromRGB(190, 140, 110)
	local handPieces = {
		{ size = Vector3.new(0.38, 0.4, 0.4), offset = CFrame.new(0, -0.05, 0.12) },
		{ size = Vector3.new(0.3, 0.3, 1.1), offset = CFrame.new(0.14, -0.34, 0.75) * CFrame.Angles(math.rad(28), math.rad(14), 0) },
	}
	if tool.Name == "Medkit" or tool.Name == "Toolbox" then
		handPieces = {
			{ size = Vector3.new(0.3, 0.2, 0.26), offset = CFrame.new(0, 0.05, 0.14) },
			{ size = Vector3.new(0.26, 0.26, 1.0), offset = CFrame.new(0.42, -0.7, 0.9) * CFrame.Angles(math.rad(38), math.rad(10), 0) },
		}
	elseif tool.Name == "Pistol" then
		handPieces = {
			{ size = Vector3.new(0.26, 0.36, 0.34), offset = CFrame.new(0.13, -0.26, 0.1) },
			{ size = Vector3.new(0.3, 0.3, 1.2), offset = CFrame.new(0.2, -0.5, 0.95) * CFrame.Angles(math.rad(26), math.rad(8), 0) },
		}
	end
	for _, piece in handPieces do
		if tool.Name == "Flashlight" then
			break
		end
		local part = Instance.new("Part")
		part.Size = piece.size
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = view
		viewParts[part] = piece.offset
	end
	-- (one light only: the camera light from FirstPersonController; the held flashlight adds no glow or light of its own)
	view.Parent = workspace.CurrentCamera

	if tool.Name == "Flashlight" then
		-- left click (tap / right trigger) switches the light
		activated = tool.Activated:Connect(function()
			player:SetAttribute("J_FlashClick", (player:GetAttribute("J_FlashClick") or 0) + 1)
		end)
	elseif tool.Name == "Medkit" then
		activated = tool.Activated:Connect(function()
			if os.clock() - useStart < 0.8 then
				return
			end
			useStart = os.clock() -- only the little lift of the case; healing is the E prompt (MedkitClient)
		end)
	elseif tool.Name == "Pistol" then
		activated = tool.Activated:Connect(function()
			if (player:GetAttribute("J_Ammo") or 0) <= 0 or player:GetAttribute("J_Reloading") == true then
				return
			end
			if os.clock() - recoilStart < 0.35 then
				return
			end
			recoilStart = os.clock()
			fireRemote:FireServer(workspace.CurrentCamera.CFrame.LookVector)
		end)
	elseif tool.Name == "Baton" then
		activated = tool.Activated:Connect(function()
			if os.clock() - swingStart < SWING_TIME + 0.15 then
				return
			end
			swingStart = os.clock()
			-- the default Animate script plays the slash that other players see
			local anim = Instance.new("StringValue")
			anim.Name = "toolanim"
			anim.Value = "Slash"
			anim.Parent = tool
		end)
	end
end

local function jobScreenUp(): boolean
	local gui = player:FindFirstChild("PlayerGui")
	local loadingGui = gui and gui:FindFirstChild("StationLoading")
	local loadingScreen = loadingGui and loadingGui:FindFirstChild("Screen")
	if loadingScreen and loadingScreen:IsA("GuiObject") and loadingScreen.Visible then
		return true
	end
	local jobs = gui and gui:FindFirstChild("JobSelect")
	if not jobs or not jobs:IsA("ScreenGui") or not jobs.Enabled then
		return false
	end
	for _, name in { "Intro", "Jobs", "Loading" } do
		local frame = jobs:FindFirstChild(name)
		if frame and frame:IsA("GuiObject") and frame.Visible then
			return true
		end
	end
	return false
end

-- the plain Roblox hotbar is replaced by ours
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)

RunService.PreRender:Connect(function()
	-- no hotbar in the lobby, over the job screens, dialogue choices (they use 1/2 too) or cutscenes
	local show = player:GetAttribute("J_InRun") == true
		and player:GetAttribute("HG_Frozen") ~= true
		and not jobScreenUp()
	bar.Enabled = show
	uiScale.Scale = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 0.9 else 1
	if show then
		for name, ui in slotUI do
			local tool = findTool(name)
			if tool and ui.filled ~= tool then
				fillSlot(name, tool)
			end
			if name == "Pistol" or name == "Medkit" or name == "Toolbox" then
				(ui.stroke.Parent :: GuiButton).Visible = tool ~= nil
			end
			if name == "Pistol" then
				local ammo = player:GetAttribute("J_Ammo") or 6
				ammoLabels.Pistol.Text = if player:GetAttribute("J_Reloading") == true then "RELOAD" else (tostring(ammo) .. "/6")
			end
			local isHeld = tool ~= nil and tool.Parent == player.Character
			ui.stroke.Thickness = if isHeld then 2 else 1
			ui.stroke.Transparency = if isHeld then 0 else 0.75
		end
	end

	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if tool and not POSE[tool.Name] then
		tool = nil
	end
	if tool ~= current then
		clearView()
		current = tool
		player:SetAttribute("J_WantFlash", tool ~= nil and tool.Name == "Flashlight")
		if tool then
			task.spawn(buildView, tool)
		end
	end
	if not current or not view or not character then
		return
	end

	local camera = workspace.CurrentCamera
	local head = character:FindFirstChild("Head") :: BasePart?
	local firstPerson = head ~= nil and (camera.CFrame.Position - head.Position).Magnitude < 2

	-- in first person show the view copy instead of the item in the character's hand
	for _, part in current:GetChildren() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if firstPerson then 1 else 0
		end
	end
	local handle = current:FindFirstChild("Handle")
	local beam = handle and handle:FindFirstChild("Beam")
	if beam and beam:IsA("SpotLight") then
		beam.Enabled = false -- your own light comes from the camera
	end
	local ownGlow = current:FindFirstChild("Glow")
	if ownGlow and ownGlow:IsA("BasePart") and firstPerson then
		ownGlow.LocalTransparencyModifier = 1
	end

	local base = camera.CFrame * POSE[current.Name]
	if current.Name == "Flashlight" then
		local pose = POSE.Flashlight
		local halfHeight = math.tan(math.rad(camera.FieldOfView) / 2) * -pose.Z
		local halfWidth = halfHeight * camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y)
		base = camera.CFrame * (pose.Rotation + Vector3.new(halfWidth * 0.72, -halfHeight * 0.66, pose.Z))
	end
	local swing = (os.clock() - swingStart) / SWING_TIME
	if current.Name == "Baton" and swing >= 0 and swing < 1 then
		local s = math.sin(swing * math.pi)
		base = camera.CFrame
			* CFrame.new(-0.9 * s, -0.1 * s, -0.5 * s)
			* POSE.Baton
			* CFrame.Angles(-1.6 * s, 0.6 * s, 0)
	end
	if current.Name == "Medkit" then
		-- using it: the case lifts and tips toward the teammate
		local k = math.sin(math.clamp((os.clock() - useStart) / 0.6, 0, 1) * math.pi)
		base = camera.CFrame * CFrame.new(0, 0.12 * k, -0.25 * k) * POSE.Medkit * CFrame.Angles(math.rad(-18) * k, 0, 0)
	end
	if current.Name == "Pistol" then
		local k = math.clamp(1 - (os.clock() - recoilStart) / RECOIL_TIME, 0, 1)
		-- reloading: the pistol dips and tilts a little and comes back up, it never leaves the screen
		local lower = 0
		if player:GetAttribute("J_Reloading") == true then
			lower = math.sin(math.clamp((os.clock() - reloadStart) / 1.7, 0, 1) * math.pi)
		end
		base = camera.CFrame
			* CFrame.new(0, -0.18 * lower, 0.2 * k + 0.1 * lower)
			* POSE.Pistol
			* CFrame.Angles(math.rad(10) * k + math.rad(22) * lower, math.rad(-8) * lower, math.rad(-10) * lower)
	end
	local lit = player:GetAttribute("Flashlight") == true
	for part, offset in viewParts do
		part.CFrame = base * offset
		part.Transparency = if firstPerson then 0 else 1
		if part.Name == "Lens" then
			part.Material = if lit then Enum.Material.Neon else Enum.Material.Glass
		elseif part.Name == "Glow" then
			part.Transparency = if lit and firstPerson then 0.3 else 1
		end
	end
end)
