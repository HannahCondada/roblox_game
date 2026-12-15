--!strict
-- JATOT - remote events (ReplicatedStorage.Modules.Remotes)
-- On the server, require() creates every remote that is missing.
-- On the client, Remotes.get() waits for it.
--
--   SceneChanged  server -> all    (scene: number, name: string)
--   PhoneMessage  both ways        phone texts (phase 4)
--   RolePick      client -> server role picks and the host's Start (phase 2)
--   RoleState     server -> all    who holds which role (phase 2)
--   CutsceneCue   server -> client camera and screen cues (phase 4)
--   ClueFound     server -> client a role clue was found (phase 5)
--   TitleCard     server -> all    "SURVIVE UNTIL DAWN" (phase 5)
-- The HATINGGABI remotes (Subtitle, Dialogue, ScreenFX, CCTVState, ...) are reused as they are.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

--   Party         both ways        lobby: party list, create/join/leave/start (client -> server actions)
--   JDialogue     server -> client speaker line (speaker, text, dur, roleColor?)
--   Clue          both ways        clue cards ("Napansin ko"): server adds, client asks to share
--   SecretCard    server -> client one player's private card
--   Ping          both ways        ping wheel markers
--   Survival      both ways        survival HUD state, revive, hide, tools
--   NPCSeen       client -> server which NPCs this client can see (for vanish-when-unseen)
--   Notice        server -> client small toast
--   Ending        server -> client win/lose screens, credits, checkpoint offer
--   Shop          both ways        locker (cosmetics) and pass purchases
--   Anomaly       both ways        the Guard's creatures: jumpscares, struggles, chases (see GuardSystems.GuardAnomaly)
--   Guard         both ways        everything of the Guard role (see ServerScriptService.GuardSystems.GuardService)
Remotes.NAMES = {
	"SceneChanged", "PhoneMessage", "RolePick", "RoleState", "CutsceneCue", "ClueFound", "TitleCard",
	"Party", "JDialogue", "Clue", "SecretCard", "Ping", "Survival", "NPCSeen", "Notice", "Ending", "Shop", "Guard", "Anomaly",
}

local function folder(): Instance
	if RunService:IsServer() then
		local f = ReplicatedStorage:FindFirstChild("RemoteEvents")
		if not f then
			f = Instance.new("Folder")
			f.Name = "RemoteEvents"
			f.Parent = ReplicatedStorage
		end
		return f
	end
	return ReplicatedStorage:WaitForChild("RemoteEvents")
end

if RunService:IsServer() then
	local f = folder()
	for _, n in Remotes.NAMES do
		if not f:FindFirstChild(n) then
			local r = Instance.new("RemoteEvent")
			r.Name = n
			r.Parent = f
		end
	end
end

function Remotes.get(name: string): RemoteEvent
	local f = folder()
	if RunService:IsServer() then
		local r = f:FindFirstChild(name)
		assert(r and r:IsA("RemoteEvent"), "[J] unknown remote " .. name)
		return r
	end
	return f:WaitForChild(name) :: RemoteEvent
end

return Remotes
