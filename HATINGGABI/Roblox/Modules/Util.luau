-- HATINGGABI - shared helpers (ReplicatedStorage.Modules.Util)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local Config = require(script.Parent.Config)
local S = Config.STUDS_PER_M

local Util = {}

-- Convert a Blender-space offset (metres, X right, Y back, Z up, asset front = -Y)
-- into a CFrame in an asset's pivot space (front = -Z).
function Util.L(bx: number, by: number, bz: number, yawDeg: number?): CFrame
	return CFrame.new(-bx * S, bz * S, by * S) * CFrame.Angles(0, math.rad(yawDeg or 0), 0)
end

-- Make a Sound. Returns nil when the sound id has not been uploaded yet.
function Util.makeSound(name: string, parent: Instance?, props: { [string]: any }?): Sound?
	local id = Config.sound(name)
	if id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 8
	s.RollOffMaxDistance = 90
	if props then
		for k, v in props do
			(s :: any)[k] = v
		end
	end
	s.Parent = parent or SoundService
	return s
end

-- Fire-and-forget positional sound at a world position.
function Util.playAt(name: string, position: Vector3, props: { [string]: any }?)
	local id = Config.sound(name)
	if id == "" then
		return
	end
	local att = Instance.new("Attachment")
	att.Parent = workspace.Terrain
	att.WorldPosition = position
	local s = Util.makeSound(name, att, props)
	if s then
		s:Play()
		Debris:AddItem(att, math.max(s.TimeLength, 1) + 12)
	else
		att:Destroy()
	end
end

-- Is a world point on screen and not blocked? (client only)
function Util.canSee(camera: Camera, point: Vector3, ignore: { Instance }?, maxDist: number?): boolean
	local v, onScreen = camera:WorldToViewportPoint(point)
	if not onScreen or v.Z <= 0 then
		return false
	end
	local origin = camera.CFrame.Position
	local dir = point - origin
	if maxDist and dir.Magnitude > maxDist then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore or {}
	local hit = workspace:Raycast(origin, dir * 0.98, params)
	return hit == nil
end

-- Angle (degrees) between camera look and direction to point.
function Util.lookAngle(camera: Camera, point: Vector3): number
	local look = camera.CFrame.LookVector
	local dir = (point - camera.CFrame.Position).Unit
	return math.deg(math.acos(math.clamp(look:Dot(dir), -1, 1)))
end

function Util.remote(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild("RemoteEvents"):WaitForChild(name) :: RemoteEvent
end

function Util.formatClock(minutes: number): string
	local m = math.floor(minutes) % (24 * 60)
	local h = math.floor(m / 60)
	local mm = m % 60
	local ampm = h < 12 and "AM" or "PM"
	local h12 = h % 12
	if h12 == 0 then
		h12 = 12
	end
	return string.format("%d:%02d %s", h12, mm, ampm)
end

return Util
