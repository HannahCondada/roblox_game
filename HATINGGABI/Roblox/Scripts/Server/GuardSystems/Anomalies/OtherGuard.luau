-- The Other Guard: the player's own double. First on the monitor, walking where nobody walks. Later, maybe, out on the lot with its back
-- turned. It wears the player's real character (AnomalyClient copies it); only the face is wrong, and that is seen last.
--   sight: gone as soon as anyone checks.   warn: it turns round.   attack: it turns round and comes.

local Activities -- set by GuardAnomaly (requiring it here would go round in a circle)

local M = {}
function M.use(a: any)
	Activities = a
end

-- CAM 2 looks out over the awning, whose collision shape is much bigger than what you see: its spot is chosen by hand
local SPOT: { [number]: Vector3 } = { [2] = Vector3.new(-10, 0, -46) }

local function viewSpot(c: any, cam: number): (Vector3?, CFrame?)
	local map = workspace:FindFirstChild("Map")
	local views = map and map:FindFirstChild("CCTVViews")
	local v = views and views:FindFirstChild("CAM" .. cam) :: BasePart?
	if not v then
		return nil, nil
	end
	if SPOT[cam] then
		local g = c.K.ground(SPOT[cam], 0)
		if g then
			return g, v.CFrame
		end
	end
	local look = (v.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	for _, turn in { 0, 9, -9, 18, -18, 27, -27, 35, -35 } do -- degrees off the middle of the picture
		for _, d in { 17, 14, 20, 11, 24, 30, 9, 37, 45 } do
			local q = v.Position + CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(look) * d
			for _, y in { v.Position.Y - 8, 0 } do
				local g = c.K.ground(q, y - 3)
				if g and c.K.visible(v.Position, g + Vector3.new(0, 5, 0)) and c.K.visible(v.Position, g + Vector3.new(0, 2.5, 0)) then
					return g, v.CFrame
				end
			end
		end
	end
	return nil, nil
end

-- on the monitor. Returns false when there was nothing to show
local function onCamera(c: any): boolean
	local T, rng = c.T, c.rng
	local v = Activities.viewing[c.p]
	if not v then
		return false
	end
	local at, lens = viewSpot(c, v.cam)
	if not at or not lens then
		return false
	end
	if not c:wait(rng:NextNumber(0.8, 2)) then
		return true
	end
	local cam = v.cam
	local e = c:spawn(at, { cctv = true, clone = c.p.UserId, look = at + lens.LookVector * 10, follow = false })
	c:fx("cctvGlitch", 0.5)
	c:say(T.other_cam, 5)
	local watched, hops = 0, 0
	local r = c:watch(40, function(dt)
		local now = Activities.viewing[c.p]
		if not now then
			return "left"
		end
		if now.cam ~= cam and now.cam ~= 0 then -- it is on the next feed as well
			cam = now.cam
			hops += 1
			watched = 0
			local q, l = viewSpot(c, cam)
			if hops > 3 or not q or not l then
				return "left"
			end
			at, lens = q, l
			e:set(CFrame.lookAt(q, Vector3.new(q.X + l.LookVector.X, q.Y, q.Z + l.LookVector.Z)))
			c:fx("cctvGlitch", 0.35)
			return nil
		end
		watched += dt
		if watched > 2.2 then
			local left = e:face((lens :: CFrame).Position, 34, dt) -- it finds the camera
			if c.tier == "sight" and left < 60 then
				return "shy"
			end
			if left < 3 and watched > 4 then
				return "found"
			end
		end
		return nil
	end)
	if r == "found" then
		c:scare("cctv", e, 1.7)
	elseif r == "shy" then
		c:fx("cctvGlitch", 0.6)
	end
	e:Destroy()
	return true
end

local function nearby(c: any): boolean
	local T, rng, Kit = c.T, c.rng, c.Kit
	while c:busy() do
		if not c:wait(1) then
			return true
		end
	end
	local at = c:place({ by = c:anchor(), min = 5, max = 24, away = 21, lot = "in" }) or c:place({ min = 20, max = 34, lot = "in" })
	if not at then
		return false
	end
	local gone = (at - c:at()) * Vector3.new(1, 0, 1)
	local e = c:spawn(at, { clone = c.p.UserId, look = at + gone, follow = false, omen = true })
	Kit.radio(c.p, "GUARD " .. c.p.DisplayName, "Nandito na ako sa pupuntahan mo. Ikaw, nasaan ka? [I'm already where you are going. Where are you?]", true)
	local told = false
	local r = c:watch(30, function(dt)
		local d = c:dist(e)
		if d < (c.tier == "sight" and 11 or 8.5) then
			return "near"
		end
		if d > 85 then
			return "left"
		end
		if c:seesE(e, 34) then
			if not told then
				told = true
				c:say(T.other_near)
			end
		elseif told and d > 12 and c.tier ~= "sight" and rng:NextNumber() < dt * 0.5 then
			e:face(c:at(), 2000, dt) -- you looked away: it is turned to you now
		end
		return nil
	end)
	if r == "over" then
		return true
	elseif r ~= "near" or c.tier == "sight" then
		e:vanish(true)
		if told and c:ok() then
			c:say(T.other_gone, 3)
		end
		if c.tier ~= "sight" and c:wait(rng:NextNumber(3, 6)) then
			c:stalk()
		end
		return true
	end
	-- it turns round
	e:again("notice")
	Kit.sound("ent_radio_other", e:pos() + Vector3.new(0, 4, 0), { Volume = 1, RollOffMaxDistance = 60 })
	if c:watch(1.0, function(dt)
		e:face(c:at(), 220, dt)
		return nil
	end) == "over" then
		return true
	end
	if c:attack() then
		c:finish(e, "face")
	else
		c:scare("face", e)
		e:vanish(true)
	end
	return true
end

function M.run(c: any): boolean
	local seen = onCamera(c)
	if c.tier == "sight" and seen then
		return true
	end
	if seen then -- and some time later it is out here
		while c:ok() and Activities.viewing[c.p] do
			task.wait(0.5)
		end
		if not c:wait(c.rng:NextNumber(9, 22)) then
			return true
		end
	end
	return nearby(c) or seen
end

return M
