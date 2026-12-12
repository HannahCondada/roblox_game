-- Shift HUD and sky (StarterPlayer.StarterPlayerScripts.ShiftHUD)
--  * Top middle: DAY 01 / SHIFT ENDS AT 6:00 AM.   Top right: the time / NIGHT SHIFT.   Top left stays empty.
--    White text with a soft shadow, no panels.
--  * The station stays night. At 6:00 AM a big DAY card shows, the day number goes up and the clock is 10:00 PM again.
--  * R7 (docs/redesign/ART_DIRECTION.md): the 2 AM grade. A low, faintly green fog (ref 1: sickly fluorescent green
--    against oxidised red) and a muted, slightly green colour grade on Lighting.AnalogGrade. It deepens a little as the
--    night gets worse ("dread": prologue scene 3+ = 1, lockdown = 1 + survival threat, max 4), never enough to hide the
--    forecourt. LobbyZone takes the Atmosphere and AnalogGrade out while in the lobby, so none of this reaches it.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Remotes = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Remotes"))

local NIGHT = {
	lighting = { ClockTime = 0.5, Brightness = 1, Ambient = Color3.fromRGB(22, 26, 30), OutdoorAmbient = Color3.fromRGB(34, 44, 50), ExposureCompensation = 0.1, EnvironmentDiffuseScale = 0.05, EnvironmentSpecularScale = 0.05 },
	air = { Color = Color3.fromRGB(34, 44, 38), Decay = Color3.fromRGB(12, 18, 16), Density = 0.36, Offset = 0.12, Glare = 0, Haze = 1.6 },
	grade = { Brightness = -0.02, Contrast = 0.12, Saturation = -0.18, TintColor = Color3.fromRGB(228, 240, 224) },
}
-- per dread step (0..4): a little more fog and green, a little less colour
local DREAD_STEP = { density = 0.025, haze = 0.15, saturation = -0.03, tintG = 2, tintRB = -4 }

-- ---------------------------------------------------------------- HUD
local gui = Instance.new("ScreenGui")
gui.Name = "ShiftHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 11 -- above the tape vignette in GameUI
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local function line(text: string, size: number, bold: boolean, align: Enum.TextXAlignment, position: UDim2, anchor: Vector2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = anchor
	l.Position = position
	l.Size = UDim2.fromOffset(320, size + 8)
	l.FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json", bold and Enum.FontWeight.Regular or Enum.FontWeight.Light)
	l.Text = text
	l.TextSize = size
	l.TextColor3 = Color3.fromRGB(255, 255, 255)
	l.TextXAlignment = align
	l.Parent = gui
	local shadow = Instance.new("UIStroke") -- soft shadow around the letters
	shadow.Color = Color3.new(0, 0, 0)
	shadow.Thickness = 0.8
	shadow.Transparency = 0.7
	shadow.Parent = l
	return l
end
local MID, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local dayLabel = line("DAY 01", 28, true, MID, UDim2.new(0.5, 0, 0, 12), Vector2.new(0.5, 0))
local endsLabel = line("SHIFT ENDS AT 6:00 AM", 15, false, MID, UDim2.new(0.5, 0, 0, 44), Vector2.new(0.5, 0))
local timeLabel = line("10:00 PM", 26, true, RIGHT, UDim2.new(1, -20, 0, 12), Vector2.new(1, 0))
local shiftLabel = line("NIGHT SHIFT", 15, false, RIGHT, UDim2.new(1, -20, 0, 43), Vector2.new(1, 0))

-- the big "DAY 02" in the middle of the screen when a new day starts
local card = line("", 64, false, MID, UDim2.fromScale(0.5, 0.4), Vector2.new(0.5, 0.5))
card.Size = UDim2.new(1, 0, 0, 80)
card.TextTransparency = 1
local cardShadow = card:FindFirstChildOfClass("UIStroke") :: UIStroke
cardShadow.Transparency = 1

local function showCard(text: string)
	card.Text = text
	local fadeIn = TweenInfo.new(1.2, Enum.EasingStyle.Sine)
	TweenService:Create(card, fadeIn, { TextTransparency = 0 }):Play()
	TweenService:Create(cardShadow, fadeIn, { Transparency = 0.7 }):Play()
	task.delay(4, function()
		local fadeOut = TweenInfo.new(1.4, Enum.EasingStyle.Sine)
		TweenService:Create(card, fadeOut, { TextTransparency = 1 }):Play()
		TweenService:Create(cardShadow, fadeOut, { Transparency = 1 }):Play()
	end)
end

local function atStation(): boolean
	return player:GetAttribute("InLobby") ~= true
end

local function dayText(): string
	return string.format("DAY %02d", workspace:GetAttribute("J_Day") or 1)
end

local function refresh()
	gui.Enabled = atStation() and player:GetAttribute("J_InRun") == true
	dayLabel.Text = dayText()
end

local function dread(): number
	local scene = workspace:GetAttribute("J_Scene") or 0
	if scene >= 6 then
		return math.min(4, 1 + (workspace:GetAttribute("J_Threat") or 0))
	end
	return if scene >= 3 then 1 else 0
end

local gradeTween: Tween? = nil
local airTween: Tween? = nil
local function applyGrade(instant: boolean)
	local d = dread()
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	local cc = Lighting:FindFirstChild("AnalogGrade")
	local info = TweenInfo.new(instant and 0 or 12, Enum.EasingStyle.Sine)
	if air then
		if airTween then
			airTween:Cancel()
		end
		local goal = { Density = NIGHT.air.Density + d * DREAD_STEP.density, Haze = NIGHT.air.Haze + d * DREAD_STEP.haze }
		airTween = TweenService:Create(air, info, goal)
		;(airTween :: Tween):Play()
	end
	if cc and cc:IsA("ColorCorrectionEffect") then
		if gradeTween then
			gradeTween:Cancel()
		end
		local t = NIGHT.grade.TintColor
		local tint = Color3.fromRGB(
			math.clamp(t.R * 255 + d * DREAD_STEP.tintRB, 0, 255),
			math.clamp(t.G * 255 + d * DREAD_STEP.tintG, 0, 255),
			math.clamp(t.B * 255 + d * DREAD_STEP.tintRB, 0, 255)
		)
		gradeTween = TweenService:Create(cc, info, {
			Brightness = NIGHT.grade.Brightness,
			Contrast = NIGHT.grade.Contrast,
			Saturation = NIGHT.grade.Saturation + d * DREAD_STEP.saturation,
			TintColor = tint,
		})
		;(gradeTween :: Tween):Play()
	end
end

local function nightSky()
	for k, v in NIGHT.lighting do
		(Lighting :: any)[k] = v
	end
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		for k, v in NIGHT.air do
			(air :: any)[k] = v
		end
	end
	applyGrade(true)
end

local function onPlace()
	-- wait a moment so LobbyZone has finished swapping the lobby lighting out
	task.delay(0.2, function()
		if atStation() then
			nightSky()
		end
		refresh()
	end)
end

Remotes.get("Survival").OnClientEvent:Connect(function(kind: any, data: any)
	if kind == "state" and type(data) == "table" and data.clock then
		-- the minutes are counted but not shown: the label only changes when a new hour starts
		timeLabel.Text = (string.gsub(data.clock, ":%d%d", ":00"))
	end
end)
player:GetAttributeChangedSignal("InLobby"):Connect(onPlace)
player:GetAttributeChangedSignal("J_InRun"):Connect(function()
	timeLabel.Text = "10:00 PM"
	onPlace()
end)
local function onDread()
	if atStation() then
		applyGrade(false)
	end
end
workspace:GetAttributeChangedSignal("J_Scene"):Connect(onDread)
workspace:GetAttributeChangedSignal("J_Threat"):Connect(onDread)
workspace:GetAttributeChangedSignal("J_Day"):Connect(function()
	refresh()
	if (workspace:GetAttribute("J_Day") or 1) > 1 and gui.Enabled then
		timeLabel.Text = "10:00 PM"
		showCard(dayText())
	end
end)
onPlace()
