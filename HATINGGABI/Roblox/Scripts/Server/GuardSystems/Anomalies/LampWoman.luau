-- The Woman Under the Lamp: stands near a perimeter light that has gone out, with her back to you, and slowly turns round.
--   Bring the light back and she is gone. Go too close, or let her finish turning, and she comes.
--   sight: gone when you approach.   warn: a fright.   attack: she grabs or runs you down.

return function(c: any): boolean
	local K, Kit, T, rng = c.K, c.Kit, c.T, c.rng
	local Power = K.Power
	local me = c:at()
	local spot = c:anchor()
	-- a light that is already out (the Guard's own repair), or one that goes out now
	local post, mine, best = nil, false, math.huge
	for id, q in Power.posts do
		local d = (q.box - spot).Magnitude
		if not q.on and d < 45 and d < best and not Power.isCut("perimeter") then
			post, best = q, d
		elseif q.on and (q.box - me).Magnitude > 22 and d < 45 and d + 200 < best and not Kit.claimed("post:" .. id) and not Power.isCut("perimeter") then
			post, best, mine = q, d + 200, true
		end
	end
	if not post then
		return false
	end
	mine = post.on
	local foot = post.model:GetPivot().Position
	local away = ((foot - me) * Vector3.new(1, 0, 1)).Unit
	local at: Vector3? = nil
	for _, off in mine and { 5, 8 } or { 13, 9, 17 } do
		for _, turn in { 0, 30, -30, 60, -60, 90, -90, 130, -130 } do
			local q = foot + CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(away) * off
			local g = K.ground(q, foot.Y)
			if g and ((g - me) * Vector3.new(1, 0, 1)).Magnitude > 18 then
				if c:sees(g + Vector3.new(0, c.def.eye, 0), 180) then -- nothing between her and you
					at = g
					break
				end
			end
		end
		if at then
			break
		end
	end
	if not at and not mine then
		return false
	end
	if mine then
		Kit.claim("post:" .. post.id)
		Power.blink(post.id, 5, false)
		c:later(function()
			Power.blink(post.id, 3, true)
			Kit.free("post:" .. post.id)
		end)
		if not c:wait(2.5) then -- in the dark nobody sees her arrive
			return true
		end
		at = at or K.ground(foot + away * 5, foot.Y)
		if not at then
			return false
		end
	end
	local lit = false
	if mine then
		local h = Kit.prompt({ at = post.box, action = "Kalampagin ang ilaw [Hit the lamp]", object = post.name, hold = 1.2, who = "Any", fn = function()
			Kit.sound("metal_rattle", post.box, { Volume = 0.8, RollOffMaxDistance = 60 })
			Power.blink(post.id, 2, true)
			lit = true
		end })
		c:later(function()
			h:Destroy()
		end)
	end

	local e = c:spawn(at :: Vector3, { look = (at :: Vector3) + away * 10, follow = false, omen = true })
	local told, turned, turnT, blinkT = false, false, 0, rng:NextNumber(4, 7)
	local r = c:watch(45, function(dt)
		local d = c:dist(e)
		if lit or (not mine and post.on) then
			return "lit"
		end
		if d > 110 then
			return "left"
		end
		if not told and d < 60 and c:seesE(e, 32) then
			told = true
			c:say(T.woman_seen)
		end
		if d < (c.tier == "sight" and 11 or 8.5) then
			return "close"
		end
		if mine then
			blinkT -= dt
			if blinkT <= 0 then
				blinkT = rng:NextNumber(5, 9)
				Power.blink(post.id, 3, false)
			end
		end
		if told and d < 50 then
			local left = e:face(c:at(), c:attack() and 11 or 8, dt)
			if not turned and left < 70 then
				turned = true
				c:say(T.woman_turns)
				e.part:SetAttribute("Look", true) -- now the head follows
			end
			if left < 3 then
				turnT += dt
				if turnT > 1.4 and d < 34 and not c:busy() then
					return "turned"
				end
			end
		end
		return nil
	end)
	if r == "over" then
		return true
	elseif r == "lit" then
		e:vanish(true)
		c:say(T.woman_gone)
	elseif r == "close" and c.tier ~= "sight" then
		if c:attack() then
			c:finish(e, "face")
		else
			c:scare("face", e)
			e:vanish(true)
		end
	elseif r == "turned" and c.tier ~= "sight" then
		-- she crosses the distance
		e:anim("run")
		local got = c:watch(2.6, function(dt)
			e:walk(c:at(), 17, dt)
			return c:dist(e) < 5 and "there" or nil
		end)
		if got == "there" and c:attack() then
			c:maul(e, "face")
		elseif got == "there" then
			c:scare("face", e)
			e:vanish(true)
		else
			e:vanish()
		end
	else
		e:vanish()
		if (c:attack() or not told and c.tier == "warn") and c:wait(rng:NextNumber(2, 5)) then -- you left her standing there
			c:stalk()
		end
	end
	return true
end
