-- The Watcher: stands past the fence and comes closer while nobody looks. Looking straight at it makes it go... for a while.
--   sight: seen once, then gone.   warn: three times, each time nearer, the last one behind you.   attack: the last one grabs.
-- It starts at the place of the task: past the fence when there is one near.
-- Survive it: look at it, and turn round when you hear it breathe.

return function(c: any): boolean
	local T, rng = c.T, c.rng
	local far = { 50, 28 }
	local last = c.tier == "sight" and 1 or 2
	local placed = false
	for i = 1, last do
		local at
		if i == 1 then
			at = c:place({ by = c:anchor(), min = 8, max = 34, away = 22, lot = "out", open = true })
				or c:place({ by = c:anchor(), min = 10, max = 36, away = 24, open = true })
		else
			at = c:place({ min = 20, max = 34, hidden = true, open = true })
		end
		if not at then
			return placed
		end
		placed = true
		local e = c:spawn(at, { omen = i == 1 })
		local stare, told = 0, false
		local r = c:watch(i == 1 and 26 or 16, function(dt)
			local d = c:dist(e)
			local view = c:seesE(e, 46)
			if d < 11 then
				return "close"
			end
			if view and c:seesE(e, 15) then
				stare += dt
				if not told and stare > 0.4 then
					told = true
					c:say(i == 1 and T.watcher_seen or T.watcher_closer)
				end
				if stare > 1.6 then
					return "seen"
				end
			end
			e:face(c:at(), 400, dt)
			if not view and c.tier ~= "sight" and d > far[i] * 0.55 then
				e:anim("walk") -- it only moves when nobody looks
				e:walk(c:at(), c.def.walk, dt)
			else
				e:anim("idle")
			end
			return nil
		end)
		if r == "over" then
			return true
		end
		if r == "close" then -- walked right up to it
			if c:attack() then
				c:maul(e, "lunge")
			else
				c:scare("lunge", e)
				e:vanish(true)
			end
			return true
		end
		e:vanish(r == "seen")
		if c.tier == "sight" or not c:wait(rng:NextNumber(4, 8)) then
			return true
		end
	end

	c:stalk() -- behind you
	return true
end
