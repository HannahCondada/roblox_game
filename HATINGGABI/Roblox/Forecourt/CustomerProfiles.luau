-- JATOT - customer profiles (ServerScriptService.ForecourtSystems.CustomerProfiles)
-- Data for the customers CustomerDirector sends to the pumps. Only the normal "Rider" is in rotation now.
--
-- A profile is a table. Every field below is optional except id, and every hook is optional:
--   id, weight            pick chance (0 = never picked by the director; spawn it on purpose instead)
--   rider = false         the motorcycle arrives with nobody on it
--   fuelWeights, amounts  what it asks for (pesos; an amount that would not fit the tank is never asked)
--   fullTankChance        0..1, chance the rider asks "pa-full tank" instead of a peso amount
--   bikes                 { {kind, capacity (L), weight} } the tank it arrives with (see Profiles.bikes)
--   startLevel            { min, max } fraction of the tank already full on arrival
--   patience              seconds it waits for service while a Pumper is on shift
--   patienceNoPumper      ... when nobody holds the Pumper role
--   lines                 request / requestFull / thanks / wrongFuel / impatient / arrive / overfill / overflow /
--                         underfill / angryLeave / hurry / annoyed  (each a list, %s = fuel, %d = amount)
--                         hurry and annoyed are said while waiting at the pump, at half and a fifth of patience left
--   look                  jacket / pants / skin / helmet colour lists
--   chooseRequest(profile, rng) -> fuelId, amount   may return an id that isn't a real grade
--   onSpawn(customer)  onParked(customer)  onWaiting(customer, waitedSeconds)  onService(customer, kind, data)
--   onLeave(customer, reason)
--
-- Future horror customers fit here without touching the director, e.g.
--   { id = "Hollow", weight = 0, rider = false }                                  -- a bike with no rider
--   { id = "Stranger", weight = 0, chooseRequest = function() return "Dugo", 100 end } -- a grade that doesn't exist
--   { id = "Lingerer", weight = 0, onService = function(c, kind) if kind == "hungUp" then c.stayExtra = 40 end end }

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local FuelTypes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FuelTypes"))

local Profiles = {}

Profiles.list = {
	{
		id = "Rider",
		weight = 1,
		rider = true,
		fuelWeights = { Unleaded = 4, Premium = 2, Regular = 3 },
		amounts = { 100, 150, 200 },
		fullTankChance = 0.2,
		startLevel = { 0.15, 0.45 },
		patience = 150,
		patienceNoPumper = 45,
		lines = {
			arrive = {
				"<i>(may motor na pumasok)</i> [(a motorbike pulls in)]",
			},
			request = {
				"Boss, %s, ₱%d lang. [Boss, %s, ₱%d please.]",
				"Pa-karga, %s, ₱%d. [Fill me up, %s, ₱%d.]",
				"%s, ₱%d boss. Bilisan lang ha. [%s, ₱%d boss. Quick please.]",
			},
			requestFull = {
				"Boss, %s, pa-full tank. [Boss, %s, fill it up.]",
				"Full tank, %s. [Full tank, %s.]",
			},
			overfill = {
				"Uy, sobra na! ₱%d lang sabi ko. [Hey, that's too much! I said ₱%d.]",
				"Boss, lumampas na. ₱%d lang. [Boss, that's over. Only ₱%d.]",
			},
			overflow = {
				"Hoy! Umaapaw na! [Hey! It's overflowing!]",
				"HOY! Tapon na! Ano ba! [HEY! It's spilling! What the hell!]",
			},
			underfill = {
				"Kulang 'to ah. [This is short.]",
				"Parang kulang, boss. [Seems short, boss.]",
			},
			angryLeave = {
				"Ayoko na dito. [I'm done with this place.]",
				"Tsk. Ingat ka sa susunod. [Tsk. Be careful next time.]",
			},
			wrongFuel = {
				"Uy, hindi! %s sabi ko. [Hey, no! I said %s.]",
				"Boss, %s yung hinihingi ko. [Boss, I asked for %s.]",
			},
			thanks = {
				"Salamat, boss! [Thanks, boss!]",
				"Ayos. Salamat ha. [Nice. Thank you.]",
				"Sige boss, ingat sa duty. [Alright boss, take care on shift.]",
			},
			hurry = {
				"Boss, matagal pa ba? [Boss, will it be long?]",
				"Boss? Andito ako. [Boss? I'm over here.]",
				"May tao ba dito? [Is anyone working here?]",
			},
			annoyed = {
				"Ano ba, boss... nagmamadali ako. [Come on, boss... I'm in a hurry.]",
				"Konti na lang, aalis na 'ko. [A little longer and I'm leaving.]",
			},
			impatient = {
				"Ang tagal... sa iba na lang ako. [Too slow... I'll go somewhere else.]",
			},
		},
		look = {
			jacket = { Color3.fromRGB(40, 44, 52), Color3.fromRGB(120, 30, 28), Color3.fromRGB(46, 70, 52), Color3.fromRGB(180, 150, 90) },
			pants = { Color3.fromRGB(40, 52, 80), Color3.fromRGB(34, 34, 36), Color3.fromRGB(90, 80, 64) },
			skin = { Color3.fromRGB(176, 124, 88), Color3.fromRGB(150, 104, 72), Color3.fromRGB(196, 150, 112) },
			helmet = { Color3.fromRGB(20, 20, 22), Color3.fromRGB(200, 200, 196), Color3.fromRGB(150, 28, 24), Color3.fromRGB(30, 60, 120) },
		},
	},
}

-- the bikes that come in (one model for now, so these are what the tank holds, not how it looks).
-- Capacities are close to real Philippine bikes: underbones about 4 L, scooters 4-5.5 L, 125-150 cc
-- "business" bikes 10-12 L.
Profiles.bikes = {
	{ kind = "Underbone", capacity = 4.0, weight = 4 },
	{ kind = "Scooter", capacity = 5.5, weight = 3 },
	{ kind = "Business 125", capacity = 10.0, weight = 2 },
	{ kind = "Tricycle 150", capacity = 12.0, weight = 1 },
}

local function weighted(rng: Random, weights: { [string]: number }): string
	local total = 0
	for _, w in weights do
		total += w
	end
	local r = rng:NextNumber(0, total)
	for _, id in FuelTypes.list do -- fixed order so the pick is reproducible with a seed
		local w = weights[id] or 0
		if r <= w then
			return id
		end
		r -= w
	end
	return FuelTypes.list[1]
end

function Profiles.get(id: string): any
	for _, p in Profiles.list do
		if p.id == id then
			return p
		end
	end
	return nil
end

function Profiles.pick(rng: Random): any
	local total = 0
	for _, p in Profiles.list do
		total += p.weight or 0
	end
	if total <= 0 then
		return Profiles.list[1]
	end
	local r = rng:NextNumber(0, total)
	for _, p in Profiles.list do
		r -= p.weight or 0
		if r <= 0 then
			return p
		end
	end
	return Profiles.list[1]
end

-- the tank this customer arrives with: { kind, capacity, level } (litres)
function Profiles.tank(profile: any, rng: Random): { kind: string, capacity: number, level: number }
	local list = profile.bikes or Profiles.bikes
	local total = 0
	for _, b in list do
		total += b.weight or 1
	end
	local r = rng:NextNumber(0, total)
	local pick = list[1]
	for _, b in list do
		r -= b.weight or 1
		if r <= 0 then
			pick = b
			break
		end
	end
	local lv = profile.startLevel or { 0.15, 0.45 }
	local level = math.floor(pick.capacity * rng:NextNumber(lv[1], lv[2]) * 100 + 0.5) / 100
	return { kind = pick.kind, capacity = pick.capacity, level = level }
end

-- what the customer asks for: fuel, peso amount (nil when full), full-tank flag.
-- A peso amount is only asked if it fits in the empty part of the tank (with 8 % to spare).
function Profiles.request(profile: any, rng: Random, tank: any?): (string, number?, boolean)
	if profile.chooseRequest then
		local f, a, full = profile.chooseRequest(profile, rng, tank)
		return f, a, full == true
	end
	local fuel = weighted(rng, profile.fuelWeights or { Unleaded = 1, Premium = 1, Regular = 1 })
	if rng:NextNumber() < (profile.fullTankChance or 0) then
		return fuel, nil, true
	end
	local amounts = profile.amounts or { 100 }
	local def = FuelTypes.get(fuel)
	local fits = {}
	for _, a in amounts do
		if not tank or not def or a / def.price <= (tank.capacity - tank.level) * 0.92 then
			table.insert(fits, a)
		end
	end
	if #fits == 0 then
		return fuel, nil, true -- nothing fits: "just fill it up"
	end
	return fuel, fits[rng:NextInteger(1, #fits)], false
end

function Profiles.line(profile: any, kind: string, rng: Random): string?
	local list = profile.lines and profile.lines[kind]
	if not list or #list == 0 then
		return nil
	end
	return list[rng:NextInteger(1, #list)]
end

return Profiles
