-- HATINGGABI - wall fan animation (StarterPlayerScripts.WallFanClient)
-- Spins the blades and slowly sweeps the head left/right while the fan's "On" attribute is true.
local RunService = game:GetService("RunService")

type Fan = {
	model: Model,
	joint: CFrame,
	headParts: { BasePart },
	headRel: { CFrame },
	bladeParts: { BasePart },
	bladeRel: { CFrame },
	speed: number,
	angle: number,
	sweepT: number,
}

local fans: { Fan } = {}
local TILT = CFrame.Angles(math.rad(-12), 0, 0)
local MAX_SPEED = 22 -- rad/s
local BLADE_Z = -0.95

local function register(m: Instance)
	if not m:IsA("Model") or m:GetAttribute("Interact") ~= "WallFan" then
		return
	end
	for _, f in fans do
		if f.model == m then
			return
		end
	end
	local pivot = m:WaitForChild("HeadPivot", 10) :: BasePart?
	local head = m:WaitForChild("Head", 10)
	local blades = m:WaitForChild("Blades", 10)
	if not (pivot and head and blades) then
		return
	end
	task.wait(0.5) -- let all parts stream in
	local joint = pivot.CFrame
	local rest = joint * TILT
	local f: Fan = {
		model = m, joint = joint, headParts = {}, headRel = {}, bladeParts = {}, bladeRel = {},
		speed = 0, angle = 0, sweepT = 0,
	}
	for _, p in head:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(f.headParts, p)
			table.insert(f.headRel, rest:ToObjectSpace(p.CFrame))
		end
	end
	local bladeCenter = rest * CFrame.new(0, 0, BLADE_Z)
	for _, p in blades:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(f.bladeParts, p)
			table.insert(f.bladeRel, bladeCenter:ToObjectSpace(p.CFrame))
		end
	end
	table.insert(fans, f)
end

for _, d in workspace:GetDescendants() do
	if d:IsA("Model") and d:GetAttribute("Interact") == "WallFan" then
		task.spawn(register, d)
	end
end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("Model") then
		task.defer(function()
			if d:GetAttribute("Interact") == "WallFan" then
				register(d)
			end
		end)
	end
end)

local cfs: { CFrame } = {}
RunService.RenderStepped:Connect(function(dt)
	for _, f in fans do
		if not f.model.Parent then
			continue
		end
		local on = f.model:GetAttribute("On") == true
		local target = on and MAX_SPEED or 0
		-- spin up quickly, coast down slowly like a real fan
		local rate = on and 1.2 or 0.45
		f.speed += (target - f.speed) * math.min(1, dt * rate)
		if f.speed < 0.05 and not on then
			f.speed = 0
		end
		if f.speed == 0 and not on then
			continue
		end
		f.angle = (f.angle + f.speed * dt) % (math.pi * 2)
		f.sweepT += dt * (f.speed / MAX_SPEED)
		local yaw = math.sin(f.sweepT * 0.45) * math.rad(38)
		local headCF = f.joint * CFrame.Angles(0, yaw, 0) * TILT
		table.clear(cfs)
		for i, rel in f.headRel do
			cfs[i] = headCF * rel
		end
		workspace:BulkMoveTo(f.headParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(cfs)
		local spin = headCF * CFrame.new(0, 0, BLADE_Z) * CFrame.Angles(0, 0, f.angle)
		for i, rel in f.bladeRel do
			cfs[i] = spin * rel
		end
		workspace:BulkMoveTo(f.bladeParts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
