-- Train Signal Dispatch Panel (Client UI)
-- Press F8 to toggle
-- All 18 PKP PLK signals (S1-S13a) + Shunting (Sz) + Emergency

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Wait for RemoteEvents
local RE_Command = ReplicatedStorage:WaitForChild("TrainSignalCommand", 10)
local RE_GetList = ReplicatedStorage:WaitForChild("TrainSignalGetList", 10)
local RE_GetStatus = ReplicatedStorage:WaitForChild("TrainSignalGetStatus", 10)
local RE_StatusPush = ReplicatedStorage:WaitForChild("TrainSignalStatus", 10)

if not RE_Command then
	warn("[DispatchPanel] TrainSignalCommand RemoteEvent not found!")
	return
end

-- UI Configuration
local PANEL_WIDTH = 980
local PANEL_HEIGHT = 360
local BUTTON_WIDTH = 150
local BUTTON_HEIGHT = 45
local COLUMNS = 6

local COLORS = {
	BG = Color3.fromRGB(30, 30, 35),
	TITLE_BG = Color3.fromRGB(40, 45, 52),
	BUTTON_BG = Color3.fromRGB(60, 65, 75),
	TEXT = Color3.fromRGB(255, 255, 255),
	-- Signal colors
	RED = Color3.fromRGB(220, 50, 50),
	GREEN = Color3.fromRGB(50, 220, 50),
	YELLOW = Color3.fromRGB(220, 200, 50),
	ORANGE = Color3.fromRGB(220, 140, 50),
	CYAN = Color3.fromRGB(50, 200, 220),
	PURPLE = Color3.fromRGB(150, 80, 200),
	GRAY = Color3.fromRGB(140, 140, 140),
	WHITE = Color3.fromRGB(240, 240, 240)
}

-- State
local currentSemaphore = ""
local availableSemaphores = {}
local isPanelOpen = false

-- Create ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "DispatchPanel"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Main Frame
local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainPanel"
mainFrame.Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT)
mainFrame.Position = UDim2.new(0.5, -PANEL_WIDTH/2, 0.5, -PANEL_HEIGHT/2)
mainFrame.BackgroundColor3 = COLORS.BG
mainFrame.BorderSizePixel = 0
mainFrame.Visible = false
mainFrame.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 12)
mainCorner.Parent = mainFrame

-- Title Bar
local titleBar = Instance.new("Frame")
titleBar.Size = UDim2.new(1, 0, 0, 50)
titleBar.BackgroundColor3 = COLORS.TITLE_BG
titleBar.BorderSizePixel = 0
titleBar.Parent = mainFrame

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 12)
titleCorner.Parent = titleBar

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -120, 1, 0)
title.Position = UDim2.fromOffset(16, 0)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.Text = "🚦 PKP PLK DISPATCH PANEL"
title.TextColor3 = COLORS.TEXT
title.TextSize = 18
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = titleBar

-- Semaphore Selector
local selectorFrame = Instance.new("Frame")
selectorFrame.Size = UDim2.fromOffset(250, 32)
selectorFrame.Position = UDim2.new(1, -260, 0.5, -16)
selectorFrame.BackgroundColor3 = COLORS.BUTTON_BG
selectorFrame.BorderSizePixel = 0
selectorFrame.Parent = titleBar

local selectorCorner = Instance.new("UICorner")
selectorCorner.CornerRadius = UDim.new(0, 8)
selectorCorner.Parent = selectorFrame

local selectorBtn = Instance.new("TextButton")
selectorBtn.Size = UDim2.new(1, 0, 1, 0)
selectorBtn.BackgroundTransparency = 1
selectorBtn.Font = Enum.Font.Gotham
selectorBtn.Text = "Loading..."
selectorBtn.TextColor3 = COLORS.TEXT
selectorBtn.TextSize = 14
selectorBtn.Parent = selectorFrame

-- Close Button
local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(40, 40)
closeBtn.Position = UDim2.new(1, -50, 0, 5)
closeBtn.BackgroundColor3 = COLORS.RED
closeBtn.BorderSizePixel = 0
closeBtn.Font = Enum.Font.GothamBold
closeBtn.Text = "×"
closeBtn.TextColor3 = COLORS.TEXT
closeBtn.TextSize = 24
closeBtn.Parent = titleBar

local closeBtnCorner = Instance.new("UICorner")
closeBtnCorner.CornerRadius = UDim.new(0, 8)
closeBtnCorner.Parent = closeBtn

-- Button Container
local buttonContainer = Instance.new("Frame")
buttonContainer.Size = UDim2.new(1, -24, 1, -80)
buttonContainer.Position = UDim2.fromOffset(12, 60)
buttonContainer.BackgroundTransparency = 1
buttonContainer.Parent = mainFrame

local gridLayout = Instance.new("UIGridLayout")
gridLayout.CellSize = UDim2.fromOffset(BUTTON_WIDTH, BUTTON_HEIGHT)
gridLayout.CellPadding = UDim2.fromOffset(8, 8)
gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
gridLayout.FillDirectionMaxCells = COLUMNS
gridLayout.Parent = buttonContainer

-- Helper: Create Signal Button
local function createButton(text, color, command, order)
	local btn = Instance.new("TextButton")
	btn.Name = command
	btn.BackgroundColor3 = color
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.Text = text
	btn.TextColor3 = COLORS.TEXT
	btn.TextSize = 14
	btn.LayoutOrder = order
	btn.Parent = buttonContainer
	
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn
	
	-- Click handler
	btn.MouseButton1Click:Connect(function()
		print("[DispatchPanel] Sending:", command, "to", currentSemaphore)
		RE_Command:FireServer(command, currentSemaphore)
		
		-- Visual feedback
		local original = btn.BackgroundColor3
		btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		task.wait(0.1)
		btn.BackgroundColor3 = original
	end)
	
	return btn
end

-- Create all signal buttons
-- Row 1
createButton("S1\nSTOP", COLORS.RED, "s1", 1)
createButton("S2\nVMAX", COLORS.GREEN, "s2", 2)
createButton("S3\nVmax→100", COLORS.GREEN, "s3", 3)
createButton("S4\nVmax→40/60", COLORS.YELLOW, "s4", 4)
createButton("S5\nVmax→Stop", COLORS.ORANGE, "s5", 5)
createButton("S6\n100→Vmax", COLORS.YELLOW, "s6", 6)

-- Row 2
createButton("S7\n100→100", COLORS.CYAN, "s7", 7)
createButton("S8\n100→40/60", COLORS.YELLOW, "s8", 8)
createButton("S9\n100→Stop", COLORS.YELLOW, "s9", 9)
createButton("S10\n40→Vmax", COLORS.GREEN, "s10", 10)
createButton("S10a\n60→Vmax", COLORS.GREEN, "s10a", 11)
createButton("S11\n40→100", COLORS.YELLOW, "s11", 12)

-- Row 3
createButton("S11a\n60→100", COLORS.YELLOW, "s11a", 13)
createButton("S12\n40→40/60", COLORS.CYAN, "s12", 14)
createButton("S12a\n60→40/60", COLORS.CYAN, "s12a", 15)
createButton("S13\n40→Stop", COLORS.YELLOW, "s13", 16)
createButton("S13a\n60→Stop", COLORS.YELLOW, "s13a", 17)
createButton("Sz\nSHUNT", COLORS.WHITE, "sz", 18)

-- Row 4 - Emergency (full width)
local emergencyBtn = Instance.new("TextButton")
emergencyBtn.Name = "Emergency"
emergencyBtn.Size = UDim2.fromOffset(BUTTON_WIDTH * 6 + 8 * 5, BUTTON_HEIGHT)
emergencyBtn.Position = UDim2.fromOffset(0, BUTTON_HEIGHT * 3 + 8 * 3 + 8)
emergencyBtn.BackgroundColor3 = Color3.fromRGB(180, 0, 0)
emergencyBtn.BorderSizePixel = 0
emergencyBtn.Font = Enum.Font.GothamBlack
emergencyBtn.Text = "⚠️ EMERGENCY STOP ALL ⚠️"
emergencyBtn.TextColor3 = COLORS.TEXT
emergencyBtn.TextSize = 18
emergencyBtn.Parent = buttonContainer

local emergencyCorner = Instance.new("UICorner")
emergencyCorner.CornerRadius = UDim.new(0, 8)
emergencyCorner.Parent = emergencyBtn

emergencyBtn.MouseButton1Click:Connect(function()
	print("[DispatchPanel] EMERGENCY command!")
	RE_Command:FireServer("emergency", currentSemaphore)
	
	emergencyBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	emergencyBtn.Text = "EMERGENCY ACTIVATED!"
	task.wait(0.5)
	emergencyBtn.BackgroundColor3 = Color3.fromRGB(180, 0, 0)
	emergencyBtn.Text = "⚠️ EMERGENCY STOP ALL ⚠️"
end)

-- Dropdown for semaphore selection
local dropdown = Instance.new("Frame")
dropdown.Name = "Dropdown"
dropdown.Size = UDim2.fromOffset(250, 200)
dropdown.BackgroundColor3 = COLORS.BUTTON_BG
dropdown.BorderSizePixel = 0
dropdown.Visible = false
dropdown.ZIndex = 1000
dropdown.Parent = screenGui

local dropdownCorner = Instance.new("UICorner")
dropdownCorner.CornerRadius = UDim.new(0, 8)
dropdownCorner.Parent = dropdown

local dropdownScroll = Instance.new("ScrollingFrame")
dropdownScroll.Size = UDim2.new(1, -8, 1, -8)
dropdownScroll.Position = UDim2.fromOffset(4, 4)
dropdownScroll.BackgroundTransparency = 1
dropdownScroll.BorderSizePixel = 0
dropdownScroll.ScrollBarThickness = 4
dropdownScroll.Parent = dropdown

local dropdownLayout = Instance.new("UIListLayout")
dropdownLayout.Padding = UDim.new(0, 4)
dropdownLayout.Parent = dropdownScroll

dropdownLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	dropdownScroll.CanvasSize = UDim2.fromOffset(0, dropdownLayout.AbsoluteContentSize.Y + 8)
end)

-- Toggle dropdown
local dropdownOpen = false

local function updateDropdownPosition()
	local absPos = selectorFrame.AbsolutePosition
	local absSize = selectorFrame.AbsoluteSize
	dropdown.Position = UDim2.fromOffset(absPos.X, absPos.Y + absSize.Y + 4)
end

local function toggleDropdown()
	dropdownOpen = not dropdownOpen
	dropdown.Visible = dropdownOpen
	if dropdownOpen then
		updateDropdownPosition()
	end
end

selectorBtn.MouseButton1Click:Connect(toggleDropdown)

-- Update dropdown list
local function updateDropdown()
	-- Clear existing
	for _, child in ipairs(dropdownScroll:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	
	-- Add semaphores
	for _, semName in ipairs(availableSemaphores) do
		local item = Instance.new("TextButton")
		item.Size = UDim2.new(1, -8, 0, 30)
		item.BackgroundColor3 = COLORS.TITLE_BG
		item.BorderSizePixel = 0
		item.Font = Enum.Font.Gotham
		item.Text = semName
		item.TextColor3 = COLORS.TEXT
		item.TextSize = 14
		item.Parent = dropdownScroll
		
		local itemCorner = Instance.new("UICorner")
		itemCorner.CornerRadius = UDim.new(0, 4)
		itemCorner.Parent = item
		
		item.MouseButton1Click:Connect(function()
			currentSemaphore = semName
			selectorBtn.Text = semName
			toggleDropdown()
			if RE_GetStatus then
				RE_GetStatus:FireServer(semName)
			end
		end)
	end
end

-- Toggle panel visibility
local function togglePanel()
	isPanelOpen = not isPanelOpen
	mainFrame.Visible = isPanelOpen
	if not isPanelOpen and dropdownOpen then
		dropdown.Visible = false
		dropdownOpen = false
	end
	print("[DispatchPanel]", isPanelOpen and "OPENED (F8)" or "CLOSED")
end

-- F8 keybind
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.F8 then
		togglePanel()
	end
end)

-- Close button
closeBtn.MouseButton1Click:Connect(togglePanel)

-- Load semaphores directly from workspace.Semaphores folder
local function loadSemaphores()
	availableSemaphores = {}
	
	local semaphoreFolder = workspace:FindFirstChild("Semaphores")
	if not semaphoreFolder then
		warn("[DispatchPanel] Semaphores folder not found in Workspace!")
		selectorBtn.Text = "No Semaphores folder"
		return
	end
	
	-- Get all semaphore names
	for _, semaphore in ipairs(semaphoreFolder:GetChildren()) do
		if semaphore:IsA("Model") or semaphore:IsA("Folder") then
			table.insert(availableSemaphores, semaphore.Name)
		end
	end
	
	-- Sort alphabetically
	table.sort(availableSemaphores)
	
	if #availableSemaphores > 0 then
		currentSemaphore = availableSemaphores[1]
		selectorBtn.Text = currentSemaphore
		updateDropdown()
		print("[DispatchPanel] Loaded", #availableSemaphores, "semaphores:", table.concat(availableSemaphores, ", "))
	else
		selectorBtn.Text = "No semaphores found"
		warn("[DispatchPanel] No semaphores in Semaphores folder!")
	end
end

-- Load on start
task.defer(loadSemaphores)

-- Status updates
if RE_StatusPush then
	RE_StatusPush.OnClientEvent:Connect(function(semName, state)
		if semName == currentSemaphore then
			print("[DispatchPanel] Status update:", semName, "→", state)
		end
	end)
end

print("[DispatchPanel] ✓ Loaded!")
print("[DispatchPanel] Press F8 to open")
print("[DispatchPanel] 19 signals: S1-S13a, Sz, Emergency")
print("[DispatchPanel] GROUP rank 240+ has full access (no XP rank required)")
