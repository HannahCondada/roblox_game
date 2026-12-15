-- JATOT - repair puzzles, owned and judged by the server (ServerScriptService.GuardSystems.GuardRepairs)
--
--   local puzzle = Repairs.make("wires" | "fuses" | "breakers", size?)
--   Repairs.open(player, { puzzle, key, at, title, onDone(player), onStrike(player), onClose(player, finished) })
--
-- The client only says "I joined terminal 2 to terminal 4"; the answer is judged here, so a client can never report a
-- finished repair. Every move checks: the session belongs to this player, they are alive and within reach of the box,
-- and moves are not faster than a hand. One player per box (key). A puzzle keeps its progress when the player leaves,
-- so somebody else can carry on.

local Kit = require(script.Parent:WaitForChild("GuardKit"))
local G = Kit.G
local rng = Kit.rng

local Repairs = {}

type Session = { id: number, player: Player, spec: any, last: number, open: boolean }
local byPlayer: { [Player]: Session } = {}
local byKey: { [string]: Session } = {}
local nextId = 0

-- ---------------------------------------------------------------- puzzles
local make = {}

function make.wires(size: number?)
	local n = math.clamp(size or rng:NextInteger(4, 5), 3, #G.Wires)
	local picked = {}
	local pool = {}
	for i = 1, #G.Wires do
		pool[i] = i
	end
	pool = Kit.shuffle(pool)
	for i = 1, n do
		picked[i] = pool[i]
	end
	local left, right = Kit.shuffle(picked), Kit.shuffle(picked)
	local same = true
	for i = 1, n do
		same = same and left[i] == right[i]
	end
	if same then
		left[1], left[2] = left[2], left[1]
	end
	return { kind = "wires", left = left, right = right, linked = {}, count = 0, strikes = 0, done = false }
end

function make.fuses(size: number?)
	local slots = {}
	for i = 1, 5 do
		slots[i] = { rating = Kit.pick(G.FuseRatings), state = "ok" }
	end
	local order = Kit.shuffle({ 1, 2, 3, 4, 5 })
	for i = 1, math.clamp(size or rng:NextInteger(2, 3), 1, 4) do
		slots[order[i]].state = "blown"
	end
	return { kind = "fuses", slots = slots, strikes = 0, done = false }
end

function make.breakers(size: number?)
	local n = math.clamp(size or rng:NextInteger(4, 5), 3, #G.BreakerNames)
	local all = {}
	for i = 1, #G.BreakerNames do
		all[i] = i
	end
	local order = Kit.shuffle(all)
	local seq = {}
	for i = 1, n do
		seq[i] = order[i]
	end
	return { kind = "breakers", seq = seq, at = 0, strikes = 0, done = false }
end

function Repairs.make(kind: string, size: number?): any
	return make[kind](size)
end

-- what the client may see (there is nothing secret in a wiring panel, only the result is the server's)
local function view(p: any): any
	if p.kind == "wires" then
		local linked = {}
		for i = 1, #p.left do
			linked[i] = p.linked[i] or 0
		end
		return { kind = p.kind, left = p.left, right = p.right, linked = linked }
	elseif p.kind == "fuses" then
		return { kind = p.kind, slots = p.slots }
	end
	return { kind = p.kind, seq = p.seq, at = p.at }
end

-- each judge returns: nil (ignored), false (wrong), true (right)
local judge = {}
function judge.wires(p: any, a: any, b: any): boolean?
	if type(a) ~= "number" or type(b) ~= "number" or not p.left[a] or not p.right[b] or p.linked[a] then
		return nil
	end
	for _, r in p.linked do
		if r == b then
			return nil
		end
	end
	if p.left[a] ~= p.right[b] then
		return false
	end
	p.linked[a] = b
	p.count += 1
	p.done = p.count >= #p.left
	return true
end
function judge.fuses(p: any, a: any, b: any): boolean?
	local s = type(a) == "number" and p.slots[a]
	if not s then
		return nil
	end
	if b == "pull" then
		if s.state == "blown" then
			s.state = "empty"
			return true
		end
		if s.state == "ok" then
			return false -- a good fuse
		end
		return nil
	end
	if s.state ~= "empty" or not table.find(G.FuseRatings, b) then
		return nil
	end
	if b ~= s.rating then
		return false
	end
	s.state = "ok"
	p.done = true
	for _, o in p.slots do
		if o.state ~= "ok" then
			p.done = false
		end
	end
	return true
end
function judge.breakers(p: any, a: any): boolean?
	if type(a) ~= "number" or not G.BreakerNames[a] then
		return nil
	end
	for i = 1, p.at do
		if p.seq[i] == a then
			return nil -- already up
		end
	end
	if p.seq[p.at + 1] ~= a then
		p.at = 0 -- a wrong breaker trips them all
		return false
	end
	p.at += 1
	p.done = p.at >= #p.seq
	return true
end

-- ---------------------------------------------------------------- sessions
function Repairs.isOpen(p: Player): boolean -- is a repair panel on this player's screen?
	return byPlayer[p] ~= nil and byPlayer[p].open
end

function Repairs.close(p: Player, finished: boolean?, quiet: boolean?)
	local s = byPlayer[p]
	if not s or not s.open then
		return
	end
	s.open = false
	byPlayer[p] = nil
	if byKey[s.spec.key] == s then
		byKey[s.spec.key] = nil
	end
	if not finished and not quiet then
		Kit.send(p, "repairClose", { id = s.id })
	end
	if s.spec.onClose then
		task.spawn(s.spec.onClose, p, finished == true)
	end
end

function Repairs.user(key: string): Player?
	local s = byKey[key]
	return s and s.player or nil
end

-- close whoever is at this box (the task or the emergency is over)
function Repairs.closeKey(key: string)
	local s = byKey[key]
	if s then
		Repairs.close(s.player)
	end
end

function Repairs.open(p: Player, spec: any): boolean
	if spec.puzzle.done or not Kit.near(p, spec.at, G.REACH) then
		return false
	end
	local holder = byKey[spec.key]
	if holder and holder.player ~= p then
		Kit.notice(p, string.format("Ginagamit na ni %s ang kahong ito. [%s is already at this box.]", holder.player.DisplayName, holder.player.DisplayName), 3)
		return false
	end
	Repairs.close(p)
	nextId += 1
	local s: Session = { id = nextId, player = p, spec = spec, last = 0, open = true }
	byPlayer[p] = s
	byKey[spec.key] = s
	Kit.send(p, "repairOpen", { id = s.id, title = spec.title, place = spec.place, view = view(spec.puzzle) })
	task.spawn(function()
		while s.open do
			task.wait(0.4)
			if s.open and not Kit.near(p, spec.at, G.REACH) then
				Repairs.close(p)
			end
		end
	end)
	return true
end

-- from the client: ("repair", sessionId, a, b)
function Repairs.move(p: Player, id: any, a: any, b: any)
	local s = byPlayer[p]
	if not s or s.id ~= id or not s.open then
		return
	end
	local now = os.clock()
	if now - s.last < 0.2 then
		return
	end
	s.last = now
	if not Kit.near(p, s.spec.at, G.REACH) then
		Repairs.close(p)
		return
	end
	local puzzle = s.spec.puzzle
	if puzzle.done then
		return
	end
	local ok = judge[puzzle.kind](puzzle, a, b)
	if ok == nil then
		return
	end
	if not ok then
		puzzle.strikes += 1
	end
	Kit.send(p, "repairUpdate", { id = s.id, ok = ok, view = view(puzzle), done = puzzle.done })
	if ok then
		Kit.sound("switch_click", s.spec.at, { Volume = 0.6, PlaybackSpeed = 0.8, RollOffMaxDistance = 40 })
	elseif s.spec.onStrike then
		task.spawn(s.spec.onStrike, p, puzzle.strikes)
	end
	if puzzle.done then
		local done = s.spec.onDone
		Repairs.close(p, true)
		task.spawn(done, p)
	end
end

function Repairs.reset()
	for p in table.clone(byPlayer) do
		Repairs.close(p)
	end
end

game:GetService("Players").PlayerRemoving:Connect(function(p)
	Repairs.close(p, false, true)
end)

return Repairs
