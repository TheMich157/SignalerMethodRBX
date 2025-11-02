--[[
    Train Signal Tutorial Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalCore
            -> TrainSignalTutorial (ModuleScript)
    
    This module manages the tutorial system and content.
    Must be placed within TrainSignalCore folder in ServerScriptService.
]]

local TrainSignalTutorial = {}

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

-- Get other modules
local UIManager = require(script.Parent.TrainSignalUIManager)
local Settings = require(script.Parent.TrainSignalSettings)

-- Tutorial content
local TUTORIAL_CONTENT = {
    basics = {
        {
            title = "Welcome to Train Signal System",
            content = "Learn how to manage train signals and ensure safe railway operations.",
            steps = {
                "Click through this tutorial to learn the basics",
                "You can access this tutorial anytime from the Help menu",
                "Let's start with the basics of signal operations"
            }
        },
        {
            title = "Signal Operations",
            content = "Understanding signal types and their meanings.",
            steps = {
                "Red signals indicate STOP",
                "Yellow signals indicate CAUTION",
                "Green signals indicate PROCEED"
            }
        }
    },
    advanced = {
        {
            title = "Route Management",
            content = "Learn how to create and manage train routes.",
            steps = {
                "Click on starting signal",
                "Select destination signal",
                "Confirm route parameters",
                "Monitor route status"
            }
        },
        {
            title = "Emergency Procedures",
            content = "Handle emergency situations safely.",
            steps = {
                "Identify the emergency type",
                "Follow emergency protocol",
                "Communicate with operators",
                "Reset affected signals"
            }
        }
    }
}

-- UI Elements
local tutorialUI = {
    mainPanel = nil,
    contentPanel = nil,
    navigationPanel = nil,
    helpButton = nil,
    currentTutorial = nil
}

function TrainSignalTutorial.Initialize()
    -- Create main tutorial panel
    local panel = Instance.new("Frame")
    panel.Name = "TutorialPanel"
    panel.Size = UDim2.new(1, -100, 1, -50)
    panel.Position = UDim2.new(0, 80, 0, 25)
    panel.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    panel.Visible = false
    
    -- Create content area
    local content = Instance.new("Frame")
    content.Name = "Content"
    content.Size = UDim2.new(0.7, 0, 1, 0)
    content.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    content.Parent = panel
    
    -- Create navigation area
    local nav = Instance.new("Frame")
    nav.Name = "Navigation"
    nav.Size = UDim2.new(0.3, 0, 1, 0)
    nav.Position = UDim2.new(0.7, 0, 0, 0)
    nav.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
    nav.Parent = panel
    
    -- Store references
    tutorialUI.mainPanel = panel
    tutorialUI.contentPanel = content
    tutorialUI.navigationPanel = nav
    
    -- Register with UI Manager
    UIManager.RegisterComponent("tutorial", panel)
    
    -- Initialize help button
    TrainSignalTutorial.InitializeHelpButton()
    
    -- Initialize tutorial sections
    TrainSignalTutorial.InitializeTutorialSections()
end

function TrainSignalTutorial.InitializeHelpButton()
    local button = Instance.new("ImageButton")
    button.Name = "HelpButton"
    button.Size = UDim2.new(0, 40, 0, 40)
    button.Position = UDim2.new(1, -50, 0, 10)
    button.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
    button.Image = "rbxassetid://help_icon" -- Replace with actual icon ID
    
    -- Add hover effect
    button.MouseEnter:Connect(function()
        button.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
    end)
    
    button.MouseLeave:Connect(function()
        button.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
    end)
    
    -- Connect click handler
    button.MouseButton1Click:Connect(function()
        TrainSignalTutorial.ToggleTutorial()
    end)
    
    tutorialUI.helpButton = button
    button.Parent = UIManager.GetComponent("main")
end

function TrainSignalTutorial.InitializeTutorialSections()
    local nav = tutorialUI.navigationPanel
    local yPos = 10
    
    -- Add sections
    for section, content in pairs(TUTORIAL_CONTENT) do
        local button = Instance.new("TextButton")
        button.Size = UDim2.new(1, -20, 0, 40)
        button.Position = UDim2.new(0, 10, 0, yPos)
        button.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
        button.Text = section:gsub("^%l", string.upper)
        button.TextColor3 = Color3.fromRGB(255, 255, 255)
        
        -- Add hover effect
        button.MouseEnter:Connect(function()
            button.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
        end)
        
        button.MouseLeave:Connect(function()
            button.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
        end)
        
        -- Connect click handler
        button.MouseButton1Click:Connect(function()
            TrainSignalTutorial.ShowTutorialSection(section)
        end)
        
        button.Parent = nav
        yPos = yPos + 50
    end
end

function TrainSignalTutorial.ShowTutorialSection(section)
    local content = tutorialUI.contentPanel
    local tutorials = TUTORIAL_CONTENT[section]
    
    -- Clear current content
    for _, child in ipairs(content:GetChildren()) do
        child:Destroy()
    end
    
    -- Create tutorial cards
    local yPos = 10
    for _, tutorial in ipairs(tutorials) do
        local card = TrainSignalTutorial.CreateTutorialCard(tutorial)
        card.Position = UDim2.new(0, 10, 0, yPos)
        card.Parent = content
        yPos = yPos + card.Size.Y.Offset + 10
    end
end

function TrainSignalTutorial.CreateTutorialCard(tutorial)
    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, -20, 0, 150)
    card.BackgroundColor3 = Color3.fromRGB(55, 55, 55)
    
    -- Add title
    local title = Instance.new("TextLabel")
    title.Text = tutorial.title
    title.Size = UDim2.new(1, -20, 0, 30)
    title.Position = UDim2.new(0, 10, 0, 10)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.TextSize = 18
    title.Parent = card
    
    -- Add content
    local description = Instance.new("TextLabel")
    description.Text = tutorial.content
    description.Size = UDim2.new(1, -20, 0, 40)
    description.Position = UDim2.new(0, 10, 0, 50)
    description.BackgroundTransparency = 1
    description.TextColor3 = Color3.fromRGB(200, 200, 200)
    description.TextWrapped = true
    description.Parent = card
    
    -- Add start button
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(0, 100, 0, 30)
    button.Position = UDim2.new(0, 10, 1, -40)
    button.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
    button.Text = "Start"
    button.TextColor3 = Color3.fromRGB(255, 255, 255)
    
    -- Connect click handler
    button.MouseButton1Click:Connect(function()
        TrainSignalTutorial.StartTutorial(tutorial)
    end)
    
    button.Parent = card
    
    return card
end

function TrainSignalTutorial.StartTutorial(tutorial)
    if tutorialUI.currentTutorial then
        tutorialUI.currentTutorial:Destroy()
    end
    
    -- Create tutorial overlay
    local overlay = Instance.new("Frame")
    overlay.Name = "TutorialOverlay"
    overlay.Size = UDim2.new(1, 0, 1, 0)
    overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    overlay.BackgroundTransparency = 0.5
    
    -- Create tutorial window
    local window = Instance.new("Frame")
    window.Size = UDim2.new(0, 400, 0, 300)
    window.Position = UDim2.new(0.5, -200, 0.5, -150)
    window.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    window.Parent = overlay
    
    -- Add tutorial content
    local title = Instance.new("TextLabel")
    title.Text = tutorial.title
    title.Size = UDim2.new(1, 0, 0, 40)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.fromRGB(255, 255, 255)
    title.TextSize = 20
    title.Parent = window
    
    -- Add steps
    local stepsContainer = Instance.new("Frame")
    stepsContainer.Size = UDim2.new(1, -40, 1, -100)
    stepsContainer.Position = UDim2.new(0, 20, 0, 60)
    stepsContainer.BackgroundTransparency = 1
    stepsContainer.Parent = window
    
    for i, step in ipairs(tutorial.steps) do
        local stepLabel = Instance.new("TextLabel")
        stepLabel.Text = i .. ". " .. step
        stepLabel.Size = UDim2.new(1, 0, 0, 30)
        stepLabel.Position = UDim2.new(0, 0, 0, (i-1) * 35)
        stepLabel.BackgroundTransparency = 1
        stepLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
        stepLabel.TextXAlignment = Enum.TextXAlignment.Left
        stepLabel.Parent = stepsContainer
    end
    
    -- Add close button
    local closeButton = Instance.new("TextButton")
    closeButton.Size = UDim2.new(0, 100, 0, 30)
    closeButton.Position = UDim2.new(0.5, -50, 1, -40)
    closeButton.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
    closeButton.Text = "Close"
    closeButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeButton.Parent = window
    
    -- Connect close handler
    closeButton.MouseButton1Click:Connect(function()
        overlay:Destroy()
        tutorialUI.currentTutorial = nil
    end)
    
    tutorialUI.currentTutorial = overlay
    overlay.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function TrainSignalTutorial.ToggleTutorial()
    local panel = tutorialUI.mainPanel
    panel.Visible = not panel.Visible
    
    -- Show initial section if opening
    if panel.Visible then
        TrainSignalTutorial.ShowTutorialSection("basics")
    end
end

-- Initialize the tutorial system when a player joins
Players.LocalPlayer.CharacterAdded:Connect(function()
    TrainSignalTutorial.Initialize()
    
    -- Show tutorial automatically for new players if enabled in settings
    if Settings.GetSetting("gameplay", "tutorialEnabled") then
        wait(1) -- Short delay to ensure everything is loaded
        TrainSignalTutorial.ToggleTutorial()
    end
end)

return TrainSignalTutorial