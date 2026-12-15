-- The Kapre: its tree is the one next to the task, so working there is already too close.
-- It stands under that tree at the dark edge of the lot, smoking, and watches. Its tree is its territory.
--   sight: smoke when you come near.   warn: growls and stamps until you back away.   attack: a last warning, then it comes.
-- Survive it: back away from the ember, or run for the store.

return function(c: any): boolean
	local K, Kit, T, rng = c.K, c.Kit, c.T, c.rng
	local me = c:at()
	local anchor = c:anchor()
	local FLAT = Vector3.new(1, 0, 1)
	local spots = {}
	for _, tree in K.trees() do
		if ((tree - me) * FLAT).Magnitude > 27 and ((tree - anchor) * FLAT).Magnitude < 62 then
			table.insert(spots, tree)
		end
	end
	local rank: { [Vector3]: number } = {}
	for _, tree in spots do -- the nearest one to the task, rather one the player is facing
		local front = tree + ((me - tree) * FLAT).Unit * 4.5 + Vector3.new(0, c.def.eye, 0)
		rank[tree] = ((tree - anchor) * FLAT).Magnitude + (c:sees(front, 32) and 0 or c:sees(front, 180) and 30 or 60)
	end
	table.sort(spots, function(a, b)
		return rank[a] < rank[b]
	end)
	if #spots > 1 and rng:NextNumber() < 0.35 then
		spots[1], spots[2] = spots[2], spots[1]
	end
	local at: Vector3? = nil
	for _, tree in spots do
		local to = ((me - tree) * Vector3.new(1, 0, 1)).Unit
		local side = Vector3.new(-to.Z, 0, to.X) * rng:NextNumber(-2, 2)
		local g = K.ground(tree + to * 4.5 + side, tree.Y)
		if g and ((g - me) * FLAT).Magnitude > 22 then
			at = g
			break
		end
	end
	if not at then
		return false
	end
	local e = c:spawn(at, { omen = true })
	local home = at :: Vector3
	local reach = (((at :: Vector3) - anchor) * FLAT).Magnitude
	local near = c.tier == "sight" and 24 or math.clamp(reach + 5, 24, 44) -- the place of the task lies inside its territory

	local function step(volume: number)
		Kit.sound("ent_step_kapre", e:pos(), { Volume = volume, RollOffMinDistance = 16, RollOffMaxDistance = 120 })
		if c:dist(e) < 50 then
			c:fx("shake", 0.35)
		end
	end
	local function smoke()
		c:fx("smoke", e:pos() + Vector3.new(0, 5, 0))
		e:vanish()
	end

	local told = false
	local r = c:watch(c.tier == "sight" and 26 or 34, function(dt)
		local d = c:dist(e)
		if not told and d < 64 and c:seesE(e, 40) then
			told = true
			c:say(T.kapre_smell)
		end
		e:face(c:at(), 40, dt)
		if d < near then
			return "near"
		end
		return d > 120 and "left" or nil
	end)
	if r ~= "near" or c.tier == "sight" then
		if r ~= "over" then
			smoke()
		end
		return true
	end

	-- you are in its territory
	Kit.sound("ent_growl_kapre", e:pos() + Vector3.new(0, 8, 0), { Volume = 1, RollOffMinDistance = 18, RollOffMaxDistance = 130 })
	e:again("notice")
	c:say(T.kapre_back, 4)
	if not c:wait(1.1) then
		return true
	end
	local stepT, grace = 0, 0
	r = c:watch(13, function(dt)
		local d = c:dist(e)
		grace += dt
		if d > near + 9 then
			return "backed"
		end
		if d < 12 then
			return "reach"
		end
		if grace > 4.2 and c:attack() and d < near + 3 and not c:busy() then
			return "angry"
		end
		-- slow heavy steps toward them, never far from the tree
		stepT -= dt
		if (e:pos() - home).Magnitude < 12 then
			e:anim("walk")
			e:walk(c:at(), 3.4, dt)
			if stepT <= 0 then
				stepT = 0.95
				step(1)
			end
		else
			e:anim("idle")
			e:face(c:at(), 60, dt)
		end
		return nil
	end)
	if r == "backed" or r == "time" then
		c:say(T.kapre_calm, 4)
		smoke()
	elseif r == "reach" and not c:attack() then
		c:scare("face", e)
		smoke()
	elseif r == "reach" or r == "angry" then
		Kit.sound("ent_roar_kapre", e:pos() + Vector3.new(0, 8, 0), { Volume = 1, RollOffMinDistance = 24, RollOffMaxDistance = 200 })
		e:anim("run")
		local t = 0
		local got = c:watch(3.4, function(dt)
			t -= dt
			if t <= 0 then
				t = 0.5
				step(1)
			end
			e:walk(c:at(), 12, dt) -- a sprint gets away from this
			return c:dist(e) < 6.5 and "there" or nil
		end)
		if got == "there" then
			c:finish(e, "face")
		elseif got ~= "over" then
			c:say(T.kapre_calm, 4)
			smoke()
		end
	end
	return true
end
