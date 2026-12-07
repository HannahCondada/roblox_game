-- HATINGGABI - night shift: clock, tasks, story stages, dawn ending
-- (ServerScriptService.GameSystems.ShiftManager)
-- workspace attributes: HG_Minutes (minutes after midnight), HG_Stage (0..4), HG_Elapsed (seconds)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local Config = require(Modules.Config)
local Lines = require(Modules.HorrorLines)
local Remotes = ReplicatedStorage:WaitForChild("RemoteEvents")
local TaskRE = Remotes:WaitForChild("TaskUpdate")
local SubtitleRE = Remotes:WaitForChild("Subtitle")
local ScreenFX = Remotes:WaitForChild("ScreenFX")

local signal = ServerStorage:WaitForChild("HG_Signal") :: BindableEvent

local END_MINUTES = 5 * 60 + 30
local minutes = Config.START_MINUTES
local elapsed = 0
workspace:SetAttribute("HG_Minutes", minutes)
workspace:SetAttribute("HG_Stage", 0)
workspace:SetAttribute("HG_Elapsed", 0)

-- tasks (shared by everyone on the shift)
local progress: { [string]: { [string]: boolean } } = {}
for _, t in Lines.Tasks do
	progress[t.id] = {}
end

local function taskState()
	local list = {}
	for _, t in Lines.Tasks do
		local n = 0
		for _ in progress[t.id] do
			n += 1
		end
		table.insert(list, { id = t.id, text = t.text, progress = math.min(n, t.count), count = t.count, done = n >= t.count })
	end
	return list
end

local function doneCount(): number
	local n = 0
	for _, t in taskState() do
		if t.done and t.id ~= "survive" then
			n += 1
		end
	end
	return n
end

local function broadcast(highlight: string?)
	TaskRE:FireAllClients(taskState(), highlight)
end

local function setStage(s: number)
	if s > (workspace:GetAttribute("HG_Stage") or 0) then
		workspace:SetAttribute("HG_Stage", s)
		print("[HG] stage", s)
	end
end

signal.Event:Connect(function(kind: string, id: string?, key: string?)
	if kind ~= "TaskProgress" or not id or not progress[id] then
		return
	end
	if progress[id][key or id] then
		return
	end
	progress[id][key or id] = true
	broadcast(id)
	local d = doneCount()
	if d >= 2 then
		setStage(1)
	end
	if d >= 4 then
		setStage(2)
	end
end)

Players.PlayerAdded:Connect(function(p)
	task.wait(3)
	TaskRE:FireClient(p, taskState(), nil)
	task.wait(4)
	SubtitleRE:FireClient(p, Lines.Thoughts.Start, 6)
end)

-- clock + stage timeline
task.spawn(function()
	while true do
		task.wait(1)
		elapsed += 1
		workspace:SetAttribute("HG_Elapsed", elapsed)
		if elapsed % Config.REAL_SECONDS_PER_MINUTE == 0 and minutes < END_MINUTES then
			minutes += 1
			workspace:SetAttribute("HG_Minutes", minutes)
			-- very slow sky drift; real dawn colour only in the last half hour
			Lighting.ClockTime = minutes / 60
		end
		-- time-based escalation in case players avoid the tasks
		if elapsed > 4 * 60 then
			setStage(1)
		end
		if elapsed > 10 * 60 then
			setStage(2)
		end
		if elapsed > 16 * 60 then
			setStage(3)
		end
		if minutes >= END_MINUTES and (workspace:GetAttribute("HG_Stage") or 0) < 4 then
			setStage(4)
			progress.survive.survive = true
			broadcast("survive")
			ScreenFX:FireAllClients("Dawn")
			SubtitleRE:FireAllClients("Umaga na. Nakaraos ka sa gabi. [It's morning. You made it through the night.]", 10)
		end
	end
end)

print("[HG] ShiftManager ready")
