-- Paste into the Studio command bar (with `python -m http.server 8765` running in the HATINGGABI folder)
-- to pull every script listed in Roblox/sync.json into the open place.
local H = game:GetService("HttpService")
local B = "http://127.0.0.1:8765/Roblox/"
local list = H:JSONDecode(H:GetAsync(B .. "sync.json"))
local done, skipped = {}, {}
for _, e in list do
	local ok, src = pcall(H.GetAsync, H, B .. e.file .. "?t=" .. os.clock())
	if not ok then
		table.insert(skipped, e.file)
		continue
	end
	local segs = string.split(e.path, ".")
	local parent: Instance = game:GetService(segs[1])
	for i = 2, #segs - 1 do
		local c = parent:FindFirstChild(segs[i])
		if not c then
			c = Instance.new("Folder")
			c.Name = segs[i]
			c.Parent = parent
		end
		parent = c
	end
	local name = segs[#segs]
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= e.class then
		s:Destroy()
		s = nil
	end
	if not s then
		s = Instance.new(e.class)
		s.Name = name
		s.Parent = parent
	end
	(s :: any).Source = src
	table.insert(done, e.path)
end
return { synced = done, missing = skipped }
