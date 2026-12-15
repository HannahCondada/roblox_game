-- The Manananggal: circles over the station and the trees, and dives at somebody who is alone under the open sky.
--   The tik-tik-tik gets QUIETER the closer she is. A roof (store, canopy, restroom, the rooms) is shelter.
--   sight: crosses the sky once.   warn: a low pass.   attack: she dives to grab.

return function(c: any): boolean
	local K, Kit, T, rng = c.K, c.Kit, c.T, c.rng
	if K.roof(c:at()) then
		return false
	end
	local def = c.def
	local me = c:at()
	local a = rng:NextNumber(0, math.pi * 2)
	local wingT, tikT = 0, 0
	local e: any

	local function noises(dt: number, tik: boolean)
		wingT -= dt
		if wingT <= 0 then
			wingT = 1.0
			Kit.sound("ent_wings", e:pos(), { Volume = 1, RollOffMinDistance = 22, RollOffMaxDistance = 150, PlaybackSpeed = rng:NextNumber(0.92, 1.05) })
		end
		tikT -= dt
		if tik and tikT <= 0 then
			tikT = 3.7
			local d = (e:pos() - c:at()).Magnitude
			Kit.sound("ent_tiktik", c:at() + (e:pos() - c:at()).Unit * 14, { Volume = math.clamp((d - 18) / 45, 0.08, 1), RollOffMinDistance = 14, RollOffMaxDistance = 70 })
		end
	end
	local function fly(to: Vector3, speed: number, dt: number)
		local p = e:pos()
		local d = to - p
		if d.Magnitude < 0.05 then
			return
		end
		local n = p + d.Unit * math.min(d.Magnitude, speed * dt)
		local flat = d * Vector3.new(1, 0, 1)
		local look = flat.Magnitude > 0.5 and flat.Unit or e.cf.LookVector
		e:set(CFrame.lookAt(n, n + e.cf.LookVector:Lerp(look, math.min(1, dt * 5)) * Vector3.new(1, 0, 1)))
	end
	local function leave()
		e:anim("walk")
		local out = e:pos() + (e.cf.LookVector + Vector3.new(0, 0.55, 0)).Unit * 160
		c:watch(2.6, function(dt)
			noises(dt, false)
			fly(out, 46, dt)
			return nil
		end)
		e:vanish()
	end

	if c.tier == "sight" then
		-- across the sky in front of them
		local look = (c:root().CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
		local dir = Vector3.new(-look.Z, 0, look.X) * (rng:NextNumber() < 0.5 and 1 or -1)
		local from = me - dir * 95 + look * 34 + Vector3.new(0, 36, 0)
		e = c:spawn(from, { look = me + dir * 200 + look * 34, anim = "walk" })
		c:say(T.mana_hear, 6)
		local to = me + dir * 130 + look * 75 + Vector3.new(0, 34, 0)
		c:watch(12, function(dt)
			noises(dt, true)
			fly(to, 27, dt)
			return (to - e:pos()).Magnitude < 3 and "gone" or nil
		end)
		e:vanish()
		return true
	end

	-- circling
	e = c:spawn(me + Vector3.new(math.cos(a) * 95, 52, math.sin(a) * 95), { anim = "walk" })
	c:say(T.mana_hear, 6)
	local circle = rng:NextNumber(9, 13)
	local t = 0
	local r = c:watch(circle, function(dt)
		t += dt
		local k = math.min(1, t / circle)
		a += dt * 0.95
		local radius = 62 - 30 * k
		local o = c:at()
		noises(dt, true)
		fly(o + Vector3.new(math.cos(a) * radius, 46 - 14 * k, math.sin(a) * radius), 44, dt)
		return nil
	end)
	if r == "over" then
		return true
	end
	-- the warning: time to reach a roof
	c:say(T.mana_warn, 4)
	Kit.sound("ent_shriek_manananggal", e:pos(), { Volume = 1, RollOffMinDistance = 30, RollOffMaxDistance = 220 })
	e:anim("idle")
	if c:watch(3.6, function(dt)
		e:face(c:at(), 200, dt)
		noises(dt, false)
		return nil
	end) == "over" then
		return true
	end
	e:anim("run")
	r = c:watch(5, function(dt)
		local o = c:at()
		local roof = K.roof(o)
		if roof then
			c.landing = roof
			return "shelter"
		end
		if not c:attack() and e:pos().Y - o.Y < 11 then
			return "pass"
		end
		fly(o, def.dive, dt)
		return (e:pos() - o).Magnitude < 5.5 and "grab" or nil
	end)
	if r == "grab" then
		if K.alone(c.p, c:root()) then
			c:maul(e, "lunge")
		else -- somebody stands next to them: she strikes and goes, no struggle
			if c:scare("lunge", e, 1.1) then
				c:hurt()
			end
			e:vanish()
		end
	elseif r == "shelter" then
		local roof = c.landing + Vector3.new(0, 3, 0)
		c:watch(1.6, function(dt)
			fly(roof, 55, dt)
			return (roof - e:pos()).Magnitude < 2 and "there" or nil
		end)
		Kit.sound("ent_step_kapre", roof, { Volume = 1, PlaybackSpeed = 1.3, RollOffMinDistance = 14, RollOffMaxDistance = 90 })
		c:fx("shake", 0.5)
		e:anim("idle")
		if c:wait(2) then
			Kit.sound("scratch_metal", roof, { Volume = 0.9, RollOffMaxDistance = 60 })
			c:wait(1.4)
		end
		if c:ok() then
			c:say(T.mana_safe)
			leave()
		end
	elseif r == "pass" then
		Kit.sound("ent_shriek_manananggal", e:pos(), { Volume = 1, RollOffMinDistance = 18, RollOffMaxDistance = 160 })
		c:fx("shake", 0.8)
		leave()
	elseif r ~= "over" then
		leave()
	end
	return true
end
