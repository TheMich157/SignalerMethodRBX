local TrainSignalRewardsHandler = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")


-- Get RemoteEvent
local rewardEvent = ReplicatedStorage:WaitForChild("TrainSignalRewards")
local Players = game:GetService("Players")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local RunService = game:GetService("RunService")
if RunService:IsServer() then return {} end  -- ochrana, ak by to require-ol server

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")


-- UI Elements (to be created in StarterGui)
local rewardsUI = {
    dailyRewardFrame = nil,
    milestoneFrame = nil,
    specialRewardFrame = nil,
    notifications = nil
}

-- Initialize UI
function TrainSignalRewardsHandler.InitializeUI()
    -- prevent duplicate GUIs
    local player = game:GetService("Players").LocalPlayer
    local playerGui = player:WaitForChild("PlayerGui")
    local existing = playerGui:FindFirstChild("TrainSignalRewardsUI")
    if existing then
        rewardsUI.dailyRewardFrame = existing:FindFirstChild("DailyRewardsFrame")
        rewardsUI.notifications    = existing:FindFirstChild("NotificationFrame")
        return
    end

    -- Create main rewards interface
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "TrainSignalRewardsUI"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Parent = playerGui   -- ✅ NIE StarterGui

    -- Create notification frame
    local notifFrame = Instance.new("Frame")
    notifFrame.Name = "NotificationFrame"
    notifFrame.Position = UDim2.new(0.8, 0, 0, 100)
    notifFrame.Size = UDim2.new(0.2, 0, 0.6, 0)
    notifFrame.BackgroundTransparency = 1
    notifFrame.Parent = screenGui

    -- Create daily rewards frame
    local dailyFrame = Instance.new("Frame")
    dailyFrame.Name = "DailyRewardsFrame"
    dailyFrame.Position = UDim2.new(0.5, -150, 0.5, -200)
    dailyFrame.Size = UDim2.new(0, 300, 0, 400)
    dailyFrame.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    dailyFrame.BackgroundTransparency = 0.1
    dailyFrame.Visible = false
    dailyFrame.Parent = screenGui

    -- Store UI references
    rewardsUI.dailyRewardFrame = dailyFrame
    rewardsUI.notifications    = notifFrame
end

-- Show notification
function TrainSignalRewardsHandler.ShowNotification(title, message, rewardType)
    local notification = Instance.new("Frame")
    notification.Size = UDim2.new(1, 0, 0, 80)
    notification.Position = UDim2.new(0, 0, 1, 0)
    notification.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    
    -- Add title and message
    local titleLabel = Instance.new("TextLabel")
    titleLabel.Text = title
    titleLabel.Size = UDim2.new(1, 0, 0, 30)
    titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    titleLabel.Parent = notification
    
    local messageLabel = Instance.new("TextLabel")
    messageLabel.Text = message
    messageLabel.Position = UDim2.new(0, 0, 0, 30)
    messageLabel.Size = UDim2.new(1, 0, 0, 50)
    messageLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
    messageLabel.Parent = notification
    
    -- Add to notification frame
    notification.Parent = rewardsUI.notifications
    
    -- Animate in
    notification:TweenPosition(
        UDim2.new(0, 0, 0, #rewardsUI.notifications:GetChildren() * 90),
        Enum.EasingDirection.Out,
        Enum.EasingStyle.Quad,
        0.5,
        true
    )
    
    -- Remove after delay
    spawn(function()
        wait(5)
        notification:TweenPosition(
            UDim2.new(1, 0, notification.Position.Y.Scale, notification.Position.Y.Offset),
            Enum.EasingDirection.In,
            Enum.EasingStyle.Quad,
            0.5,
            true,
            function()
                notification:Destroy()
            end
        )
    end)
end

-- Handle daily reward updates
function TrainSignalRewardsHandler.HandleDailyReward(data)
    TrainSignalRewardsHandler.ShowNotification(
        "Daily Reward!",
        string.format("You earned %d XP! (Streak: Day %d)", data.xp, data.streak),
        "daily"
    )
end

-- Handle milestone updates
function TrainSignalRewardsHandler.HandleMilestone(rewards)
    for _, reward in ipairs(rewards) do
        TrainSignalRewardsHandler.ShowNotification(
            "Milestone Achieved!",
            string.format("New title unlocked: %s (+%d XP)", reward.title, reward.xp),
            "milestone"
        )
    end
end

-- Handle special reward updates
function TrainSignalRewardsHandler.HandleSpecialReward(rewards)
    for _, reward in ipairs(rewards) do
        TrainSignalRewardsHandler.ShowNotification(
            "Special Achievement!",
            string.format("%s: %s (+%d XP)", reward.name, reward.title, reward.xp),
            "special"
        )
    end
end

-- Connect to reward events
rewardEvent.OnClientEvent:Connect(function(rewardType, data)
    if rewardType == "daily_reward" then
        TrainSignalRewardsHandler.HandleDailyReward(data)
    elseif rewardType == "milestone_rewards" then
        TrainSignalRewardsHandler.HandleMilestone(data)
    elseif rewardType == "special_rewards" then
        TrainSignalRewardsHandler.HandleSpecialReward(data)
    end
end)

-- Initialize when player is ready
Players.LocalPlayer.CharacterAdded:Connect(function()
    TrainSignalRewardsHandler.InitializeUI()
end)

return TrainSignalRewardsHandler