-- JATOT - the Guard's scares (ServerScriptService.GuardSystems.GuardHorror)
-- Small, rare and never in the way of a repair: no damage, no chase, no gore, nothing that hides a puzzle. (The creatures that can
-- chase and hurt are GuardAnomaly.)
-- Horror.try() obeys one shared gap, so two tasks can't stack their scares. Ordinary tasks never call it.

local ServerStorage = game:GetService("ServerStorage")

local Kit = require(script.Parent:WaitForChild("GuardKit"))
local Power = require(script.Parent:WaitForChild("GuardPower"))
local Doors = require(script.Parent:WaitForChild("GuardDoors"))
local NPC = require(ServerStorage:WaitForChild("J_Lib"):WaitForChild("NPC"))
local Remotes = require(game:GetService("ReplicatedStorage").Modules.Remotes)

local G = Kit.G
local rng = Kit.rng
local Horror = {}
local lastAt = -1e9
local token = 0 -- bumps when the shift ends; running scares stop

local function horrorRemote(): RemoteEvent
	return Remotes.get("Horror")
end

-- a still figure that is gone once nobody is looking
function Horror.figure(at: Vector3, lookAt: Vector3, life: number?)
	local my = token
	local m = NPC.spawn("Silhouette", CFrame.lookAt(at, Vector3.new(lookAt.X, at.Y, lookAt.Z)), { noCCTV = true })
	local hrp = m:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		hrp.Anchored = true -- it only stands there
	end
	task.spawn(function()
		NPC.vanishWhenUnseen(m, life or 9)
	end)
	task.delay((life or 9) + 4, function()
		if my == token and m.Parent then
			NPC.despawn(m)
		end
	end)
	return m
end

local function beyondFence(pos: Vector3): Vector3
	-- the nearest edge of the lot, a little way out in the grass
	local dl, dr, db = pos.X + 110, 110 - pos.X, 74 - pos.Z
	if db <= dl and db <= dr then
		return Vector3.new(math.clamp(pos.X + rng:NextNumber(-22, 22), -90, 90), 0.2, 74 + rng:NextNumber(14, 26))
	elseif dl < dr then
		return Vector3.new(-110 - rng:NextNumber(10, 15), 0.2, math.clamp(pos.Z + rng:NextNumber(-22, 22), -60, 66))
	end
	return Vector3.new(110 + rng:NextNumber(10, 22), 0.2, math.clamp(pos.Z + rng:NextNumber(-22, 22), -60, 66))
end

local kinds = {}

function kinds.behind(p: Player)
	horrorRemote():FireClient(p, "BehindYou") -- HorrorClient: a shape right behind this player only
end

function kinds.footsteps(p: Player)
	horrorRemote():FireClient(p, "Footsteps")
end

function kinds.otherlight(_p: Player, pos: Vector3)
	local best, bd = nil, math.huge
	for id, post in Power.posts do
		local d = (post.box - pos).Magnitude
		if post.on and d > 25 and d < bd and not Kit.claimed("post:" .. id) then
			best, bd = id, d
		end
	end
	if not best then
		return
	end
	local id = best :: string
	Kit.claim("post:" .. id)
	Power.blink(id, 4, false)
	local my = token
	task.delay(rng:NextNumber(14, 26), function()
		if my == token then
			Power.blink(id, 5, true)
			Kit.free("post:" .. id)
		end
	end)
end

function kinds.flicker(_p: Player, pos: Vector3)
	for id, post in Power.posts do
		if (post.box - pos).Magnitude < 14 and post.on then
			Power.blink(id, 7, true)
		end
	end
end

function kinds.figure(p: Player, pos: Vector3)
	local r = Kit.able(p)
	Horror.figure(beyondFence(pos), r and r.Position or pos, 10)
end

function kinds.knock(_p: Player, pos: Vector3)
	for _ = 1, 3 do
		Kit.sound("knock_heavy", pos + Vector3.new(0, 2, 0), { Volume = 0.9, PlaybackSpeed = 0.75, RollOffMaxDistance = 70 })
		task.wait(0.75)
	end
end

function kinds.scratch(_p: Player, pos: Vector3)
	local at = beyondFence(pos)
	local edge = pos:Lerp(at, 0.35)
	for _ = 1, 3 do
		Kit.sound("scratch_metal", edge + Vector3.new(0, 3, 0), { Volume = 0.9, PlaybackSpeed = rng:NextNumber(0.8, 1.05), RollOffMaxDistance = 70 })
		task.wait(rng:NextNumber(0.9, 1.5))
	end
end

function kinds.name(p: Player, pos: Vector3)
	Kit.sound("whisper", beyondFence(pos):Lerp(pos, 0.5) + Vector3.new(0, 4, 0), { Volume = 1, PlaybackSpeed = 0.8, RollOffMaxDistance = 90 })
	Kit.say(p, string.format("<i>“%s…”</i>", p.DisplayName), 4)
end

function kinds.rattle()
	Doors.rattle("RearGate", 3)
end

-- a teammate's voice on the radio, saying something they never said
function kinds.voice(p: Player)
	local lines = {
		"Nasa likod mo ako. [I'm right behind you.]",
		"Buksan mo ang gate. Ako 'to. [Open the gate. It's me.]",
		"Huwag kang bumalik sa tindahan. [Don't come back to the store.]",
		"Sino 'yung kasama mo diyan? [Who is that with you?]",
		"Patayin mo ang ilaw. Nakikita niya tayo. [Turn off the light. It can see us.]",
	}
	local others = {}
	for _, q in Kit.Run.players do
		if q ~= p then
			table.insert(others, q.DisplayName)
		end
	end
	Kit.radio(p, #others > 0 and Kit.pick(others) or "???", Kit.pick(lines), true)
end

-- the Guard's flashlight stutters for a few seconds
function kinds.flash(p: Player)
	Remotes.get("Anomaly"):FireClient(p, "fx", "flashlight", rng:NextNumber(2.5, 5))
end

-- a shadow slides over the ground with nothing standing there to cast it
function kinds.shadow(p: Player)
	Remotes.get("Anomaly"):FireClient(p, "fx", "shadow")
end

-- the walkie-talkie opens by itself
function kinds.hiss(p: Player)
	Remotes.get("Anomaly"):FireClient(p, "fx", "static", 2.5)
end

-- something heavy, or with hooves, walks past out of sight. Everybody near hears it
function kinds.steps(_p: Player, pos: Vector3)
	local at = beyondFence(pos):Lerp(pos, 0.35)
	local name = rng:NextNumber() < 0.5 and "ent_hoof" or "ent_step_kapre"
	for i = 1, 6 do
		Kit.sound(name, at + Vector3.new(i * 2.2, 0, 0), { Volume = 0.6, RollOffMinDistance = 12, RollOffMaxDistance = 80 })
		task.wait(name == "ent_hoof" and 0.4 or 0.9)
	end
end

-- GuardAnomaly: a scare point may become an encounter instead, and nothing is stacked on a running one
Horror.hook = nil :: ((Player, Vector3) -> boolean)?
function Horror.quiet(): number -- seconds since the last scare
	return os.clock() - lastAt
end

-- try one scare from a list; chance 0..1. Returns true when something happened.
function Horror.try(p: Player?, pos: Vector3, list: { string }, chance: number, delay: number?): boolean
	if not p or not Kit.able(p) or rng:NextNumber() > chance then
		return false
	end
	if os.clock() - lastAt < G.Pace.SCARE_GAP then
		return false
	end
	lastAt = os.clock()
	if Horror.hook and Horror.hook(p, pos) then
		return true
	end
	local my = token
	local name = Kit.pick(list)
	task.delay(delay or rng:NextNumber(0.6, 3), function()
		if my ~= token or not p.Parent then
			return
		end
		local ok, err = pcall(kinds[name], p, pos)
		if not ok then
			warn("[J] guard scare " .. name .. ": " .. tostring(err))
		end
	end)
	Kit.Run.log("guard scare " .. name)
	return true
end

-- used by the power failure, which paces its own
function Horror.play(name: string, p: Player, pos: Vector3)
	lastAt = os.clock()
	task.spawn(function()
		local ok, err = pcall(kinds[name], p, pos)
		if not ok then
			warn("[J] guard scare " .. name .. ": " .. tostring(err))
		end
	end)
end

function Horror.reset()
	token += 1
	lastAt = -1e9
end

return Horror
