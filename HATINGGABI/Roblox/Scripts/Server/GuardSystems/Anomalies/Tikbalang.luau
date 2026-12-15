-- The Tikbalang: plays with the sense of direction. Hooves where nothing walks, a laugh from the wrong side, a road that goes in circles.
--   sight: crosses near the road.   warn: leads you astray.   attack: ends up right behind you.
-- Survive it: turn your shirt inside out (the old cure) when the game offers it. Don't follow the hooves.

return function(c: any): boolean
	local K, Kit, T, rng = c.K, c.Kit, c.T, c.rng
	local function hooves(at: Vector3, n: number, dir: Vector3)
		for i = 1, n do
			if not c:ok() then
				return
			end
			Kit.sound("ent_hoof", at + dir * i * 2.4, { Volume = 0.9, RollOffMinDistance = 10, RollOffMaxDistance = 75, PlaybackSpeed = rng:NextNumber(0.9, 1.08) })
			task.wait(0.36)
		end
	end
	local function around(d: number): Vector3
		local a = rng:NextNumber(0, math.pi * 2)
		return c:at() + Vector3.new(math.cos(a) * d, -2, math.sin(a) * d)
	end

	if c.tier == "sight" then
		local anchor = c:anchor()
		local at = c:place({ by = anchor, min = 10, max = 36, away = 26, lot = "out", open = true }) or c:place({ by = anchor, min = 12, max = 38, away = 28, open = true })
		if not at then
			return false
		end
		local e = c:spawn(at, { omen = true })
		local to = ((c:at() - at) * Vector3.new(1, 0, 1)).Unit
		local across = Vector3.new(-to.Z, 0, to.X) * (rng:NextNumber() < 0.5 and 1 or -1)
		local goal = at + across * 34
		local stepT, waited = 0, 0
		local r = c:watch(26, function(dt)
			waited += dt
			if c:dist(e) < 15 then
				return "close"
			end
			if c:seesE(e, 24) and (waited > 9 or (e:pos() - at).Magnitude > 5) then
				return "seen"
			end
			if c:seesE(e, 48) or waited > 9 or (e:pos() - at).Magnitude > 0.5 then -- it crosses when you are looking that way
				e:anim("walk")
				e:walk(goal, c.def.walk, dt)
				stepT -= dt
				if stepT <= 0 then
					stepT = 0.5
					Kit.sound("ent_hoof", e:pos(), { Volume = 0.9, RollOffMinDistance = 16, RollOffMaxDistance = 100 })
				end
			end
			return (goal - e:pos()).Magnitude < 2 and "seen" or nil
		end)
		if r == "seen" then -- it stops, looks at you and laughs
			c:watch(0.5, function(dt)
				e:face(c:at(), 500, dt)
				return nil
			end)
			e:again("notice")
			Kit.sound("ent_laugh_tikbalang", e:pos() + Vector3.new(0, 7, 0), { Volume = 0.8, RollOffMinDistance = 18, RollOffMaxDistance = 130 })
			c:wait(2.2)
		end
		if r ~= "over" then
			e:vanish()
		end
		return true
	end

	if K.inStore(c:at()) then
		return false
	end
	-- led astray: the way to the assignment is wrong until the shirt is turned
	hooves(around(20), 5, Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit)
	if not c:ok() then
		return true
	end
	c:fx("lost", true)
	c:later(function()
		c:fx("lost", false)
	end)
	c:say(T.tik_lost, 6)
	Kit.sound("ent_laugh_tikbalang", around(26) + Vector3.new(0, 6, 0), { Volume = 0.7, RollOffMinDistance = 14, RollOffMaxDistance = 90 })
	c.acted = false
	K.remote:FireClient(c.p, "offer", { text = T.shirt, sec = 24 })
	local nextT = 4
	local r = c:watch(c:attack() and 19 or 24, function(dt)
		if c.acted then
			return "free"
		end
		nextT -= dt
		if nextT <= 0 then
			nextT = rng:NextNumber(4, 6.5)
			local at = around(rng:NextNumber(11, 19))
			task.spawn(hooves, at, 4, Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit)
		end
		return nil
	end)
	K.remote:FireClient(c.p, "offerEnd")
	c:fx("lost", false)
	if r == "over" then
		return true
	elseif r == "free" then
		Kit.sound("ent_laugh_tikbalang", around(60) + Vector3.new(0, 6, 0), { Volume = 0.5, PlaybackSpeed = 0.8, RollOffMinDistance = 20, RollOffMaxDistance = 160 })
		c:say(T.tik_free)
		return true
	end
	while c:busy() do
		if not c:wait(1) then
			return true
		end
	end
	local at = c:place({ min = 7, max = 11, hidden = true, behind = 45 })
	if not at then
		return true
	end
	local e = c:spawn(at)
	Kit.sound("ent_breath", e:pos() + Vector3.new(0, 7, 0), { Volume = 1, PlaybackSpeed = 0.75, RollOffMaxDistance = 40 })
	local seen = c:watch(3, function(dt)
		e:face(c:at(), 400, dt)
		return c:seesE(e, 50) and "turned" or nil
	end)
	if seen == "over" then
		return true
	end
	if c:attack() then
		c:finish(e, "behind")
	else
		c:scare("behind", e)
		e:vanish(true)
	end
	return true
end
