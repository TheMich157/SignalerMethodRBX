-- XP Progress Bar - Pops up when gaining XP
-- Shows progress to next rank with visual loading bar

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Wait for XP notification remote
local xpNotifyRemote = ReplicatedStorage:WaitForChild("TrainSignalNotification", 10)

-- UI Constants
local BAR_WIDTH = 400
local BAR_HEIGHT = 80
local COLORS = {
	BG = Color3.fromRGB(30, 30, 35),
	BAR_BG = Color3.fromRGB(50, 50, 55),
	BAR_FILL = Color3.fromRGB(50, 200, 100),
	TEXT = Color3.fromRGB(255, 255, 255),
	TEXT_DIM = Color3.fromRGB(180, 180, 180)
}

-- Create ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "XPProgressBar"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Create progress bar (hidden by default)
local barFrame = Instance.new("Frame")
barFrame.Name = "XPBar"
barFrame.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
barFrame.Position = UDim2.new(1, 20, 0.85, -BAR_HEIGHT/2)  -- Off-screen right
barFrame.BackgroundColor3 = COLORS.BG
barFrame.BorderSizePixel = 0
barFrame.ZIndex = 1500
barFrame.Parent = screenGui

local barCorner = Instance.new("UICorner")
barCorner.CornerRadius = UDim.new(0, 10)
barCorner.Parent = barFrame

-- Title
local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -20, 0, 20)
titleLabel.Position = UDim2.fromOffset(10, 8)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.GothamBold
titleLabel.Text = "+0 XP"
titleLabel.TextColor3 = COLORS.TEXT
titleLabel.TextSize = 16
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent = barFrame

-- Progress background
local progressBG = Instance.new("Frame")
progressBG.Size = UDim2.new(1, -20, 0, 20)
progressBG.Position = UDim2.fromOffset(10, 32)
progressBG.BackgroundColor3 = COLORS.BAR_BG
progressBG.BorderSizePixel = 0
progressBG.Parent = barFrame

local progressBGCorner = Instance.new("UICorner")
progressBGCorner.CornerRadius = UDim.new(0, 10)
progressBGCorner.Parent = progressBG

-- Progress fill
local progressFill = Instance.new("Frame")
progressFill.Name = "Fill"
progressFill.Size = UDim2.new(0, 0, 1, 0)
progressFill.BackgroundColor3 = COLORS.BAR_FILL
progressFill.BorderSizePixel = 0
progressFill.Parent = progressBG

local progressFillCorner = Instance.new("UICorner")
progressFillCorner.CornerRadius = UDim.new(0, 10)
progressFillCorner.Parent = progressFill

-- XP text
local xpLabel = Instance.new("TextLabel")
xpLabel.Size = UDim2.new(1, -20, 0, 18)
xpLabel.Position = UDim2.fromOffset(10, 56)
xpLabel.BackgroundTransparency = 1
xpLabel.Font = Enum.Font.Gotham
xpLabel.Text = "0 / 100 XP"
xpLabel.TextColor3 = COLORS.TEXT_DIM
xpLabel.TextSize = 12
xpLabel.TextXAlignment = Enum.TextXAlignment.Left
xpLabel.Parent = barFrame

-- Rank info
local rankLabel = Instance.new("TextLabel")
rankLabel.Size = UDim2.new(1, -20, 0, 18)
rankLabel.Position = UDim2.fromOffset(10, 56)
rankLabel.BackgroundTransparency = 1
rankLabel.Font = Enum.Font.GothamBold
rankLabel.Text = "Next: Operator"
rankLabel.TextColor3 = COLORS.TEXT
rankLabel.TextSize = 12
rankLabel.TextXAlignment = Enum.TextXAlignment.Right
rankLabel.Parent = barFrame

-- Show XP gain animation
local function showXPGain(xpGained, currentXP, xpRequired, currentRank, nextRank)
	-- Update text
	titleLabel.Text = string.format("+%d XP", xpGained)
	xpLabel.Text = string.format("%d / %d XP", currentXP, xpRequired)
	rankLabel.Text = nextRank and ("Next: " .. nextRank) or "MAX RANK"
	
	-- Calculate progress (0 to 1)
	local progress = math.clamp(currentXP / math.max(xpRequired, 1), 0, 1)
	
	-- Slide in from right
	TweenService:Create(barFrame, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Position = UDim2.new(1, -BAR_WIDTH - 20, 0.85, -BAR_HEIGHT/2)
	}):Play()
	
	-- Animate progress bar
	task.delay(0.2, function()
		TweenService:Create(progressFill, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.new(progress, 0, 1, 0)
		}):Play()
	end)
	
	-- Hide after 4 seconds
	task.delay(4, function()
		TweenService:Create(barFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
			Position = UDim2.new(1, 20, 0.85, -BAR_HEIGHT/2)
		}):Play()
	end)
end

-- Listen for XP updates from server
if xpNotifyRemote then
	xpNotifyRemote.OnClientEvent:Connect(function(notifType, data)
		if notifType == "xp_gained" then
			showXPGain(
				data.xpGained or 0,
				data.currentXP or 0,
				data.xpRequired or 100,
				data.currentRank or "Unknown",
				data.nextRank
			)
		elseif notifType == "rank_up" then
			-- Show rank up notification
			titleLabel.Text = string.format("🎉 RANK UP! → %s", data.newRank or "Unknown")
			titleLabel.TextColor3 = Color3.fromRGB(255, 215, 0)
			barFrame.BackgroundColor3 = Color3.fromRGB(40, 120, 40)
			
			TweenService:Create(barFrame, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Position = UDim2.new(1, -BAR_WIDTH - 20, 0.85, -BAR_HEIGHT/2)
			}):Play()
			
			task.delay(5, function()
				TweenService:Create(barFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
					Position = UDim2.new(1, 20, 0.85, -BAR_HEIGHT/2)
				}):Play()
				
				task.delay(0.4, function()
					titleLabel.TextColor3 = COLORS.TEXT
					barFrame.BackgroundColor3 = COLORS.BG
				end)
			end)
		end
	end)
end

print("[XPProgressBar] ✓ Loaded - Shows XP progress when gaining XP")

