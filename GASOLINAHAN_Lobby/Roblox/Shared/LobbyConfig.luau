--!strict
-- GASOLINAHAN Lobby - shared settings (ReplicatedStorage.LobbyShared.LobbyConfig)
-- Used by the lobby place only. Nothing here is read by the gas station place.

local LobbyConfig = {}

-- The existing gas station gameplay place (same experience). Groups are sent to fresh reserved servers of it.
LobbyConfig.GAMEPLAY_PLACE_ID = 128144342912033

-- Groups
LobbyConfig.MAX_GROUP_SIZE = 4
LobbyConfig.TERMINAL_COUNT = 8 -- one group per registration terminal; the most groups forming at once on one lobby server
LobbyConfig.ACTION_COOLDOWN = 0.35 -- seconds between group requests from one player

-- Starting
LobbyConfig.COUNTDOWN_SECONDS = 5
LobbyConfig.LOADING_MIN_SECONDS = 2.5 -- the loading screen shows at least this long before the teleport call
LobbyConfig.RESERVE_RETRIES = 3
LobbyConfig.TELEPORT_RETRIES = 2 -- extra tries for a player whose teleport failed
LobbyConfig.TELEPORT_TIMEOUT = 25 -- seconds; members still here after this are put back in their group

-- The gas station's roles, in the order they are handed out (first member gets the first role).
-- Must match ReplicatedStorage.Modules.Roles.list in the gameplay place, which checks every role it receives.
LobbyConfig.ROLES = { "Cashier", "Pumper", "Rider", "Guard" }

-- Reconnect store shared with the gameplay place (MemoryStore hash map, same experience).
-- The gameplay place's RoleService reads and clears it; the lobby only writes the entry when a group leaves.
LobbyConfig.ACTIVE_RUNS_MAP = "J_ActiveRuns"
LobbyConfig.ACTIVE_RUN_TTL = 3600

-- Text (Taglish, with English in brackets, like the gameplay place)
LobbyConfig.Text = {
	noTerminal = "Walang bakanteng terminal. [All terminals are taken.]",
	alreadyInGroup = "Nasa grupo ka na. Umalis muna. [You're already in a group. Leave it first.]",
	notInGroup = "Wala ka pang grupo. [You're not in a group.]",
	groupFull = "Puno na ang grupong 'yan. [That group is full.]",
	groupGone = "Wala na ang grupong 'yan. [That group no longer exists.]",
	groupBusy = "Paalis na ang grupong 'yan. [That group is already leaving.]",
	notLeader = "Ang lider lang ang puwedeng magsimula. [Only the leader can start.]",
	tooFast = "Dahan-dahan lang. [Slow down.]",
	newLeader = "Ikaw na ang lider ng grupo. [You are now the group leader.]",
	leaderLeft = "Umalis ang lider. Hindi natuloy ang pag-alis. [The leader left. The start was cancelled.]",
	teleportFailed = "Hindi natuloy ang biyahe. Subukan ulit. [The teleport failed. Try again.]",
	studioTeleport = "Studio: hindi gumagana ang teleport dito. Sa live server ito tutuloy. [Studio can't teleport; this works on a live server.]",
	cancelled = "Kinansela ang pag-alis. [Start cancelled.]",
}

return LobbyConfig
