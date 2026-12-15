-- JATOT - Guard role: tuning, task texts and shared names (ReplicatedStorage.Modules.GuardConfig)
-- Read by the server (ServerScriptService.GuardSystems) and the clients (GuardClient, RepairClient).
-- All player-facing text is "Filipino [English]" like the rest of the game.

local G = {}

G.REMOTE = "Guard" -- one RemoteEvent for the whole role (see GuardSystems.GuardService for the message list)
G.ROLE = "Guard"
G.PROMPT_TAG = "J_GuardPrompt"

-- ---------------------------------------------------------------- pacing
G.Pace = {
	FIRST_TASK = 18, -- s after the shift starts
	GAP = { 16, 38 }, -- s between a finished task and the next one
	MIN_ACTIVE = 2,
	MAX_ACTIVE = 3,
	ORDINARY = 0.5, -- share of tasks that can never trigger a scare
	SCARE_GAP = 80, -- s, the least time between two Guard scares
	RECENT = 4, -- a task kind is not repeated until this many others came up (when possible)
	-- power failure: rolled once a night, never near the start or the end
	OUTAGE_CHANCE = 0.65,
	OUTAGE_WINDOW = { 0.3, 0.78 }, -- of the night
	SOLO_GRACE = 75, -- s before one player may repair both boxes when nobody else comes
}

-- pesos added to the player attribute J_ShiftPesos (the same takings the Pumper earns)
G.Reward = { LOW = 20, MED = 35, HIGH = 50, CRITICAL = 120 }

G.PriorityText = { LOW = "MABABA [LOW]", MED = "KATAMTAMAN [MEDIUM]", HIGH = "MATAAS [HIGH]", CRITICAL = "KRITIKAL [CRITICAL]" }
G.PriorityColor = {
	LOW = Color3.fromRGB(150, 196, 150),
	MED = Color3.fromRGB(232, 160, 60),
	HIGH = Color3.fromRGB(214, 84, 56),
	CRITICAL = Color3.fromRGB(230, 48, 38),
}
G.CategoryText = {
	Maintenance = "MAINTENANCE",
	Security = "SEGURIDAD [SECURITY]",
	Investigation = "IMBESTIGASYON [INVESTIGATION]",
	Recovery = "GAMIT [RECOVERY]",
	Emergency = "EMERGENCY",
}

-- ---------------------------------------------------------------- task kinds
-- weight: how often it comes up. Maintenance is frequent, investigations are occasional.
G.Tasks = {
	light = { cat = "Maintenance", prio = "HIGH", weight = 12, title = "Ayusin ang ilaw [Restore the perimeter light]" },
	fence_mesh = { cat = "Maintenance", prio = "HIGH", weight = 8, title = "Higpitan ang bakod [Tighten the fence]" },
	fence_sheet = { cat = "Maintenance", prio = "HIGH", weight = 7, title = "Ikabit ang yero [Fix the metal panel]" },
	breaker = { cat = "Maintenance", prio = "HIGH", weight = 8, title = "I-reset ang breaker [Reset the breaker]" },
	generator = { cat = "Maintenance", prio = "MED", weight = 9, title = "Alagaan ang generator [Service the generator]" },
	gate = { cat = "Security", prio = "HIGH", weight = 7, title = "Isara ang likod na gate [Secure the rear gate]" },
	rooms = { cat = "Security", prio = "MED", weight = 7, title = "I-lock ang mga silid [Lock the restricted rooms]" },
	patrol = { cat = "Security", prio = "LOW", weight = 9, title = "Mag-ronda [Walk the perimeter]" },
	vehicle = { cat = "Security", prio = "MED", weight = 7, title = "Suriin ang sasakyan [Inspect the parked vehicle]" },
	camera_fix = { cat = "Security", prio = "MED", weight = 7, title = "Ayusin ang CCTV [Repair the camera]" },
	camera_check = { cat = "Investigation", prio = "MED", weight = 6, title = "Tingnan ang CCTV [Check the camera]" },
	footprints = { cat = "Investigation", prio = "MED", weight = 5, title = "Sundan ang mga bakas [Follow the footprints]" },
	scratches = { cat = "Investigation", prio = "MED", weight = 5, title = "Suriin ang mga kalmot [Examine the scratches]" },
	sound = { cat = "Investigation", prio = "MED", weight = 6, title = "Alamin ang ingay [Investigate the noise]" },
	lost = { cat = "Recovery", prio = "LOW", weight = 8, title = "Hanapin ang nawawalang gamit [Find the missing gear]" },
}

-- ---------------------------------------------------------------- repairs
G.Wires = {
	{ key = "A", color = Color3.fromRGB(196, 58, 46) },
	{ key = "B", color = Color3.fromRGB(222, 182, 60) },
	{ key = "C", color = Color3.fromRGB(62, 110, 190) },
	{ key = "D", color = Color3.fromRGB(72, 150, 84) },
	{ key = "E", color = Color3.fromRGB(216, 210, 192) },
	{ key = "F", color = Color3.fromRGB(218, 118, 44) },
}
G.FuseRatings = { 10, 15, 20, 30 }
G.BreakerNames = { "ILAW", "POMPA", "AIRCON", "REF", "CCTV", "LABAS" }
G.REACH = 13 -- studs from the box before the repair panel closes

-- ---------------------------------------------------------------- radio: fixed lines only (no free text)
G.RadioCalls = {
	status = "Lahat, kumusta? Mag-report kayo. [Everyone, report your status.]",
	help = "Kailangan ko ng tulong dito. [I need help here.]",
	inside = "Pumasok muna kayo sa tindahan. [Get inside the store.]",
	clear = "Malinis dito. Balik sa trabaho. [All clear. Back to work.]",
	boxA = "Isang tao sa Fusebox A, Main Electrical Room. [One person to Fusebox A.]",
	boxB = "Isang tao sa Fusebox B, Generator Room sa likod. [One person to Fusebox B.]",
}
G.RadioOrder = { "status", "help", "inside", "clear", "boxA", "boxB" }

G.CamNames = {
	"CAM 1  LOOB NG TINDAHAN", "CAM 2  HARAPAN", "CAM 3  CR / GILID", "CAM 4  HIGHWAY", "CAM 5  SULOK NG TINDAHAN",
	"CAM 6  KAHERA", "CAM 7  LIKOD / GENERATOR", "CAM 8  PARADAHAN",
}

-- the vehicle report
G.Verdicts = {
	normal = "Maayos, babalik ang may-ari [Normal, owner will return]",
	abandoned = "Inabandona na [Abandoned]",
	suspicious = "Kahina-hinala, ireport [Suspicious, report it]",
}
G.VerdictOrder = { "normal", "abandoned", "suspicious" }

-- Client only, used by the Guard and Pumper panels: they carry sentences to read on the move, so they don't shrink with a small window as far as
-- the other JUI panels do (those stop at 0.55). A panel is never made bigger than the screen.
--   least = the smallest scale (0.85), share = the most of the screen's width it may take (0.94)
function G.readable(root: GuiObject, least: number?, share: number?): UIScale
	local old = root:FindFirstChildOfClass("UIScale")
	if old then
		old:Destroy()
	end
	local s = Instance.new("UIScale")
	local cam = workspace.CurrentCamera
	local function fit()
		local v = cam.ViewportSize
		local k = math.clamp(math.min(v.Y / 800, v.X / 1280), least or 0.85, 1.3)
		local w, h = root.Size.X.Offset, root.Size.Y.Offset
		s.Scale = math.min(k, v.X * (share or 0.94) / math.max(w, 1), v.Y * 0.94 / math.max(h, 1))
	end
	fit()
	s.Parent = root
	local conn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	root:GetPropertyChangedSignal("Size"):Connect(fit)
	root.Destroying:Once(function()
		conn:Disconnect()
	end)
	return s
end

return G
