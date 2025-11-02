--[[
    Train Signal Settings Module
    Author: Michal
    Location in Roblox:
    -> ReplicatedStorage
        -> TrainSignalShared
            -> TrainSignalSettings (ModuleScript)
    
    This module manages system settings and configurations.
    Must be placed within TrainSignalShared folder in ReplicatedStorage for both server and client access.
]]

local TrainSignalSettings = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- Get other modules
local UIManager = require(script.Parent.TrainSignalUIManager)

-- Remote events
local settingsEvent = ReplicatedStorage:WaitForChild("TrainSignalSettings")

-- Default settings
local DEFAULT_SETTINGS = {
    interface = {
        theme = "dark",
        fontSize = "medium",
        showNotifications = true,
        soundEffects = true,
        colorBlindMode = false
    },
    gameplay = {
        tutorialEnabled = true,
        showHints = true,
        autoSave = true,
        difficulty = "normal"
    },
    controls = {
        mouseSensitivity = 5,
        keyboardControls = {
            confirm = "Return",
            cancel = "Backspace",
            menu = "Tab"
        }
    },
    notifications = {
        showAlerts = true,
        soundEnabled = true,
        duration = 5
    }
}

-- Current settings
local currentSettings = {}

-- UI Elements
local settingsUI = {
    mainPanel = nil,
    categories = {},
    inputs = {}
}

function TrainSignalSettings.Initialize()
    -- Create settings panel
    local panel = Instance.new("Frame")
    panel.Name = "SettingsPanel"
    panel.Size = UDim2.new(1, -100, 1, -50)
    panel.Position = UDim2.new(0, 80, 0, 25)
    panel.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    panel.Visible = false
    
    -- Create categories list
    local categories = Instance.new("Frame")
    categories.Name = "Categories"
    categories.Size = UDim2.new(0.25, 0, 1, 0)
    categories.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
    categories.Parent = panel
    
    -- Create settings content area
    local content = Instance.new("ScrollingFrame")
    content.Name = "Content"
    content.Size = UDim2.new(0.75, 0, 1, 0)
    content.Position = UDim2.new(0.25, 0, 0, 0)
    content.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    content.Parent = panel
    
    -- Store reference
    settingsUI.mainPanel = panel
    
    -- Register with UI Manager
    UIManager.RegisterComponent("settings", panel)
    
    -- Initialize categories
    TrainSignalSettings.InitializeCategories()
    
    -- Load default settings
    TrainSignalSettings.LoadDefaultSettings()
end

function TrainSignalSettings.InitializeCategories()
    local categories = settingsUI.mainPanel.Categories
    local content = settingsUI.mainPanel.Content
    
    -- Create category buttons
    local categoryList = {
        "Interface",
        "Gameplay",
        "Controls",
        "Notifications"
    }
    
    for i, category in ipairs(categoryList) do
        local button = Instance.new("TextButton")
        button.Name = category
        button.Size = UDim2.new(1, 0, 0, 40)
        button.Position = UDim2.new(0, 0, 0, (i-1) * 45)
        button.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
        button.Text = category
        button.TextColor3 = Color3.fromRGB(255, 255, 255)
        button.Parent = categories
        
        -- Store reference
        settingsUI.categories[category:lower()] = button
        
        -- Connect click handler
        button.MouseButton1Click:Connect(function()
            TrainSignalSettings.ShowCategory(category:lower())
        end)
    end
end

function TrainSignalSettings.CreateSettingInput(setting, value, inputType)
    local container = Instance.new("Frame")
    container.Size = UDim2.new(1, -20, 0, 60)
    container.BackgroundTransparency = 1
    
    local label = Instance.new("TextLabel")
    label.Text = setting:gsub("([A-Z])", " %1"):sub(2)
    label.Size = UDim2.new(0.5, 0, 1, 0)
    label.BackgroundTransparency = 1
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = container
    
    local input
    if inputType == "toggle" then
        input = Instance.new("TextButton")
        input.Size = UDim2.new(0, 80, 0, 30)
        input.Position = UDim2.new(0.5, 10, 0.5, -15)
        input.BackgroundColor3 = value and Color3.fromRGB(0, 120, 0) or Color3.fromRGB(120, 0, 0)
        input.Text = value and "ON" or "OFF"
        input.TextColor3 = Color3.fromRGB(255, 255, 255)
        
        input.MouseButton1Click:Connect(function()
            value = not value
            input.Text = value and "ON" or "OFF"
            input.BackgroundColor3 = value and Color3.fromRGB(0, 120, 0) or Color3.fromRGB(120, 0, 0)
            TrainSignalSettings.UpdateSetting(setting, value)
        end)
    elseif inputType == "slider" then
        input = Instance.new("Frame")
        input.Size = UDim2.new(0.5, -20, 0, 30)
        input.Position = UDim2.new(0.5, 10, 0.5, -15)
        input.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
        
        local slider = Instance.new("TextButton")
        slider.Size = UDim2.new(0.1, 0, 1, 0)
        slider.Position = UDim2.new(value/10, 0, 0, 0)
        slider.BackgroundColor3 = Color3.fromRGB(100, 100, 100)
        slider.Text = ""
        slider.Parent = input
        
        -- Add slider functionality
    elseif inputType == "dropdown" then
        input = Instance.new("TextButton")
        input.Size = UDim2.new(0.5, -20, 0, 30)
        input.Position = UDim2.new(0.5, 10, 0.5, -15)
        input.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
        input.Text = value
        input.TextColor3 = Color3.fromRGB(255, 255, 255)
        
        -- Add dropdown functionality
    end
    
    input.Parent = container
    settingsUI.inputs[setting] = input
    
    return container
end

function TrainSignalSettings.ShowCategory(category)
    -- Clear current content
    local content = settingsUI.mainPanel.Content
    for _, child in ipairs(content:GetChildren()) do
        if child:IsA("Frame") then
            child:Destroy()
        end
    end
    
    -- Highlight selected category
    for cat, button in pairs(settingsUI.categories) do
        button.BackgroundColor3 = cat == category and
            Color3.fromRGB(60, 60, 60) or
            Color3.fromRGB(45, 45, 45)
    end
    
    -- Show settings for selected category
    local settings = currentSettings[category] or {}
    local yPos = 10
    
    for setting, value in pairs(settings) do
        local inputType = type(value) == "boolean" and "toggle" or
                         type(value) == "number" and "slider" or
                         "dropdown"
        
        local input = TrainSignalSettings.CreateSettingInput(setting, value, inputType)
        input.Position = UDim2.new(0, 10, 0, yPos)
        input.Parent = content
        
        yPos = yPos + 70
    end
end

function TrainSignalSettings.LoadDefaultSettings()
    currentSettings = table.clone(DEFAULT_SETTINGS)
    
    -- Load from DataStore if available
    local success, saved = pcall(function()
        return settingsEvent:InvokeServer("load")
    end)
    
    if success and saved then
        for category, settings in pairs(saved) do
            if currentSettings[category] then
                for setting, value in pairs(settings) do
                    if currentSettings[category][setting] ~= nil then
                        currentSettings[category][setting] = value
                    end
                end
            end
        end
    end
end

function TrainSignalSettings.UpdateSetting(setting, value)
    -- Find category and setting
    for category, settings in pairs(currentSettings) do
        for s, _ in pairs(settings) do
            if s == setting then
                currentSettings[category][setting] = value
                
                -- Save settings
                settingsEvent:FireServer("update", category, setting, value)
                
                -- Update UI if needed
                local input = settingsUI.inputs[setting]
                if input then
                    if type(value) == "boolean" then
                        input.Text = value and "ON" or "OFF"
                        input.BackgroundColor3 = value and
                            Color3.fromRGB(0, 120, 0) or
                            Color3.fromRGB(120, 0, 0)
                    elseif type(value) == "number" then
                        -- Update slider position
                    else
                        input.Text = tostring(value)
                    end
                end
                
                return
            end
        end
    end
end

function TrainSignalSettings.GetSetting(category, setting)
    return currentSettings[category] and currentSettings[category][setting]
end

-- Handle settings events
settingsEvent.OnClientEvent:Connect(function(action, ...)
    local args = {...}
    if action == "update" then
        local category, setting, value = unpack(args)
        if currentSettings[category] and currentSettings[category][setting] ~= nil then
            currentSettings[category][setting] = value
        end
    end
end)

return TrainSignalSettings