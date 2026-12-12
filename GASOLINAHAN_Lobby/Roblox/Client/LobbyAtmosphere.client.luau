-- GASOLINAHAN Lobby - local atmosphere (StarterPlayer.StarterPlayerScripts.LobbyAtmosphere, lobby place only)
--
--  * Flicker: every light tagged "LobbyFlicker" (CollectionService) stutters now and then, with its neon part.
--  * One-shots: distant dogs, a knock, a whisper, a motorcycle passing, played at random points around the
--    player as positional 3D sounds. Templates live in SoundService.LobbyAudio.OneShots (LobbyBuilder makes them).
--  * The watcher: a tall figure that sometimes stands at the edge of the trees (spots tagged "LobbyWatchSpot").
--    Only this player sees it. It is gone as soon as you look straight at it, or come close.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyConfig = require(ReplicatedStorage:WaitForChild("LobbyShared"):WaitForChild("LobbyConfig"))
if game.PlaceId == LobbyConfig.GAMEPLAY_PLACE_ID then
	return
end

local player = Players.LocalPlayer
local rng = Random.new()

-- ---------------------------------------------------------------- flicker
local function flicker(light: Light)
	local base = light.Brightness
	local neon = light.Parent and light.Parent:IsA("BasePart") and light.Parent or nil
	local neonColor = neon and neon.Color
	local buzz = neon and neon:FindFirstChildWhichIsA("Sound")
	task.spawn(function()
		task.wait(rng:NextNumber(0, 6))
		while light.Parent do
			task.wait(rng:NextNumber(2.5, 11))
			local bursts = rng:NextInteger(2, 7)
			for _ = 1, bursts do
				local off = rng:NextNumber() < 0.6
				light.Brightness = off and base * 0.05 or base * rng:NextNumber(0.4, 1.2)
				if neon then
					neon.Color = off and Color3.new(0.12, 0.12, 0.12) or neonColor
				end
				if buzz then
					buzz.Volume = off and 0 or buzz:GetAttribute("BaseVolume") or buzz.Volume
				end
				task.wait(rng:NextNumber(0.03, 0.16))
			end
			light.Brightness = base
			if neon then
				neon.Color = neonColor
			end
			-- rarely, one goes fully dark for a while
			if rng:NextNumber() < 0.08 then
				light.Enabled = false
				if neon then
					neon.Color = Color3.new(0.1, 0.1, 0.1)
				end
				task.wait(rng:NextNumber(2, 6))
				light.Enabled = true
				if neon then
					neon.Color = neonColor
				end
			end
		end
	end)
end

for _, l in CollectionService:GetTagged("LobbyFlicker") do
	if l:IsA("Light") then
		flicker(l)
	end
end
CollectionService:GetInstanceAddedSignal("LobbyFlicker"):Connect(function(l)
	if l:IsA("Light") then
		flicker(l)
	end
end)

-- ---------------------------------------------------------------- one-shot sounds
local audio = SoundService:WaitForChild("LobbyAudio", 10)
local oneShots = audio and audio:FindFirstChild("OneShots")

local anchor = Instance.new("Part")
anchor.Name = "LobbyOneShotAnchor"
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.Transparency = 1
anchor.Size = Vector3.one
anchor.Parent = workspace

local WEIGHTS = { DogBark = 5, Motorcycle = 2, Knock = 2, Whisper = 1, Stinger = 1, Static = 1 }
local function pick(): Sound?
	if not oneShots then
		return nil
	end
	local total = 0
	for _, s in oneShots:GetChildren() do
		total += WEIGHTS[s.Name] or 1
	end
	local r = rng:NextNumber() * total
	for _, s in oneShots:GetChildren() do
		r -= WEIGHTS[s.Name] or 1
		if r <= 0 then
			return s :: Sound
		end
	end
	return nil
end

task.spawn(function()
	task.wait(8)
	while true do
		task.wait(rng:NextNumber(14, 32))
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local template = pick()
		if root and template then
			-- close sounds (whisper) behind the player, others far off
			local near = template.Name == "Whisper" or template.Name == "Knock"
			local dist = near and rng:NextNumber(6, 14) or rng:NextNumber(60, 140)
			local dir
			if near then
				local look = root.CFrame.LookVector
				dir = (-look + root.CFrame.RightVector * rng:NextNumber(-0.6, 0.6)).Unit
			else
				local a = rng:NextNumber(0, math.pi * 2)
				dir = Vector3.new(math.cos(a), 0, math.sin(a))
			end
			anchor.Position = root.Position + dir * dist + Vector3.new(0, near and 1 or 3, 0)
			local s = template:Clone()
			s.Parent = anchor
			s.PlaybackSpeed = (s:GetAttribute("BaseSpeed") or 1) * rng:NextNumber(0.9, 1.08)
			s:Play()
			s.Ended:Once(function()
				s:Destroy()
			end)
			task.delay(20, function()
				if s.Parent then
					s:Destroy()
				end
			end)
		end
	end
end)

-- ---------------------------------------------------------------- the watcher
-- template lives in ReplicatedStorage.LobbyShared (LobbyBuilder puts it there), so it never stands in the world
local watcherTemplate = ReplicatedStorage.LobbyShared:WaitForChild("Watcher", 10)

if watcherTemplate and watcherTemplate:IsA("Model") then
	local watcher = watcherTemplate:Clone()
	for _, d in watcher:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
		end
	end
	watcher.Parent = nil
	local spotting = false

	task.spawn(function()
		task.wait(40)
		while true do
			task.wait(rng:NextNumber(45, 110))
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local cam = workspace.CurrentCamera
			local spots = CollectionService:GetTagged("LobbyWatchSpot")
			if root and cam and #spots > 0 and not spotting then
				-- a spot 50-160 studs away and currently off-screen-ish (it should already be there when you turn)
				local choices = {}
				for _, s in spots do
					if s:IsA("BasePart") then
						local d = (s.Position - root.Position).Magnitude
						local facing = cam.CFrame.LookVector:Dot((s.Position - cam.CFrame.Position).Unit)
						if d > 50 and d < 160 and facing < 0.5 then
							table.insert(choices, s)
						end
					end
				end
				if #choices > 0 then
					local spot = choices[rng:NextInteger(1, #choices)]
					spotting = true
					local face = CFrame.lookAt(spot.Position, Vector3.new(root.Position.X, spot.Position.Y, root.Position.Z))
					watcher:PivotTo(face)
					watcher.Parent = workspace
					local t0 = os.clock()
					local seen = nil
					while os.clock() - t0 < 25 do
						RunService.RenderStepped:Wait()
						local r2 = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if not r2 then
							break
						end
						local to = spot.Position + Vector3.new(0, 5, 0) - cam.CFrame.Position
						local dot = cam.CFrame.LookVector:Dot(to.Unit)
						if (r2.Position - spot.Position).Magnitude < 35 then
							break
						end
						if dot > 0.985 then
							seen = seen or os.clock()
							if os.clock() - seen > 0.35 then
								break
							end
						end
					end
					watcher.Parent = nil
					spotting = false
				end
			end
		end
	end)
end
