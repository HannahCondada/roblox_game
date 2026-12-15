-- JATOT - helpers shared by every Guard system (ServerScriptService.GuardSystems.GuardKit)
-- Who the Guard is, messages, prompts, carried items, claims and places.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local G = require(Modules:WaitForChild("GuardConfig"))
local Remotes = require(Modules:WaitForChild("Remotes"))
local Roles = require(Modules:WaitForChild("Roles"))
local Util = require(Modules:WaitForChild("Util"))
local Run = require(ServerStorage:WaitForChild("J_Lib"):WaitForChild("Run"))

local Kit = {}
Kit.rng = Random.new()
Kit.Run = Run
Kit.G = G
Kit.Util = Util

local rng = Kit.rng
local remote = Remotes.get(G.REMOTE)
local notice = Remotes.get("Notice")
Kit.remote = remote

local root = workspace:WaitForChild("GuardStation")
Kit.root = root
Kit.runtime = root:WaitForChild("Runtime")
Kit.assets = ServerStorage:WaitForChild("GuardAssets")

-- ---------------------------------------------------------------- shift and people
function Kit.shiftOn(): boolean
	return Run.active and workspace:GetAttribute("J_Survival") == true
end

function Kit.guard(): Player?
	return Run.playerFor(G.ROLE)
end

function Kit.isGuard(p: Player): boolean
	return Run.roleOf(p) == G.ROLE
end

-- the root part of a player who is on the shift, alive and on their feet
function Kit.able(p: Player): BasePart?
	if not p.Parent or not Run.inRun(p) or p:GetAttribute("J_Downed") == true then
		return nil
	end
	local c = p.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not h or h.Health <= 0 then
		return nil
	end
	return c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Kit.roleLabel(p: Player): string
	local r = Run.roleOf(p)
	return r and Roles.def[r] and Roles.def[r].label or "?"
end

function Kit.near(p: Player, pos: Vector3, dist: number): boolean
	local r = Kit.able(p)
	return r ~= nil and (r.Position - pos).Magnitude <= dist
end

-- ---------------------------------------------------------------- messages
function Kit.send(p: Player?, kind: string, data: any)
	if p and p.Parent == Players then
		remote:FireClient(p, kind, data)
	end
end

function Kit.sendAll(kind: string, data: any)
	for _, p in Run.players do
		remote:FireClient(p, kind, data)
	end
end

-- a card on the Guard's screen. level: "info" | "warn" | "danger" | "good" | "cctv"
function Kit.alert(level: string, title: string, body: string, dur: number?)
	Kit.send(Kit.guard(), "alert", { level = level, title = title, body = body, dur = dur or 7 })
end

function Kit.notice(p: Player?, text: string, dur: number?)
	if p and p.Parent == Players then
		notice:FireClient(p, text, dur or 4)
	end
end

-- a line over the walkie-talkie (who = the name shown). strange = distorted
function Kit.radio(p: Player?, who: string, text: string, strange: boolean?)
	local data = { who = who, text = text, strange = strange == true }
	if p then
		Kit.send(p, "radio", data)
	else
		Kit.sendAll("radio", data)
	end
end

function Kit.say(p: Player, text: string, dur: number?)
	Run.say(text, dur or 4, p)
end

-- Sounds the Guard needs that have no recording of their own yet: an existing one, re-pitched and (cut) shortened.
-- Upload a real one under the same name in Config.Sounds and it is used instead.
local STAND_IN = {
	electric_spark = { "electric_buzz_loop", 1.7, 0.35 },
	electric_buzz = { "electric_buzz_loop", 1, 1.2 },
	metal_rattle = { "door_glass_shut", 1.6 },
	scratch_metal = { "door_creak", 2.1 },
	keys_jingle = { "cashier_bell", 1.9, 0.5 },
	breaker_trip = { "knock_heavy", 1.5 },
	breaker_reset = { "switch_click", 0.55 },
	hammer_hit = { "knock", 1.5 },
	engine_start = { "motorcycle_passby", 0.7, 3.5 },
	fuel_pour = { "fuel_pour_loop", 1, 3 },
	generator_loop = { "transformer_hum_loop", 0.6 },
}
local Config = require(Modules:WaitForChild("Config"))

function Kit.makeSound(name: string, parent: Instance, props: { [string]: any }?): (Sound?, number?)
	local alt = STAND_IN[name]
	if not alt or Config.Sounds[name] then
		return Util.makeSound(name, parent, props), nil
	end
	local s = Util.makeSound(alt[1] :: string, parent, props)
	if s then
		s.PlaybackSpeed *= alt[2] :: number
	end
	return s, alt[3] :: number?
end

function Kit.sound(name: string, pos: Vector3, props: { [string]: any }?)
	local att = Instance.new("Attachment")
	att.Name = "GuardSound"
	att.Parent = workspace.Terrain
	att.WorldPosition = pos
	local s, cut = Kit.makeSound(name, att, props)
	if not s then
		att:Destroy()
		return
	end
	s:Play()
	if cut then
		task.delay(cut, function()
			if s.Parent then
				game:GetService("TweenService"):Create(s, TweenInfo.new(0.2), { Volume = 0 }):Play()
			end
		end)
	end
	game:GetService("Debris"):AddItem(att, cut and cut + 0.5 or 12)
end

-- ---------------------------------------------------------------- prompts
-- The server makes them disabled; GuardClient switches them on for the players they are meant for
-- (attribute Who = "Guard" | "Any"). Every trigger is checked again here.
-- o: at (Vector3), action, object, hold?, dist?, who?, fn(player)
export type Handle = { prompt: ProximityPrompt, part: BasePart, show: (Handle, boolean) -> (), Destroy: (Handle) -> () }

local Handle = {}
Handle.__index = Handle
function Handle:show(on: boolean)
	self.prompt:SetAttribute("J_Show", on)
end
function Handle:Destroy()
	self.part:Destroy()
end

function Kit.prompt(o: { [string]: any }): any
	local part = Instance.new("Part")
	part.Name = "Prompt"
	part.Size = Vector3.new(0.3, 0.3, 0.3)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Position = o.at
	local pp = Instance.new("ProximityPrompt")
	pp.Style = Enum.ProximityPromptStyle.Custom -- drawn by StarterGui.InteractionUI
	pp.ActionText = o.action
	pp.ObjectText = o.object or ""
	pp.HoldDuration = o.hold or 0
	pp.MaxActivationDistance = o.dist or 7.5
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.Enabled = false
	pp:SetAttribute("Who", o.who or "Guard")
	pp:SetAttribute("J_Show", o.hidden ~= true)
	pp:AddTag(G.PROMPT_TAG)
	pp.Parent = part
	part.Parent = Kit.runtime
	local busy = false
	pp.Triggered:Connect(function(p: Player)
		if busy or pp:GetAttribute("J_Show") ~= true or not Kit.shiftOn() then
			return
		end
		if (o.who or "Guard") == "Guard" and not Kit.isGuard(p) then
			return
		end
		if not Kit.near(p, part.Position, pp.MaxActivationDistance + 5) then
			return
		end
		busy = true
		local ok, err = pcall(o.fn, p)
		busy = false
		if not ok then
			warn("[J] guard prompt: " .. tostring(err))
		end
	end)
	return setmetatable({ prompt = pp, part = part }, Handle)
end

-- ---------------------------------------------------------------- toolbox and carried things
function Kit.useToolbox(p: Player)
	local c = p.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	local bag = p:FindFirstChildOfClass("Backpack")
	local tool = bag and bag:FindFirstChild("Toolbox")
	if hum and tool and tool:IsA("Tool") then
		hum:EquipTool(tool)
	end
end

-- weld a copy of an asset to the player's hand; returns a function that takes it away
function Kit.carry(p: Player, asset: string, offset: CFrame?): () -> ()
	local c = p.Character
	local hand = c and (c:FindFirstChild("LeftHand") or c:FindFirstChild("Left Arm")) :: BasePart?
	local t = Kit.assets:FindFirstChild(asset) :: Model?
	if not hand or not t then
		return function() end
	end
	local m = t:Clone()
	m.Name = "GuardCarry"
	m:PivotTo(hand.CFrame * (offset or CFrame.new(0, -1.6, 0)))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Massless = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			local w = Instance.new("WeldConstraint")
			w.Part0 = hand
			w.Part1 = d
			w.Parent = d
			d.Anchored = false
		end
	end
	m.Parent = c
	return function()
		m:Destroy()
	end
end

function Kit.spawnAsset(name: string, cf: CFrame): Model?
	local t = Kit.assets:FindFirstChild(name) :: Model?
	if not t then
		return nil
	end
	local m = t:Clone()
	m:PivotTo(cf)
	m.Parent = Kit.runtime
	return m
end

-- ---------------------------------------------------------------- claims: one task per light, fence panel, camera...
local claims: { [string]: boolean } = {}
function Kit.claim(key: string): boolean
	if claims[key] then
		return false
	end
	claims[key] = true
	return true
end
function Kit.free(key: string)
	claims[key] = nil
end
function Kit.claimed(key: string): boolean
	return claims[key] == true
end
function Kit.clearClaims()
	table.clear(claims)
end

function Kit.pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

function Kit.shuffle<T>(list: { T }): { T }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = rng:NextInteger(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

-- ---------------------------------------------------------------- place names (for the radio and the tasks)
local PLACES = {
	{ "Tindahan [Store]", Vector3.new(0, 0, 13), 24 },
	{ "Mga pompa [Pumps]", Vector3.new(0, 0, -40), 26 },
	{ "Main Electrical Room", Vector3.new(42, 0, 36), 16 },
	{ "Generator Room", Vector3.new(-30, 0, 56), 17 },
	{ "Likod na gate [Rear gate]", Vector3.new(-1, 0, 74), 14 },
	{ "CR [Restroom]", Vector3.new(-70, 0, 5), 18 },
	{ "Paradahan [Parking]", Vector3.new(72, 0, -30), 26 },
	{ "Harapan [Main entrance]", Vector3.new(0, 0, -85), 45 },
	{ "Kaliwang bakod [Left fence]", Vector3.new(-105, 0, 10), 60 },
	{ "Kanang bakod [Right fence]", Vector3.new(105, 0, 10), 60 },
	{ "Likod [Rear yard]", Vector3.new(10, 0, 55), 70 },
}
function Kit.placeName(pos: Vector3): string
	local best, bd = "Istasyon [Station]", math.huge
	for _, pl in PLACES do
		local d = (Vector3.new(pos.X, 0, pos.Z) - (pl[2] :: Vector3)).Magnitude / (pl[3] :: number)
		if d < 1.3 and d < bd then
			best, bd = pl[1] :: string, d
		end
	end
	return best
end

return Kit
