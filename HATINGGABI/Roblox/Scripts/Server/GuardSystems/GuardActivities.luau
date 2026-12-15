-- JATOT - what each Guard task does in the world (ServerScriptService.GuardSystems.GuardActivities)
-- One function per kind in GuardConfig.Tasks. It sets the task up and returns true, or returns false when it can't
-- happen right now (then another kind is drawn). Everything it makes goes through t:own / t:prompt / t:claim, so
-- ending the task always puts the station back.

local Kit = require(script.Parent:WaitForChild("GuardKit"))
local Power = require(script.Parent:WaitForChild("GuardPower"))
local Repairs = require(script.Parent:WaitForChild("GuardRepairs"))
local Doors = require(script.Parent:WaitForChild("GuardDoors"))
local Horror = require(script.Parent:WaitForChild("GuardHorror"))
local Tasks = require(script.Parent:WaitForChild("GuardTasks"))

local G = Kit.G
local rng = Kit.rng
local root = Kit.root

local A = {}
A.viewing = {} :: { [Player]: { cam: number, since: number } } -- from CCTVClient, through GuardService
A.waitingChoice = {} :: { [number]: (Player, string) -> () } -- task id -> answer to a question card
A.cards = {} :: { [number]: any } -- the open cards, sent again to a Guard who reconnects

local function step(text: string): any
	return { text = text, done = false }
end

-- ask the Guard a question; the answer comes back through GuardService ("answer", taskId, optionId)
local function ask(t: any, p: Player, title: string, body: string, options: { { string } }, fn: (Player, string) -> ())
	A.waitingChoice[t.id] = function(q: Player, choice: string)
		if t.ended or not Kit.isGuard(q) then
			return
		end
		for _, o in options do
			if o[1] == choice then
				A.waitingChoice[t.id] = nil
				A.cards[t.id] = nil
				fn(q, choice)
				return
			end
		end
	end
	t:own(function()
		A.waitingChoice[t.id] = nil
		A.cards[t.id] = nil
		Kit.send(Kit.guard(), "askClose", { id = t.id })
	end)
	A.cards[t.id] = { id = t.id, title = title, body = body, options = options }
	Kit.send(p, "ask", A.cards[t.id])
end

local function panel(id: string): Model
	return root.Electrical:FindFirstChild(id) :: Model
end
local function panelFront(m: Model): Vector3
	return (m:GetPivot() * CFrame.new(0, 0, -1.6)).Position
end
local function doorOf(m: Model): Model?
	for _, d in m:GetChildren() do
		if d:IsA("Model") and d:GetAttribute("ClosedCF") then
			return d
		end
	end
	return nil
end

-- a box with a puzzle in it: prompt -> door opens -> puzzle -> door closes
local function repairBox(t: any, o: any): any
	local key = "task:" .. t.id .. ":" .. (o.key or "box")
	local h
	h = t:prompt({
		at = o.at,
		action = o.action or "Buksan ang kahon [Open the box]",
		object = o.object,
		who = o.who,
		dist = o.dist,
		fn = function(p: Player)
			if o.leaf then
				Power.swing(o.leaf, true)
			end
			if Kit.isGuard(p) then
				Kit.useToolbox(p)
			end
			Repairs.open(p, {
				puzzle = o.puzzle, key = key, at = o.at, title = o.title or t.title, place = t.place,
				onStrike = function()
					Power.spark(o.spark or o.at)
				end,
				onClose = function(_, finished)
					if not finished and o.leaf and not Repairs.user(key) then
						Power.swing(o.leaf, false)
					end
				end,
				onDone = function(q: Player)
					if t.ended then
						return
					end
					h:show(false)
					if o.leaf then
						task.delay(0.8, Power.swing, o.leaf, false)
					end
					o.done(q)
				end,
			})
		end,
	})
	t:own(function()
		Repairs.closeKey(key)
		if o.leaf then
			Power.swing(o.leaf, false)
		end
	end)
	return h
end

-- ======================================================================================
-- 4.1 perimeter lights
-- ======================================================================================
Tasks.register("light", function(t)
	if Power.isCut("perimeter") then
		return false
	end
	local pool = {}
	for id, post in Power.posts do
		if post.on and not Kit.claimed("post:" .. id) then
			table.insert(pool, post)
		end
	end
	if #pool == 0 then
		return false
	end
	local post = Kit.pick(pool)
	t:claim("post:" .. post.id)
	Power.blink(post.id, rng:NextInteger(4, 8), false)
	t:own(function()
		Power.post(post.id, true) -- whatever happens, the lamp works again when the task is gone
	end)
	t.place = post.name
	t.pos = post.box
	t.desc = "Namatay ang ilaw sa " .. post.name .. ". Ayusin ang electrical box sa poste. [A perimeter light went out. Repair the box on its post.]"
	t.steps = { step("Pumunta sa poste at buksan ang kahon [Open the box on the post]"), step("Ikabit nang tama ang mga koneksyon [Reconnect the circuit]") }
	local fuses = rng:NextNumber() < 0.35
	repairBox(t, {
		at = post.box, object = "Electrical box · " .. post.name, leaf = post.door,
		puzzle = Repairs.make(fuses and "fuses" or "wires", fuses and 2 or rng:NextInteger(3, 4 + math.min(1, math.floor((workspace:GetAttribute("J_Threat") or 0) / 2)))),
		done = function(p)
			t:step(1)
			Kit.sound("electric_buzz", post.box, { Volume = 0.4, RollOffMaxDistance = 40 })
			if not t.ordinary then
				Horror.try(p, post.box, { "behind", "otherlight", "flicker", "figure" }, 0.45, rng:NextNumber(1.5, 4))
			end
			t:finish(p)
			Power.blink(post.id, 3, true)
		end,
	})
	return true
end)

-- ======================================================================================
-- 4.2 fence
-- ======================================================================================
local function showModel(m: Instance?, on: boolean)
	if m then
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Transparency = on and 0 or 1
			end
		end
	end
end

local function fenceSpots(kind: string): { Model }
	local out = {}
	for _, m in root.Fence:GetChildren() do
		if m:GetAttribute("Repairable") == kind and not Kit.claimed("fence:" .. m.Name) then
			table.insert(out, m)
		end
	end
	return out
end

local function fenceTask(t: any, kind: string, points: { CFrame }, action: string, sound: string, hold: number): boolean
	local spots = fenceSpots(kind)
	if #spots == 0 then
		return false
	end
	local m = Kit.pick(spots)
	t:claim("fence:" .. m.Name)
	local bad = root.Fence:FindFirstChild(m.Name .. "_Loose")
	showModel(m, false)
	showModel(bad, true)
	t:own(function()
		showModel(bad, false)
		showModel(m, true)
	end)
	local pv = m:GetPivot()
	t.pos = pv.Position + Vector3.new(0, 3.5, 0)
	t.place = pv.Position.X < 0 and "Kaliwang bakod [Left fence]" or "Kanang bakod [Right fence]"
	local left = #points
	for _, off in points do
		local at = (pv * off).Position
		local h
		h = t:prompt({
			at = at, action = action, object = t.title, hold = hold, dist = 7,
			fn = function(p)
				Kit.useToolbox(p)
				h:Destroy()
				left -= 1
				Kit.sound(sound, at, { Volume = 0.8, PlaybackSpeed = rng:NextNumber(0.9, 1.1), RollOffMaxDistance = 60 })
				if left > 0 then
					t:note(1, string.format("%s (%d/%d)", t.steps[1].text:gsub(" %(%d+/%d+%)$", ""), #points - left, #points))
					if not t.ordinary and left == 1 then
						Horror.try(p, at, { "scratch", "figure", "name" }, 0.4, 0.5)
					end
				else
					t:finish(p)
				end
			end,
		})
	end
	return true
end

Tasks.register("fence_mesh", function(t)
	t.desc = "May maluwag na bahagi ng bakod. Higpitan ang alambre sa tatlong punto. [Part of the fence came loose. Tighten the wire at three points.]"
	t.steps = { step("Higpitan ang alambre [Tighten the wire]") }
	return fenceTask(t, "mesh", { CFrame.new(-4.4, 5.6, 1), CFrame.new(-4.4, 2.4, 1), CFrame.new(1.5, 4.2, 1) }, "Higpitan [Tighten]", "metal_rattle", 1.6)
end)

Tasks.register("fence_sheet", function(t)
	t.desc = "Natanggal sa pako ang isang yero sa bakod. Ipako ulit. [A metal sheet is hanging off the fence. Nail it back.]"
	t.steps = { step("Ipako ang yero [Nail the sheet]") }
	return fenceTask(t, "sheet", { CFrame.new(1.4, 5.4, 1), CFrame.new(-1.8, 5.4, 1), CFrame.new(1.4, 1.8, 1), CFrame.new(-1.8, 1.8, 1) }, "Ipako [Hammer]", "hammer_hit", 1.1)
end)

-- ======================================================================================
-- 4.2 / 4.6 the rear gate and the restricted rooms
-- ======================================================================================
-- close and lock one door; calls back when it is locked
local function secure(t: any, id: string, onLocked: (Player) -> ())
	local d = Doors.all[id]
	Doors.suspend(id, true)
	local shut, lock
	shut = t:prompt({
		at = d.at, action = "Isara [Close]", object = d.name, dist = 8,
		fn = function()
			shut:show(false)
			Doors.set(id, false)
			task.wait(1)
			if not t.ended then
				lock:show(true)
			end
		end,
	})
	lock = t:prompt({
		at = d.at, action = "I-lock [Lock it]", object = d.name, dist = 8, hold = 1.4, hidden = true,
		fn = function(p)
			lock:show(false)
			Kit.sound("keys_jingle", d.at, { Volume = 0.7, RollOffMaxDistance = 40 })
			Doors.setLocked(id, true)
			onLocked(p)
		end,
	})
	return {
		reopen = function()
			Doors.set(id, true, 0.5)
			lock:show(false)
			shut:show(true)
		end,
	}
end

local function releaseDoor(t: any, id: string)
	t:own(function()
		if Doors.all[id].open then
			Doors.set(id, false, nil, true)
			Doors.setLocked(id, true)
		end
		Doors.suspend(id, false)
	end)
end

Tasks.register("gate", function(t)
	if Doors.all.RearGate.open or not t:claim("door:RearGate") then
		return false
	end
	Doors.set("RearGate", true, rng:NextNumber(0.35, 0.8))
	releaseDoor(t, "RearGate")
	t.pos = Doors.all.RearGate.at
	t.desc = "Bukas ang gate sa likod at tanggal ang padlock. Isara at i-lock. [The rear gate is open and the padlock is off. Close it and lock it.]"
	t.steps = { step("Isara at i-padlock ang gate [Close and padlock the gate]") }
	local again = false
	local s
	s = secure(t, "RearGate", function(p)
		if not t.ordinary and not again and rng:NextNumber() < 0.3 then
			-- it was locked. Now it isn't.
			again = true
			t:note(1, "Bantayan sandali ang gate… [Watch the gate for a moment…]")
			task.spawn(Doors.rattle, "RearGate", 2)
			task.delay(6, function()
				if not t.ended then
					s.reopen()
					t:note(1, "Bumukas ulit. I-lock mo ulit. [It opened again. Lock it again.]")
				end
			end)
			return
		end
		if not t.ordinary then
			Horror.try(p, t.pos, { "rattle", "name", "figure" }, 0.4, 2.5)
		end
		t:finish(p, again and 1.3 or 1)
	end)
	return true
end)

Tasks.register("rooms", function(t)
	if Doors.everyone or Kit.claimed("door:ElectricalRoom") or Kit.claimed("door:GeneratorRoom") then
		return false
	end
	t:claim("door:ElectricalRoom")
	t:claim("door:GeneratorRoom")
	t.desc = "Naiwang bukas ang Main Electrical Room at Generator Room. Isara at i-lock pareho. [Both restricted rooms were left open. Close and lock them.]"
	t.steps = { step("Main Electrical Room"), step("Generator Room") }
	t.pos = Doors.all.ElectricalRoom.at
	t.place = "Mga silid sa likod [Rear rooms]"
	local left = 2
	for i, id in { "ElectricalRoom", "GeneratorRoom" } do
		Doors.set(id, true, rng:NextNumber(0.5, 1))
		releaseDoor(t, id)
		secure(t, id, function(p)
			left -= 1
			if left == 0 then
				t:finish(p)
			else
				t:step(i)
				t:move(Doors.all[i == 1 and "GeneratorRoom" or "ElectricalRoom"].at, t.place)
				if not t.ordinary then
					Horror.try(p, Doors.all[id].at, { "knock", "footsteps" }, 0.35, 2)
				end
			end
		end)
	end
	return true
end)

-- ======================================================================================
-- ordinary rounds
-- ======================================================================================
Tasks.register("patrol", function(t)
	local points = Kit.shuffle({
		{ "Harapan [Main entrance]", Vector3.new(30, 4, -77.5) },
		{ "CR [Restroom]", Vector3.new(-63, 4, 10) },
		{ "Generator Room", Vector3.new(-20, 4, 46) },
		{ "Likod na gate [Rear gate]", Vector3.new(6, 4, 70) },
		{ "Kanang bakod [Right fence]", Vector3.new(105, 4, 22) },
		{ "Kaliwang bakod [Left fence]", Vector3.new(-105, 4, 28) },
		{ "Paradahan [Parking]", Vector3.new(76, 4, -15) },
	})
	t.desc = "Umikot at tingnan ang tatlong lugar. [Walk your round and check three places.]"
	t.place = "Paligid [Perimeter]"
	t.pos = points[1][2]
	local left = { 1, 2, 3 }
	for i = 1, 3 do
		t.steps[i] = step(points[i][1] :: string)
		local h
		h = t:prompt({
			at = points[i][2], action = "Tingnan ang paligid [Check the area]", object = points[i][1], hold = 0.8, dist = 10,
			fn = function(p)
				h:Destroy()
				table.remove(left, table.find(left, i) :: number)
				if #left == 0 then
					t:finish(p)
				else
					t:step(i)
					t:move(points[left[1]][2] :: Vector3, t.place)
				end
			end,
		})
	end
	t.ordinary = true
	return true
end)

-- ======================================================================================
-- 4.3 breakers
-- ======================================================================================
local PANELS = {
	store = { "BreakerPanel_Main", "Tindahan [Store]", "Main Electrical Room" },
	canopy = { "BreakerPanel_Canopy", "Mga pompa [Pump canopy]", "Kanang pader ng tindahan [Store, right wall]" },
	cr = { "BreakerPanel_CR", "CR [Restroom]", "Harap ng CR [Restroom front]" },
}
Tasks.register("breaker", function(t)
	local pool = {}
	for area in PANELS do
		if not Power.isCut(area) then
			table.insert(pool, area)
		end
	end
	if #pool == 0 then
		return false
	end
	local area = Kit.pick(pool)
	local info = PANELS[area]
	local m = panel(info[1])
	t:claim("area:" .. area)
	Power.cut(area, "breaker")
	Power.lamps(m, "fault")
	Kit.sound("breaker_trip", m:GetPivot().Position, { Volume = 0.9, RollOffMaxDistance = 120 })
	t:own(function()
		Power.restore(area, "breaker")
		Power.lamps(m, "ok")
	end)
	t.pos = panelFront(m)
	t.place = info[3]
	t.desc = string.format("Nag-trip ang breaker: walang ilaw sa %s. I-reset sa panel: %s. [A breaker tripped and one area is dark. Reset it at its panel.]", info[2], info[3])
	t.steps = { step("Buksan ang breaker panel [Open the breaker panel]"), step("Itaas ang mga breaker ayon sa listahan [Raise the breakers in the listed order]") }
	repairBox(t, {
		at = t.pos, object = "Breaker panel · " .. info[2], leaf = doorOf(m), who = "Any", spark = m:GetPivot().Position,
		action = "Buksan ang panel [Open the panel]",
		puzzle = Repairs.make("breakers"),
		done = function(p)
			t:step(1)
			Kit.sound("breaker_reset", t.pos, { Volume = 0.9, RollOffMaxDistance = 80 })
			if not t.ordinary then
				Horror.try(p, t.pos, { "footsteps", "knock", "behind" }, 0.35, 3)
			end
			t:finish(p)
		end,
	})
	return true
end)

-- ======================================================================================
-- 4.4 generator
-- ======================================================================================
local genModel = panel("Generator")
local genSound: Sound? = nil
local genToken = 0
function A.runGenerator(seconds: number?)
	genToken += 1
	local my = genToken
	local body = genModel:FindFirstChild("Generator") :: BasePart
	if not genSound then
		genSound = Kit.makeSound("generator_loop", body, { Looped = true, Volume = 0.55, RollOffMinDistance = 10, RollOffMaxDistance = 75 })
		if genSound then
			genSound:SetAttribute("IntroSound", true) -- StationQuiet mutes every other loop at the station
		end
	end
	local smoke = body:FindFirstChild("Exhaust") and (body :: any).Exhaust:FindFirstChild("Smoke")
	if seconds == 0 then
		if genSound then
			genSound:Stop()
		end
		smoke.Enabled = false
		return
	end
	if genSound then
		genSound:Play()
	end
	smoke.Enabled = true
	Power.lamps(genModel, "ok")
	task.delay(seconds or 35, function()
		if genToken == my then
			A.runGenerator(0)
		end
	end)
end

local function genPart(name: string, on: boolean)
	local p = genModel:FindFirstChild(name)
	if p and p:IsA("BasePart") then
		p.Transparency = on and 0 or 1
	end
end
-- Blender metres on the generator -> world
local function genAt(x: number, y: number, z: number): Vector3
	return (genModel:GetPivot() * CFrame.new(-x * 3.3, z * 3.3, y * 3.3)).Position
end

Tasks.register("generator", function(t)
	if not t:claim("generator") then
		return false
	end
	t.pos = genAt(0.3, -0.9, 1)
	t.place = "Generator Room"
	Power.lamps(genModel, "fault")
	t:own(function()
		Power.lamps(genModel, "ok")
		genPart("Generator_CableLoose", false)
		genPart("Generator_CableFixed", true)
		genPart("Generator_FuseCover", true)
		genPart("Generator_Cap", true)
	end)
	local variant = Kit.pick({ "fuel", "fuse", "cable" })

	local start
	start = t:prompt({
		at = genAt(0.79, -0.6, 0.95), action = "Paandarin [Start it]", object = "Generator", hold = 1.2, hidden = true,
		fn = function(p)
			start:show(false)
			Kit.sound("switch_click", t.pos, { Volume = 0.8 })
			A.runGenerator(35)
			if not t.ordinary then
				Horror.try(p, t.pos, { "voice", "knock", "behind" }, 0.35, 6)
			end
			t:finish(p)
		end,
	})
	local function ready(i: number)
		t:step(i)
		t:move(genAt(0.79, -0.6, 0.95), "Generator Room")
		start:show(true)
	end

	if variant == "fuel" then
		t.desc = "Halos ubos ang krudo ng generator. Kumuha ng krudo sa tangke at isalin. [The generator is low on diesel. Fill the can at the tank and pour it in.]"
		t.steps = { step("Kunin ang galon sa tangke [Take the can at the fuel tank]"), step("Isalin sa generator [Pour it into the generator]"), step("Paandarin ang generator [Start the generator]") }
		t.pos = Vector3.new(-15.6, 2, 54.6)
		t.place = "Tangke ng krudo [Fuel tank]"
		local can = root.Equipment.JerryCan
		local pour, holder, drop
		t:own(function()
			showModel(can, true)
			if drop then
				drop()
			end
		end)
		local take
		take = t:prompt({
			at = Vector3.new(-15.6, 2, 54.8), action = "Punuin ang galon [Fill the can]", object = "Krudo [Diesel]", hold = 2,
			fn = function(p)
				take:show(false)
				showModel(can, false)
				Kit.sound("fuel_pour", t.pos, { Volume = 0.5, RollOffMaxDistance = 40 })
				holder = p
				drop = Kit.carry(p, "JerryCan", CFrame.new(0, -1.9, 0))
				t:step(1)
				genPart("Generator_Cap", false)
				t:move(genAt(1.07, -0.5, 1.3), "Generator Room")
				pour:show(true)
				-- put the can back if the carrier goes down or leaves
				task.spawn(function()
					while not t.ended and not t.steps[2].done do
						task.wait(1)
						if not Kit.able(p) and not t.ended and not t.steps[2].done then
							drop()
							drop = nil
							holder = nil
							showModel(can, true)
							pour:show(false)
							take:show(true)
							t:note(1, "Kunin ulit ang galon sa tangke [Take the can again]")
							t.steps[1].done = false
							t:move(Vector3.new(-15.6, 2, 54.6), "Tangke ng krudo [Fuel tank]")
							return
						end
					end
				end)
			end,
		})
		pour = t:prompt({
			at = genAt(1.07, -0.5, 1.3), action = "Isalin ang krudo [Pour the fuel]", object = "Generator", hold = 3.5, hidden = true,
			fn = function(p)
				if p ~= holder then
					Kit.notice(p, "Wala kang dalang krudo. [You have no fuel with you.]", 3)
					return
				end
				pour:show(false)
				t.steps[2].done = true
				if drop then
					drop()
					drop = nil
				end
				showModel(can, true)
				genPart("Generator_Cap", true)
				ready(2)
			end,
		})
	elseif variant == "fuse" then
		t.desc = "Pumutok ang fuse ng generator. Palitan ang mga sunog. [The generator blew its fuses. Replace the burnt ones.]"
		t.steps = { step("Palitan ang mga sunog na fuse [Replace the burnt fuses]"), step("Paandarin ang generator [Start the generator]") }
		genPart("Generator_FuseCover", false)
		repairBox(t, {
			at = genAt(0.3, -0.7, 0.93), object = "Fuse box · Generator", action = "Tingnan ang fuse [Check the fuses]",
			spark = genAt(0.55, -0.4, 0.93), puzzle = Repairs.make("fuses"),
			done = function()
				genPart("Generator_FuseCover", true)
				ready(1)
			end,
		})
	else
		t.desc = "May natanggal na kable sa generator. Ikabit ulit. [A cable came off the generator. Reconnect it.]"
		t.steps = { step("Ikabit ang kable [Reconnect the cable]"), step("Paandarin ang generator [Start the generator]") }
		genPart("Generator_CableLoose", true)
		genPart("Generator_CableFixed", false)
		local h
		h = t:prompt({
			at = genAt(-0.1, -0.7, 0.5), action = "Ikabit ang kable [Reconnect]", object = "Generator", hold = 2.2,
			fn = function(p)
				Kit.useToolbox(p)
				h:show(false)
				genPart("Generator_CableLoose", false)
				genPart("Generator_CableFixed", true)
				Power.spark(genAt(0, -0.35, 0.55))
				ready(1)
			end,
		})
	end
	return true
end)

-- ======================================================================================
-- 4.5 parked vehicles
-- ======================================================================================
local VEHICLE_SPOTS = {
	{ CFrame.new(57, 0.2, -32) * CFrame.Angles(0, math.rad(180), 0), "Paradahan [Parking area]" },
	{ CFrame.new(77, 0.2, -31) * CFrame.Angles(0, math.rad(4), 0), "Paradahan [Parking area]" },
	{ CFrame.new(87, 0.2, -32) * CFrame.Angles(0, math.rad(176), 0), "Paradahan [Parking area]" },
	{ CFrame.new(88, 0.2, 40) * CFrame.Angles(0, math.rad(-120), 0), "Likod, kanan [Rear right corner]" },
	{ CFrame.new(-84, 0.2, 48) * CFrame.Angles(0, math.rad(60), 0), "Likod, kaliwa [Rear left corner]" },
}

Tasks.register("vehicle", function(t)
	local open = {}
	for i, s in VEHICLE_SPOTS do
		local clear = true
		for _, p in Kit.Run.players do
			local r = Kit.able(p)
			if r and (r.Position - (s[1] :: CFrame).Position).Magnitude < 45 then
				clear = false -- it must not appear in front of anyone
			end
		end
		if clear and not Kit.claimed("park:" .. i) then
			table.insert(open, i)
		end
	end
	if #open == 0 then
		return false
	end
	local i = Kit.pick(open)
	t:claim("park:" .. i)
	local cf, place = VEHICLE_SPOTS[i][1] :: CFrame, VEHICLE_SPOTS[i][2] :: string
	local car = Kit.spawnAsset(rng:NextNumber() < 0.5 and "SedanCream" or "SedanBlue", cf)
	if not car then
		return false
	end
	car.Name = "ParkedVehicle"
	local hull = Instance.new("Part")
	hull.Name = "Collider"
	hull.Size = Vector3.new(5.4, 4.4, 14.4)
	hull.CFrame = cf * CFrame.new(0, 2.3, 0)
	hull.Transparency = 1
	hull.Anchored = true
	hull.Parent = car
	t:own(function()
		-- it drives off only when nobody is close enough to see it go
		task.spawn(function()
			local deadline = os.clock() + 60
			while Kit.shiftOn() and os.clock() < deadline do
				local near = false
				for _, p in Kit.Run.players do
					if Kit.near(p, cf.Position, 55) then
						near = true
					end
				end
				if not near then
					break
				end
				task.wait(2)
			end
			car:Destroy()
		end)
	end)

	-- the truth about this car, told by five clues
	local truth = Kit.pick(G.VerdictOrder)
	local C = {
		normal = {
			"Naka-lock ang pinto. May susi ng bahay at baon sa upuan. [Locked. House keys and packed food on the seat.]",
			"Kumpleto at malinis ang plaka. [The plate is there and clean.]",
			"Malinaw ang salamin, hindi pa nahahamugan. [The windows are clear, no dew yet.]",
			"May nakatuping jacket at payong sa likod. [A folded jacket and an umbrella in the back.]",
			"Mainit pa ang hood. Kararating lang. [The hood is still warm. It just got here.]",
		},
		abandoned = {
			"Hindi naka-lock. Kalawangin ang bisagra. [Not locked. The hinges are rusty.]",
			"Lumang rehistro, matagal nang paso. [The registration expired long ago.]",
			"Makapal ang alikabok sa salamin. [Thick dust on the windows.]",
			"Walang laman, amag lang ang upuan. [Empty. The seat is mouldy.]",
			"Malamig ang makina, wala nang baterya. [The engine is cold and the battery is gone.]",
		},
		suspicious = {
			"Naka-lock, pero may gasgas sa kandado. [Locked, but the lock is scratched.]",
			"Tinakpan ng tape ang plaka. [The plate is covered with tape.]",
			"Tinakpan ng diyaryo ang mga bintana mula sa loob. [The windows are papered over from the inside.]",
			"May pala, lubid at tatlong cellphone sa likod. [A shovel, rope and three phones in the back.]",
			"Mainit ang makina, pero walang nakitang dumating. [The engine is warm, but nobody saw it arrive.]",
		},
	}
	local clues = C[truth]
	t.pos = cf.Position + Vector3.new(0, 3, 0)
	t.place = place
	t.desc = "May nakaparadang sasakyan na walang nagbabantay. Suriin ang limang bahagi at mag-report. [An unattended vehicle is parked here. Inspect five points and submit a report.]"
	local names = { "Pinto ng driver [Driver's door]", "Plaka [License plate]", "Mga bintana [Windows]", "Upuan sa likod [Rear seat]", "Makina [Engine]" }
	-- Blender metres on the car -> world
	local function at(x: number, y: number, z: number): Vector3
		return (cf * CFrame.new(-x * 3.3, z * 3.3, y * 3.3)).Position
	end
	local points = { at(1.05, -0.4, 0.9), at(0, 2.4, 0.7), at(-1.05, -0.35, 1.1), at(-1.05, 0.8, 1), at(0, -2.4, 0.8) }
	local leftN = 5
	local function report(p: Player)
		t.steps[6].done = false
		t:note(6, "Ipadala ang report [Submit your report]")
		local opts = {}
		for _, v in G.VerdictOrder do
			table.insert(opts, { v, G.Verdicts[v] })
		end
		ask(t, p, "REPORT NG SASAKYAN [VEHICLE REPORT]", "Ano ang lagay ng sasakyan? [What is your assessment?]", opts, function(q, choice)
			local right = choice == truth
			Kit.say(q, right and "Tama ang report mo. [Your report checks out.]" or "Iba ang lumabas sa beripikasyon. [The check says otherwise.]", 4)
			t:finish(q, right and 1.25 or 0.5)
		end)
	end
	for k = 1, 5 do
		t.steps[k] = step(names[k])
		local h
		h = t:prompt({
			at = points[k], action = "Suriin [Inspect]", object = names[k], hold = 1, dist = 6.5,
			fn = function(p)
				h:Destroy()
				Kit.say(p, clues[k], 6)
				leftN -= 1
				t:step(k)
				if not t.ordinary and leftN == 2 then
					-- one odd thing, at most once per car
					local odd = rng:NextInteger(1, 4)
					if odd == 1 and Horror.try(p, t.pos, { "footsteps" }, 0.5, 1) then
						Kit.say(p, "Ikaw lang ang nasa salamin… 'di ba? [Only you are in the reflection… right?]", 5)
					elseif odd == 2 then
						Kit.sound("engine_start", points[5], { Volume = 0.8, RollOffMaxDistance = 70 })
					elseif odd == 3 and truth == "suspicious" then
						local f = Horror.figure(at(0, 0.75, 0.05) - Vector3.new(0, 5, 0), p.Character and p.Character:GetPivot().Position or t.pos, 7)
						t:own(function()
							f:Destroy()
						end)
					elseif odd == 4 then
						-- it has moved a little, once nobody stands by it
						task.spawn(function()
							while not t.ended and Kit.near(p, cf.Position, 24) do
								task.wait(1)
							end
						end)
						Horror.try(p, t.pos, { "behind", "figure" }, 0.5, 2)
					end
				end
				if leftN == 0 then
					report(p)
				end
			end,
		})
	end
	t.steps[6] = step("Ipadala ang report [Submit your report]")
	return true
end)

-- ======================================================================================
-- 5 CCTV
-- ======================================================================================
local CAMS: { [number]: any } = {
	[2] = { name = "CAM 2 · Harapan [Front]", spots = { Vector3.new(-24, 3, -20), Vector3.new(-34, 3, -12) } },
	[3] = { name = "CAM 3 · CR", spots = { Vector3.new(-58, 3, -10), Vector3.new(-62, 3, 16) } },
	[5] = { name = "CAM 5 · Sulok ng tindahan [Store corner]" },
	[7] = { name = "CAM 7 · Likod [Rear yard]", spots = { Vector3.new(-8, 3, 64), Vector3.new(4, 3, 56) } },
	[8] = { name = "CAM 8 · Paradahan [Parking]", spots = { Vector3.new(64, 3, -18), Vector3.new(50, 3, -6) } },
}
A.cams = CAMS

local function camView(i: number): Instance?
	local map = workspace:FindFirstChild("Map")
	local v = map and map:FindFirstChild("CCTVViews")
	return v and v:FindFirstChild("CAM" .. i)
end

function A.setCam(i: number, ok: boolean)
	local v = camView(i)
	if v then
		v:SetAttribute("J_CamFault", not ok or nil) -- CCTVClient shows "NO SIGNAL"
	end
	local j = root.Cameras:FindFirstChild("Junction_" .. i)
	if j then
		Power.lamps(j, ok and "ok" or "fault")
	end
end

Tasks.register("camera_fix", function(t)
	local pool = {}
	for i in CAMS do
		if root.Cameras:FindFirstChild("Junction_" .. i) and not Kit.claimed("cam:" .. i) then
			table.insert(pool, i)
		end
	end
	if #pool == 0 then
		return false
	end
	local i = Kit.pick(pool)
	t:claim("cam:" .. i)
	local j = root.Cameras["Junction_" .. i] :: Model
	A.setCam(i, false)
	t:own(function()
		A.setCam(i, true)
	end)
	t.pos = panelFront(j)
	t.place = Kit.placeName(t.pos)
	t.alert = "WALANG SIGNAL: " .. CAMS[i].name .. ". Ayusin sa junction box. [Camera malfunction. Repair it at its junction box.]"
	t.desc = "Walang signal ang " .. CAMS[i].name .. ". Ayusin ang kable sa junction box nito. [This camera has no signal. Repair the cable at its junction box.]"
	t.steps = { step("Ayusin ang junction box [Repair the junction box]") }
	repairBox(t, {
		at = t.pos, object = "Junction box · CAM " .. i, puzzle = Repairs.make("wires", rng:NextInteger(3, 4)), spark = j:GetPivot().Position,
		done = function(p)
			if not t.ordinary then
				Horror.try(p, t.pos, { "voice", "behind" }, 0.35, 3)
			end
			t:finish(p)
			Kit.alert("cctv", "CCTV ONLINE", CAMS[i].name .. " · may signal na ulit. [The picture is back.]", 5)
		end,
	})
	return true
end)

Tasks.register("camera_check", function(t)
	if workspace:GetAttribute("J_CCTVOff") then
		return false
	end
	local pool = {}
	for i, c in CAMS do
		if c.spots and not Kit.claimed("cam:" .. i) then
			table.insert(pool, i)
		end
	end
	if #pool == 0 then
		return false
	end
	local i = Kit.pick(pool)
	local cam = CAMS[i]
	t:claim("cam:" .. i)
	local spot = Kit.pick(cam.spots)
	local real = not t.ordinary and rng:NextNumber() < 0.45
	t.pos = Vector3.new(8.3, 4, 17)
	t.place = "CCTV sa tindahan [Store monitor]"
	t.alert = "KAHINA-HINALANG GALAW: " .. cam.name .. " [Suspicious movement on this camera.]"
	t.desc = "May gumalaw sa " .. cam.name .. ". Tingnan sa CCTV, puntahan, at mag-report. [Something moved. Check the camera, go there, and report.]"
	t.steps = { step("Tingnan ang CAM " .. i .. " sa monitor [View the camera]"), step("Puntahan ang lugar [Check the place in person]"), step("Mag-report [Report]") }
	local place = Kit.placeName(spot)
	local check
	check = t:prompt({
		at = spot, action = "Suriin ang lugar [Check the area]", object = place, hold = 1.5, dist = 11, hidden = true,
		fn = function(p)
			check:show(false)
			t:step(2)
			Kit.say(p, real and "Walang tao. Pero basa pa ang mga bakas. [Nobody. But the footprints are still wet.]" or Kit.pick({
				"Plastik lang, tinangay ng hangin. [Just a plastic bag in the wind.]",
				"Pusa. Tumakbo pagkakita sa'yo. [A cat. It ran when it saw you.]",
				"Anino lang ng puno. [Only the shadow of a tree.]",
			}), 5)
			if real then
				Horror.try(p, spot, { "behind", "voice", "figure" }, 0.8, 2)
			end
			task.wait(1.2)
			ask(t, p, "REPORT · CAM " .. i, "Ano ang nakita mo? [What did you find?]", {
				{ "clear", "Malinis, walang problema [All clear]" },
				{ "report", "May nakapasok, ireport [Someone was here, report it]" },
			}, function(q, choice)
				local right = (choice == "report") == real
				t:finish(q, right and 1.15 or 0.7)
			end)
		end,
	})
	task.spawn(function()
		while not t.ended and not t.steps[1].done do
			task.wait(0.5)
			local g = Kit.guard()
			local v = g and A.viewing[g]
			if v and v.cam == i and os.clock() - v.since > 2.5 and not t.ended then
				if real then
					Horror.figure(Vector3.new(spot.X, 0.2, spot.Z), Vector3.new(0, 0, 0), 6)
					task.wait(1.5)
				end
				t:step(1)
				t:move(spot, place)
				check:show(true)
			end
		end
	end)
	return true
end)

-- ======================================================================================
-- investigations
-- ======================================================================================
local TRAILS = {
	{ Vector3.new(-1, 0.25, 70), Vector3.new(-24, 0.25, 44) },
	{ Vector3.new(105, 0.25, 34), Vector3.new(58, 0.25, 30) },
	{ Vector3.new(-105, 0.25, 34), Vector3.new(-72, 0.25, 22) },
	{ Vector3.new(104, 0.25, -24), Vector3.new(66, 0.25, -6) },
}
Tasks.register("footprints", function(t)
	local i = rng:NextInteger(1, #TRAILS)
	if not t:claim("trail:" .. i) then
		return false
	end
	local edge, inside = TRAILS[i][1], TRAILS[i][2]
	local out = rng:NextNumber() < 0.5 -- which way the toes point
	local from, to = out and inside or edge, out and edge or inside
	local dir = (to - from).Unit
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local n = 16
	for k = 0, n - 1 do
		local p = from:Lerp(to, k / (n - 1)) + side * (k % 2 == 0 and 0.45 or -0.45)
		local m = Kit.spawnAsset("Footprint", CFrame.lookAt(p, p + dir))
		if m then
			t:own(m)
		end
	end
	t.pos = edge + Vector3.new(0, 1.5, 0)
	t.place = Kit.placeName(edge)
	t.desc = "May mga bakas ng paa malapit sa bakod. Suriin ang tatlo at alamin kung saan patungo. [Footprints near the fence. Examine three and work out where they lead.]"
	t.steps = { step("Suriin ang mga bakas 0/3 [Examine the prints]"), step("Mag-report kung saan patungo [Report the direction]") }
	local got = 0
	for _, f in { 0.04, 0.5, 0.96 } do
		local h
		h = t:prompt({
			at = edge:Lerp(inside, f) + Vector3.new(0, 1, 0), action = "Suriin ang bakas [Examine]", object = "Bakas ng paa [Footprints]", hold = 1.2, dist = 7,
			fn = function(p)
				h:Destroy()
				got += 1
				Kit.say(p, Kit.pick({
					"Walang sapin sa paa. Tingnan mo kung saan nakaturo ang mga daliri. [Bare feet. See which way the toes point.]",
					"Malalim ang tapak, parang may buhat. [Deep steps, as if carrying something.]",
					"Sariwa pa ang putik. [The mud is still fresh.]",
				}), 5)
				t:note(1, string.format("Suriin ang mga bakas %d/3 [Examine the prints]", got))
				if got == 2 and not t.ordinary then
					Horror.try(p, edge, { "footsteps", "figure", "scratch" }, 0.5, 2)
				end
				if got == 3 then
					t:step(1)
					ask(t, p, "MGA BAKAS [FOOTPRINTS]", "Saan patungo ang mga bakas? [Which way do they lead?]", {
						{ "out", "Palabas ng istasyon [Away from the station]" },
						{ "in", "Papasok sa istasyon [Into the station]" },
					}, function(q, choice)
						local right = (choice == "out") == out
						if right and out and not t.ordinary then
							Kit.say(q, "Palabas lang. Walang papasok. [They only lead out. None lead in.]", 5)
						end
						t:finish(q, right and 1.15 or 0.6)
					end)
				end
			end,
		})
	end
	return true
end)

local SCRATCHES = {
	{ CFrame.new(-70, 4.4, 10.62) * CFrame.Angles(0, math.rad(180), 0), "Likod ng CR [Behind the restroom]" },
	{ CFrame.new(-13, 4.6, 27.8) * CFrame.Angles(0, math.rad(180), 0), "Likod ng tindahan [Behind the store]" },
	{ CFrame.new(50.35, 4.6, 37) * CFrame.Angles(0, math.rad(-90), 0), "Gilid ng Electrical Room [Electrical Room, side]" },
	{ CFrame.new(-30, 3, 64.05) * CFrame.Angles(0, math.rad(180), 0), "Likod ng Generator Room [Behind the Generator Room]" },
	{ CFrame.new(-21.35, 4.6, 14) * CFrame.Angles(0, math.rad(90), 0), "Kaliwang pader ng tindahan [Store, left wall]" },
}
Tasks.register("scratches", function(t)
	local order = Kit.shuffle({ 1, 2, 3, 4, 5 })
	t.desc = "May mga bagong kalmot sa dingding sa dalawang lugar. Suriin nang malapitan gamit ang flashlight. [Fresh scratches on the walls in two places. Examine them closely with your flashlight.]"
	local left = 2
	t.pos = (SCRATCHES[order[1]][1] :: CFrame).Position
	t.place = SCRATCHES[order[1]][2] :: string
	for k = 1, 2 do
		local s = SCRATCHES[order[k]]
		local cf = s[1] :: CFrame
		local m = Kit.spawnAsset("ScratchMarks", cf)
		if m then
			t:own(m)
		end
		t.steps[k] = step(s[2] :: string)
		local h
		h = t:prompt({
			at = (cf * CFrame.new(0, 0, -0.8)).Position, action = "Suriin nang malapitan [Examine closely]", object = "Mga kalmot [Scratches]", hold = 2, dist = 6.5,
			fn = function(p)
				h:Destroy()
				left -= 1
				Kit.say(p, t.ordinary and Kit.pick({
					"Gasgas lang ng kariton. [Only a cart scraping by.]",
					"Aso siguro. Mababa ang mga kalmot. [A dog, probably. The marks are low.]",
				}) or Kit.pick({
					"Apat na daliri. Masyadong malayo ang pagitan. [Four fingers. Set too far apart.]",
					"Nanggaling sa taas pababa. [They start high up and come down.]",
					"May naiwang pintura sa kuko… sariwa pa. [The scraped paint is still fresh.]",
				}), 5)
				if left == 0 then
					t:finish(p)
				else
					t:step(k)
					t:move((SCRATCHES[order[k == 1 and 2 or 1]][1] :: CFrame).Position, SCRATCHES[order[k == 1 and 2 or 1]][2] :: string)
					if not t.ordinary then
						Horror.try(p, cf.Position, { "scratch", "knock", "behind" }, 0.45, 2)
					end
				end
			end,
		})
	end
	return true
end)

local NOISES = {
	{ Vector3.new(-92, 3, 50), "Kaliwang likod [Rear left]" }, { Vector3.new(95, 3, 55), "Kanang likod [Rear right]" },
	{ Vector3.new(-80, 3, 16), "Likod ng CR [Behind the restroom]" }, { Vector3.new(54, 3, 45), "Likod ng Electrical Room [Behind the Electrical Room]" },
	{ Vector3.new(-40, 3, 68), "Likod ng Generator Room [Behind the Generator Room]" }, { Vector3.new(86, 3, -56), "Dulo ng paradahan [Far parking]" },
}
Tasks.register("sound", function(t)
	local i = rng:NextInteger(1, #NOISES)
	if not t:claim("noise:" .. i) then
		return false
	end
	local pos = NOISES[i][1] :: Vector3
	local harmless = Kit.pick({
		{ "metal_rattle", "Yero lang na maluwag, hinahampas ng hangin. [Just a loose roofing sheet in the wind.]" },
		{ "tuko_call", "Tuko. Kasinglaki ng braso mo. [A gecko, as big as your arm.]" },
		{ "water_drip", "May tumutulong gripo. [A dripping tap.]" },
		{ "knock", "Balde lang na tumba, gumugulong. [A bucket rolling about.]" },
	})
	local bad = not t.ordinary and rng:NextNumber() < 0.4
	t.pos = pos
	t.place = NOISES[i][2] :: string
	t.desc = "May narinig na ingay sa banda ng " .. t.place .. ". Hanapin ang pinanggagalingan. [A noise was reported around there. Find where it comes from.]"
	t.steps = { step("Hanapin ang pinanggagalingan ng ingay [Find the source]") }
	local found = false
	task.spawn(function()
		while not t.ended and not found do
			Kit.sound(bad and "scratch_metal" or harmless[1], pos, { Volume = 0.9, RollOffMinDistance = 12, RollOffMaxDistance = 85 })
			task.wait(rng:NextNumber(5, 9))
		end
	end)
	local h
	h = t:prompt({
		at = pos, action = "Alamin [Investigate]", object = "Ingay [Noise]", hold = 1.2, dist = 8,
		fn = function(p)
			found = true
			h:show(false)
			if not bad then
				Kit.say(p, harmless[2], 5)
				t:finish(p)
				return
			end
			Kit.say(p, "Walang kahit ano dito. Pero tumigil ang ingay pagdating mo. [Nothing here. But it stopped when you came.]", 5)
			Horror.try(p, pos, { "behind", "name", "figure" }, 1, 2)
			t:note(1, "Umatras at bumalik sa tindahan [Back off and return to the store]")
			t:move(Vector3.new(10.7, 4, -4), "Tindahan [Store]")
			task.spawn(function()
				while not t.ended do
					task.wait(0.5)
					if Kit.near(p, Vector3.new(3, 3, 8), 30) then
						t:finish(p, 1.2)
					elseif not p.Parent then
						local g = Kit.guard()
						if g then
							p = g
						end
					end
				end
			end)
		end,
	})
	return true
end)

-- ======================================================================================
-- 4.8 missing equipment
-- ======================================================================================
local ITEMS = {
	{ "LostFlashlight", "Flashlight" }, { "Toolbox", "Ekstrang toolbox [Spare toolbox]" }, { "KeyRing", "Mga susi [Keys]" },
	{ "FuseCarton", "Mga spare fuse [Spare fuses]" }, { "MaintenanceGear", "Gamit pang-maintenance [Maintenance gear]" },
}
local HIDES = {
	{ Vector3.new(-96, 0.25, 62), "kaliwang likod na sulok [rear left corner]" }, { Vector3.new(98, 0.25, 64), "kanang likod na sulok [rear right corner]" },
	{ Vector3.new(-76, 0.25, -6), "gilid ng CR [beside the restroom]" }, { Vector3.new(94, 0.25, -55), "kerosene booth" },
	{ Vector3.new(-84, 0.25, -48), "nakaparadang jeepney [the parked jeepney]" }, { Vector3.new(-10, 0.25, 62), "tangke ng krudo [the fuel tank]" },
	{ Vector3.new(25.5, 0.25, 4), "kanang pader ng tindahan [store, right wall]" }, { Vector3.new(34, 0.25, -78), "harapan [main entrance]" },
}
Tasks.register("lost", function(t)
	local item, hide = Kit.pick(ITEMS), Kit.pick(HIDES)
	if not t:claim("lost") then
		return false
	end
	local at = hide[1] :: Vector3
	local m = Kit.spawnAsset(item[1], CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
	if not m then
		return false
	end
	t:own(m)
	t.desc = string.format("Nawawala: %s. Huling nakita malapit sa %s. Ibalik sa equipment cabinet. [Missing gear, last seen near there. Return it to the equipment cabinet.]", item[2], hide[2])
	t.steps = { step("Hanapin: " .. item[2]), step("Ibalik sa cabinet sa Main Electrical Room [Return it to the cabinet]") }
	t.pos = at + Vector3.new(0, 1, 0)
	t.place = Kit.placeName(at)
	local cab = root.Equipment.StorageCabinet
	local front = (cab:GetPivot() * CFrame.new(0, 3.6, -1.8)).Position
	local take, give, drop, holder
	t:own(function()
		if drop then
			drop()
		end
	end)
	take = t:prompt({
		at = at + Vector3.new(0, 1, 0), action = "Kunin [Pick up]", object = item[2], hold = 0.4, dist = 7,
		fn = function(p)
			take:show(false)
			showModel(m, false)
			holder = p
			drop = Kit.carry(p, item[1], CFrame.new(0, -1.1, 0))
			t:step(1)
			t:move(front, "Main Electrical Room")
			give:show(true)
			if not t.ordinary then
				Horror.try(p, at, { "footsteps", "voice" }, 0.3, 3)
			end
			task.spawn(function()
				while not t.ended do
					task.wait(1)
					if not t.ended and not Kit.able(p) then -- dropped: it lies where it was found
						if drop then
							drop()
							drop = nil
						end
						holder = nil
						showModel(m, true)
						give:show(false)
						take:show(true)
						t.steps[1].done = false
						t:move(at + Vector3.new(0, 1, 0), Kit.placeName(at))
						return
					end
				end
			end)
		end,
	})
	give = t:prompt({
		at = front, action = "Ibalik [Put back]", object = item[2], hold = 0.8, hidden = true,
		fn = function(p)
			if p ~= holder then
				return
			end
			for _, d in cab:GetChildren() do
				if d:IsA("Model") then
					Power.swing(d, true)
					task.delay(2.5, Power.swing, d, false)
				end
			end
			t:finish(p)
		end,
	})
	return true
end)

function A.reset()
	table.clear(A.viewing)
	table.clear(A.waitingChoice)
	table.clear(A.cards)
	A.runGenerator(0)
	for i in CAMS do
		A.setCam(i, true)
	end
end

return A
