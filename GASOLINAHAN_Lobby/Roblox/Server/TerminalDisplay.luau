--!strict
-- GASOLINAHAN Lobby - the registration terminals in the world (ServerScriptService.LobbySystems.TerminalDisplay)
--
-- Terminals live in workspace.GASOLINAHAN_Lobby.Matchmaking.Terminals. Each one is a Model with attribute
-- Slot (1..N), a "ScreenFace" part holding a SurfaceGui "Display" (labels Title, Status, Count, Members) and a
-- ProximityPrompt "Prompt". LobbyBuilder makes them. This module only writes text and wires the prompts.

local Display = {}

local GREEN = Color3.fromRGB(120, 255, 150)
local AMBER = Color3.fromRGB(255, 190, 80)
local RED = Color3.fromRGB(255, 90, 70)
local DIM = Color3.fromRGB(70, 140, 90)

local terminals: { [number]: Model } = {}

function Display.find(): { [number]: Model }
	table.clear(terminals)
	local root = workspace:FindFirstChild("GASOLINAHAN_Lobby")
	local mm = root and root:FindFirstChild("Matchmaking")
	local folder = mm and mm:FindFirstChild("Terminals")
	if folder then
		for _, t in folder:GetChildren() do
			local slot = t:GetAttribute("Slot")
			if type(slot) == "number" then
				terminals[slot] = t :: Model
			end
		end
	end
	return terminals
end

function Display.connect(onUse: (Player, number) -> ())
	for slot, t in Display.find() do
		local prompt = t:FindFirstChild("Prompt", true)
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(p: Player)
				onUse(p, slot)
			end)
		end
	end
end

local function label(gui: Instance, name: string): TextLabel?
	local l = gui:FindFirstChild(name, true)
	return (l and l:IsA("TextLabel")) and l or nil
end

local STATUS_TEXT = {
	open = { "BUKAS  [OPEN]", GREEN },
	countdown = { "PAALIS NA...  [LEAVING]", AMBER },
	teleporting = { "NASA BIYAHE  [IN TRANSIT]", RED },
}

function Display.update(snapshot: { [string]: any })
	local bySlot = {}
	for _, g in snapshot.groups do
		bySlot[g.slot] = g
	end
	for slot, t in terminals do
		local gui = t:FindFirstChild("Display", true)
		if not gui then
			continue
		end
		local title, status, count, members = label(gui, "Title"), label(gui, "Status"), label(gui, "Count"), label(gui, "Members")
		local g = bySlot[slot]
		t:SetAttribute("GroupId", g and g.id or 0)
		t:SetAttribute("Count", g and g.count or 0)
		t:SetAttribute("State", g and g.status or "empty")
		if title then
			title.Text = string.format("TERMINAL %02d", slot)
		end
		if not g then
			if status then
				status.Text = "BAKANTE  [EMPTY]"
				status.TextColor3 = DIM
			end
			if count then
				count.Text = "0/" .. tostring(snapshot.max)
			end
			if members then
				members.Text = "> pindutin ang [E] para gumawa ng grupo_\n> press [E] to create a group"
			end
			continue
		end
		local st = STATUS_TEXT[g.status] or STATUS_TEXT.open
		local full = g.count >= g.max and g.status == "open"
		if status then
			status.Text = full and "PUNO  [FULL]" or st[1]
			status.TextColor3 = full and AMBER or st[2]
		end
		if count then
			count.Text = string.format("%d/%d", g.count, g.max)
		end
		if members then
			local lines = {}
			for _, m in g.members do
				table.insert(lines, (m.leader and "★ " or "  ") .. m.display .. (m.leader and "  (LIDER)" or ""))
			end
			members.Text = table.concat(lines, "\n")
		end
	end
end

return Display
