local RunService = game:GetService("RunService")
if RunService:IsServer() then return {} end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local adminEnabled = false
local lockedPlayers = {}

-- Single UI container to avoid duplicates
local function getOrCreateScreenGui()
    local playerGui = player:WaitForChild("PlayerGui")
    local existing = playerGui:FindFirstChild("TrainSignalAdminMiniUI")
    if existing then return existing end

    local sg = Instance.new("ScreenGui")
    sg.Name = "TrainSignalAdminMiniUI"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    sg.Parent = playerGui
    return sg
end

-- Get or create admin UI
local function CreateAdminUI()
    local screenGui = getOrCreateScreenGui()

    -- If UI already exists (after respawn), reuse it
    local existingFrame = screenGui:FindFirstChild("TrainSignalAdminFrame")
    local existingToggle = screenGui:FindFirstChild("TrainSignalAdminToggle")
    if existingFrame and existingToggle then
        -- rebuild player list once
        local list = existingFrame:FindFirstChild("ScrollingFrame", true)
        local layout = list and list:FindFirstChildOfClass("UIListLayout")
        local function refreshCanvas()
            if list and layout then
                list.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 10)
            end
        end
        if layout then
            layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshCanvas)
            refreshCanvas()
        end
        return {
            frame = existingFrame,
            toggle = existingToggle,
            updateList = function() end, -- not re-binding here; safe no-op
        }
    end

    -- Create main panel
    local adminFrame = Instance.new("Frame")
    adminFrame.Name = "TrainSignalAdminFrame"
    adminFrame.Size = UDim2.new(0, 200, 0, 300)
    adminFrame.Position = UDim2.new(1, -220, 0.5, -150)
    adminFrame.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
    adminFrame.BorderSizePixel = 0
    adminFrame.Visible = false
    adminFrame.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = adminFrame

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, 0, 0, 30)
    title.Position = UDim2.new(0, 0, 0, 0)
    title.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
    title.Text = "Signal Admin"
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 16
    title.Parent = adminFrame

    local titleCorner = Instance.new("UICorner")
    titleCorner.CornerRadius = UDim.new(0, 8)
    titleCorner.Parent = title

    -- Player list
    local playerList = Instance.new("ScrollingFrame")
    playerList.Name = "PlayerList"
    playerList.Size = UDim2.new(1, -20, 1, -90)
    playerList.Position = UDim2.new(0, 10, 0, 80)
    playerList.BackgroundTransparency = 1
    playerList.ScrollBarThickness = 4
    playerList.Parent = adminFrame

    local listLayout = Instance.new("UIListLayout")
    listLayout.Padding = UDim.new(0, 5)
    listLayout.Parent = playerList

    -- Toggle button (small floating)
    local toggleButton = Instance.new("TextButton")
    toggleButton.Name = "TrainSignalAdminToggle"
    toggleButton.Size = UDim2.new(0, 40, 0, 40)
    toggleButton.Position = UDim2.new(1, -50, 0, 10)
    toggleButton.BackgroundColor3 = Color3.fromRGB(60, 60, 65)
    toggleButton.Text = "🔒"
    toggleButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    toggleButton.TextSize = 18
    toggleButton.Font = Enum.Font.GothamBold
    toggleButton.Visible = false -- Only shown when admin
    toggleButton.Parent = screenGui

    local toggleCorner = Instance.new("UICorner")
    toggleCorner.CornerRadius = UDim.new(0, 8)
    toggleCorner.Parent = toggleButton

    toggleButton.MouseButton1Click:Connect(function()
        adminFrame.Visible = not adminFrame.Visible
    end)

    -- Functions to update player list
    local function CreatePlayerEntry(targetPlayer)
        local entry = Instance.new("Frame")
        entry.Size = UDim2.new(1, 0, 0, 50)
        entry.BackgroundColor3 = Color3.fromRGB(50, 50, 55)

        local entryCorner = Instance.new("UICorner")
        entryCorner.CornerRadius = UDim.new(0, 6)
        entryCorner.Parent = entry

        local nameLabel = Instance.new("TextLabel")
        nameLabel.Size = UDim2.new(0.6, 0, 1, 0)
        nameLabel.Position = UDim2.new(0, 10, 0, 0)
        nameLabel.BackgroundTransparency = 1
        nameLabel.Text = targetPlayer.Name
        nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        nameLabel.TextXAlignment = Enum.TextXAlignment.Left
        nameLabel.Font = Enum.Font.Gotham
        nameLabel.TextSize = 14
        nameLabel.Parent = entry

        local lockButton = Instance.new("TextButton")
        lockButton.Size = UDim2.new(0, 60, 0, 30)
        lockButton.Position = UDim2.new(1, -70, 0.5, -15)
        lockButton.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
        lockButton.Text = "Lock"
        lockButton.TextColor3 = Color3.fromRGB(255, 255, 255)
        lockButton.Font = Enum.Font.GothamBold
        lockButton.TextSize = 14
        lockButton.Parent = entry

        local buttonCorner = Instance.new("UICorner")
        buttonCorner.CornerRadius = UDim.new(0, 6)
        buttonCorner.Parent = lockButton

        local function UpdateLockState()
            local isLocked = lockedPlayers[targetPlayer.UserId]
            lockButton.Text = isLocked and "Unlock" or "Lock"
            lockButton.BackgroundColor3 = isLocked and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
        end

        lockButton.MouseButton1Click:Connect(function()
            local remoteEvent = ReplicatedStorage:WaitForChild("TrainSignalAdminCommand", 10)
            local isLocked = lockedPlayers[targetPlayer.UserId]
            if isLocked then
                remoteEvent:FireServer("unlock", targetPlayer.UserId)
            else
                local duration = tonumber(player:GetAttribute("LastLockDuration")) or 300
                duration = math.max(30, math.min(duration, 3600))
                remoteEvent:FireServer("lock", targetPlayer.UserId, duration, "Administrative action")
            end
        end)

        UpdateLockState()
        entry.Name = targetPlayer.Name
        return entry
    end

    local function refreshCanvas()
        playerList.CanvasSize = UDim2.fromOffset(0, listLayout.AbsoluteContentSize.Y + 10)
    end
    listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshCanvas)

    -- Update player list
    local function UpdatePlayerList()
        for _, child in ipairs(playerList:GetChildren()) do
            if child:IsA("Frame") then child:Destroy() end
        end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= player then
                CreatePlayerEntry(plr).Parent = playerList
            end
        end
        refreshCanvas()
    end

    Players.PlayerAdded:Connect(UpdatePlayerList)
    Players.PlayerRemoving:Connect(UpdatePlayerList)

    UpdatePlayerList()

    return {
        frame = adminFrame,
        toggle = toggleButton,
        updateList = UpdatePlayerList
    }
end

-- Initialize
local adminUI = CreateAdminUI()

-- Listen for admin status updates
local adminStatusEvent = ReplicatedStorage:WaitForChild("TrainSignalAdminStatus", 10)
adminStatusEvent.OnClientEvent:Connect(function(isAdmin, duration)
    adminEnabled = isAdmin
    adminUI.toggle.Visible = isAdmin
    if not isAdmin then
        adminUI.frame.Visible = false
    end
end)

-- Listen for lock updates
local lockEvent = ReplicatedStorage:WaitForChild("TrainSignalLockUpdate", 10)
lockEvent.OnClientEvent:Connect(function(targetUserId, isLocked, duration)
    lockedPlayers[targetUserId] = isLocked and duration or nil
    adminUI.updateList()
end)

-- Return the module
return {
    IsAdmin = function() return adminEnabled end,
    ShowUI = function() adminUI.frame.Visible = true end,
    HideUI = function() adminUI.frame.Visible = false end
}
