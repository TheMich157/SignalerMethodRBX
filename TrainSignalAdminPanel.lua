--[[
    Train Signal Admin Panel (Client-side)
    Author: Michal
    Location in Roblox (client-side):
    -> StarterPlayer
        -> StarterPlayerScripts
            -> TrainSignalAdmin
                -> TrainSignalAdminPanel (LocalScript or ModuleScript)

    This module creates and manages the admin UI on the client.
    Place it inside StarterPlayerScripts (or StarterGui) so it runs on each client.
]]

-- ⛔ spúšťaj iba na klientovi
local RunService = game:GetService("RunService")
if RunService:IsServer() then return {} end

-- služby
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

-- PlayerGui (kam pôjde ScreenGui)
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- bezpečné require z ReplicatedStorage (ak máš UI moduly v RS, čo je správne pre klienta)
local UIManager = require(ReplicatedStorage:WaitForChild("TrainSignalUIManager"))
local AdminFunctions = require(ReplicatedStorage:WaitForChild("TrainSignalAdminFunctions"))

-- remote (vytvára server)
local adminEvent = ReplicatedStorage:WaitForChild("TrainSignalAdmin", 10)

local TrainSignalAdminPanel = {}


-- UI Elements
local adminUI = {
    mainPanel = nil,
    tabs = {},
    currentTab = nil
}

-- Admin panel tabs
local ADMIN_TABS = {
    users = {
        name = "User Management",
        icon = "👥",
        actions = {
            {name = "View Users", action = "view_users"},
            {name = "Edit Permissions", action = "edit_permissions"},
            {name = "Reset Progress", action = "reset_progress"},
            {name = "Ban User", action = "ban_user"}
        }
    },
    system = {
        name = "System Control",
        icon = "⚙️",
        actions = {
            {name = "System Status", action = "system_status"},
            {name = "Emergency Stop", action = "emergency_stop"},
            {name = "Reset Signals", action = "reset_signals"},
            {name = "Clear Routes", action = "clear_routes"}
        }
    },
    logs = {
        name = "Activity Logs",
        icon = "📋",
        actions = {
            {name = "View Logs", action = "view_logs"},
            {name = "Export Logs", action = "export_logs"},
            {name = "Clear Logs", action = "clear_logs"},
            {name = "Set Log Level", action = "set_log_level"}
        }
    },
    stats = {
        name = "Statistics",
        icon = "📊",
        actions = {
            {name = "System Analytics", action = "view_analytics"},
            {name = "Performance Reports", action = "view_reports"},
            {name = "Reset Stats", action = "reset_stats"},
            {name = "Export Data", action = "export_data"}
        }
    },
    maintenance = {
        name = "Maintenance",
        icon = "🔧",
        actions = {
            {name = "Schedule Maintenance", action = "schedule_maintenance"},
            {name = "Backup Data", action = "backup_data"},
            {name = "Restore Data", action = "restore_data"},
            {name = "Update System", action = "update_system"}
        }
    }
}

function TrainSignalAdminPanel.Initialize()
    -- 🚫 ak už UI existuje, necreatuj druhýkrát
    local existing = playerGui:FindFirstChild("TrainSignalAdminUI")
    local screenGui
    if existing then
        screenGui = existing
    else
        -- 🎯 hlavný container
        screenGui = Instance.new("ScreenGui")
        screenGui.Name = "TrainSignalAdminUI"
        screenGui.ResetOnSpawn = false
        screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        screenGui.Parent = playerGui
    end

    -- Create main admin panel (tvoj pôvodný kód)
    local panel = Instance.new("Frame")
    panel.Name = "AdminPanel"
    panel.Size = UDim2.new(1, -100, 1, -50)
    panel.Position = UDim2.new(0, 80, 0, 25)
    panel.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    panel.Visible = false
    panel.Parent = screenGui   -- ✅ parent do ScreenGui

    -- Create tab bar
    local tabBar = Instance.new("Frame")
    tabBar.Name = "TabBar"
    tabBar.Size = UDim2.new(0, 60, 1, 0)
    tabBar.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
    tabBar.Parent = panel

    -- Create content area
    local content = Instance.new("Frame")
    content.Name = "Content"
    content.Size = UDim2.new(1, -60, 1, 0)
    content.Position = UDim2.new(0, 60, 0, 0)
    content.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    content.Parent = panel

    -- Store reference
    adminUI.mainPanel = panel

    -- Register with UI Manager
    UIManager.RegisterComponent("admin", panel)

    -- Initialize tabs
    TrainSignalAdminPanel.InitializeTabs()
end
-- počúvaj admin status zo servera
local adminStatusEvent = ReplicatedStorage:WaitForChild("TrainSignalAdminStatus", 10)
adminStatusEvent.OnClientEvent:Connect(function(isAdmin)
    if adminUI and adminUI.mainPanel then
        adminUI.mainPanel.Visible = isAdmin  -- Admin uvidí panel, inak je skrytý
    end
end)

-- (voliteľne) okamžité overenie po štarte, ak server nestihol poslať event:
local adminCheckFn = ReplicatedStorage:FindFirstChild("TrainSignalAdminCheck")
if adminCheckFn then
    local ok, isAdmin = pcall(function()
        return adminCheckFn:InvokeServer()
    end)
    if ok and isAdmin and adminUI and adminUI.mainPanel then
        adminUI.mainPanel.Visible = true
    end
end


function TrainSignalAdminPanel.InitializeTabs()
    local tabBar = adminUI.mainPanel.TabBar
    local yPos = 10
    
    for tabId, tabInfo in pairs(ADMIN_TABS) do
        local tabButton = Instance.new("TextButton")
        tabButton.Name = tabId .. "Tab"
        tabButton.Size = UDim2.new(1, -10, 0, 50)
        tabButton.Position = UDim2.new(0, 5, 0, yPos)
        tabButton.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
        tabButton.Text = tabInfo.icon
        tabButton.TextSize = 24
        tabButton.Parent = tabBar
        
        -- Store reference
        adminUI.tabs[tabId] = {
            button = tabButton,
            info = tabInfo
        }
        
        -- Connect click handler
        tabButton.MouseButton1Click:Connect(function()
            TrainSignalAdminPanel.ShowTab(tabId)
        end)
        
        yPos = yPos + 60
    end
end

function TrainSignalAdminPanel.ShowTab(tabId)
    local content = adminUI.mainPanel.Content
    local tabInfo = ADMIN_TABS[tabId]
    
    -- Clear current content
    for _, child in ipairs(content:GetChildren()) do
        child:Destroy()
    end
    
    -- Update tab highlighting
    for id, tab in pairs(adminUI.tabs) do
        tab.button.BackgroundColor3 = id == tabId and
            Color3.fromRGB(70, 70, 70) or
            Color3.fromRGB(50, 50, 50)
    end
    
    -- Create header
    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 60)
    header.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    header.Parent = content
    
    local title = Instance.new("TextLabel")
    title.Text = tabInfo.name
    title.Size = UDim2.new(1, -20, 1, 0)
    title.Position = UDim2.new(0, 20, 0, 0)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.TextSize = 24
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header
    
    -- Create action buttons
    local actionsContainer = Instance.new("Frame")
    actionsContainer.Size = UDim2.new(1, -40, 1, -80)
    actionsContainer.Position = UDim2.new(0, 20, 0, 80)
    actionsContainer.BackgroundTransparency = 1
    actionsContainer.Parent = content
    
    -- Create grid layout for actions
    local gridLayout = Instance.new("UIGridLayout")
    gridLayout.CellSize = UDim2.new(0.5, -10, 0, 100)
    gridLayout.CellPadding = UDim2.new(0, 20, 0, 20)
    gridLayout.Parent = actionsContainer
    
    -- Create action cards
    for _, action in ipairs(tabInfo.actions) do
        local card = TrainSignalAdminPanel.CreateActionCard(action)
        card.Parent = actionsContainer
    end
    
    adminUI.currentTab = tabId
end

function TrainSignalAdminPanel.CreateActionCard(action)
    local card = Instance.new("Frame")
    card.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
    
    -- Add title
    local title = Instance.new("TextLabel")
    title.Text = action.name
    title.Size = UDim2.new(1, -20, 0, 30)
    title.Position = UDim2.new(0, 10, 0, 10)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.TextSize = 18
    title.Parent = card
    
    -- Add button
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, -20, 0, 40)
    button.Position = UDim2.new(0, 10, 1, -50)
    button.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
    button.Text = "Execute"
    button.TextColor3 = Color3.fromRGB(255, 255, 255)
    button.Parent = card
    
    -- Connect action handler
    button.MouseButton1Click:Connect(function()
        TrainSignalAdminPanel.ExecuteAction(action.action)
    end)
    
    return card
end

function TrainSignalAdminPanel.ExecuteAction(action)
    -- Handle different admin actions
    if action == "view_users" then
        TrainSignalAdminPanel.ViewUsers()
    elseif action == "edit_permissions" then
        TrainSignalAdminPanel.EditPermissions()
    elseif action == "system_status" then
        TrainSignalAdminPanel.ViewSystemStatus()
    elseif action == "view_logs" then
        TrainSignalAdminPanel.ViewLogs()
    elseif action == "emergency_stop" then
        TrainSignalAdminPanel.EmergencyStop()
    -- Add more action handlers
    end
end

function TrainSignalAdminPanel.ViewUsers()
    -- Request user list from server
    adminEvent:FireServer("get_users")
end

function TrainSignalAdminPanel.EditPermissions()
    -- Create permissions editor UI
    local editor = Instance.new("Frame")
    editor.Size = UDim2.new(0.8, 0, 0.8, 0)
    editor.Position = UDim2.new(0.1, 0, 0.1, 0)
    editor.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    editor.Parent = adminUI.mainPanel
    
    -- Add permission editing interface
    -- Will be populated with user data from server
end

function TrainSignalAdminPanel.ViewSystemStatus()
    -- Request system status from server
    adminEvent:FireServer("get_system_status")
end

function TrainSignalAdminPanel.ViewLogs()
    -- Request logs from server
    adminEvent:FireServer("get_logs")
end

function TrainSignalAdminPanel.EmergencyStop()
    -- Confirm action
    local confirm = Instance.new("Frame")
    confirm.Size = UDim2.new(0.4, 0, 0.2, 0)
    confirm.Position = UDim2.new(0.3, 0, 0.4, 0)
    confirm.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    confirm.Parent = adminUI.mainPanel
    
    local warning = Instance.new("TextLabel")
    warning.Text = "Are you sure you want to execute emergency stop?"
    warning.Size = UDim2.new(1, 0, 0.5, 0)
    warning.BackgroundTransparency = 1
    warning.TextColor3 = Color3.fromRGB(255, 100, 100)
    warning.Parent = confirm
    
    local buttonContainer = Instance.new("Frame")
    buttonContainer.Size = UDim2.new(1, 0, 0.5, 0)
    buttonContainer.Position = UDim2.new(0, 0, 0.5, 0)
    buttonContainer.BackgroundTransparency = 1
    buttonContainer.Parent = confirm
    
    -- Add confirm/cancel buttons
    local confirmButton = Instance.new("TextButton")
    confirmButton.Text = "Confirm"
    confirmButton.Size = UDim2.new(0.4, 0, 0.8, 0)
    confirmButton.Position = UDim2.new(0.1, 0, 0.1, 0)
    confirmButton.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    confirmButton.Parent = buttonContainer
    
    local cancelButton = Instance.new("TextButton")
    cancelButton.Text = "Cancel"
    cancelButton.Size = UDim2.new(0.4, 0, 0.8, 0)
    cancelButton.Position = UDim2.new(0.5, 0, 0.1, 0)
    cancelButton.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
    cancelButton.Parent = buttonContainer
    
    -- Connect button handlers
    confirmButton.MouseButton1Click:Connect(function()
        adminEvent:FireServer("emergency_stop")
        confirm:Destroy()
    end)
    
    cancelButton.MouseButton1Click:Connect(function()
        confirm:Destroy()
    end)
end

-- Handle admin events from server
adminEvent.OnClientEvent:Connect(function(action, data)
    if action == "users_list" then
        -- Update users list UI
    elseif action == "system_status" then
        -- Update system status display
    elseif action == "logs" then
        -- Update logs display
    elseif action == "error" then
        -- Show error message
        UIManager.ShowNotification("Admin Error", data.message, "error")
    end
end)

return TrainSignalAdminPanel