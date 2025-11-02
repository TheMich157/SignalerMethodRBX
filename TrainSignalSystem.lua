--[[
    Train Signal System Core Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> TrainSignalSystem (ModuleScript)
    
    This is the core module that handles all signal operations.
    Must be placed in ServerScriptService as it contains sensitive server-side logic.
    Commands: !vmax, !stop, !yellow, !doubleyellow, !greenyellow
]]

-- ============================================================================
-- SERVICES
-- ============================================================================

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")



-- ============================================================================
-- DEBUG SETTINGS
-- ============================================================================

local DEBUG_MODE = true  -- Set to false to disable debug messages

local function DebugPrint(message, ...)
	if DEBUG_MODE then
		local timestamp = os.date("%H:%M:%S")
		print(string.format("[%s] [Train Signal DEBUG] " .. message, timestamp, ...))
	end
end

local function DebugWarn(message, ...)
	if DEBUG_MODE then
		local timestamp = os.date("%H:%M:%S")
		warn(string.format("[%s] [Train Signal DEBUG] " .. message, timestamp, ...))
	end
end

DebugPrint("Script loaded and starting initialization...")

-- ==========================
-- Configuration (customize)
-- ==========================
local Config = {
	-- If Whitelist contains UserIds, only those players may use remote/UI commands.
	-- Empty table means no whitelist enforcement.
	Whitelist = {},

	-- Optional group restriction: if set, players must have at least RequiredGroupRank
	-- in the given GroupId to be allowed. Set GroupId = nil to disable.
	RequiredGroupId = nil,
	RequiredGroupRank = 0,

	-- Cooldown (seconds) per-player between commands
	CooldownSeconds = 2,

	-- Use PointLight children for glow (optional). (Disabled — neon material is used by default.)
	UsePointLights = false, -- kept for backward-compat but PointLight handling disabled below

	-- RemoteEvent names (kept consistent for clients)
	RemoteNames = {
		Command = "TrainSignalCommand",
		GetList = "TrainSignalGetList",
		GetStatus = "TrainSignalGetStatus",
		ChatMessage = "TrainSignalChatMessage",
	}
}

-- Per-player last command timestamp for cooldown
local lastCommandAt = {}

-- Per-player lock expiration timestamps (userId -> unlockTick)
local playerLocks = {}

local function IsPlayerLockedById(userId)
	if not userId then return false end
	local exp = playerLocks[userId]
	if not exp then return false end
	if tick() >= exp then
		playerLocks[userId] = nil
		return false
	end
	return true, exp - tick()
end

local function NotifyLockUpdate(userId, locked, remaining)
	-- Fire the TrainSignalLockUpdate RemoteEvent to the specific player(s)
	local ev = ReplicatedStorage:FindFirstChild("TrainSignalLockUpdate")
	if not ev then return end
	for _, pl in pairs(Players:GetPlayers()) do
		if pl.UserId == userId then
			ev:FireClient(pl, locked, remaining)
		end
	end
end

-- Permission check helper
-- Get TrainSignalAdmin module
local TrainSignalAdmin = require(script.Parent.TrainSignalAdminFunctions)

local function HasPermission(player)
    if not player or not player:IsA("Player") then
        return false, "Invalid player"
    end

    -- Admin override
    if TrainSignalAdmin.IsAdmin(player) then
        return true
    end

    -- Whitelist check (if provided)
    if Config.Whitelist and #Config.Whitelist > 0 then
        for _, id in ipairs(Config.Whitelist) do
            if player.UserId == id then
                return true
            end
        end
        return false, "You are not whitelisted to control signals"
    end

    -- Group check (if configured)
    if Config.RequiredGroupId then
        local rank = player:GetRankInGroup(Config.RequiredGroupId)
        if rank < Config.RequiredGroupRank then
            return false, "Insufficient group rank to control signals"
        end
    end

    -- Check player rank
    local playerRank = TrainSignalAdmin.GetPlayerRank(player)
    if playerRank < 2 then -- Operator level required
        return false, "You need to be at least an Operator to control signals"
    end

    -- Check certification
    if not player.TrainSignalData then
        TrainSignalAdmin.LoadPlayerData(player)
    end
    
    if not player.TrainSignalData.certifications.basic then
        return false, "You need basic certification to control signals"
    end

    -- Default: allow if all checks pass
    return true
end

-- Ensure RemoteEvents exist in ReplicatedStorage (idempotent)
local function EnsureRemoteEvents()
	local names = Config.RemoteNames
	local function ensure(name)
		local ev = ReplicatedStorage:FindFirstChild(name)
		if not ev then
			ev = Instance.new("RemoteEvent")
			ev.Name = name
			ev.Parent = ReplicatedStorage
			DebugPrint("Created RemoteEvent '%s' in ReplicatedStorage", name)
		else
			DebugPrint("RemoteEvent '%s' already exists", name)
		end
		return ev
	end

	ensure(names.Command)
	ensure(names.GetList)
	ensure(names.GetStatus)
	ensure(names.ChatMessage)
	-- Lock update remote to inform clients when their controls are locked/unlocked
	ensure("TrainSignalLockUpdate")
end

-- ============================================================================
-- SEMAPHORE CLASS
-- ============================================================================

local Semaphore = {}
Semaphore.__index = Semaphore

-- Color constants
local GREEN = Color3.fromRGB(0, 255, 0)
local YELLOW = Color3.fromRGB(255, 255, 0)
local RED = Color3.fromRGB(255, 0, 0)
	local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(0, 0, 0)  -- Off

-- Create a new Semaphore instance
function Semaphore.new(name, light1, light2, light3, light4, light5)
	local self = setmetatable({}, Semaphore)
	
	self.Name = name or "Semaphore1"
	self.Light1 = light1  -- Top light (Green when set)
	self.Light2 = light2  -- Second light (Yellow)
	self.Light3 = light3  -- Third light (Red - main stop signal)
	self.Light4 = light4  -- Fourth light (Yellow)
    self.Light5 = light5  -- Optional shunting/blink light
	self.CurrentState = "STOP"  -- Track current state
    self._blinking = false
	
	return self
end

-- Set a light part to a specific color
local function SetLightColor(light, color, semaphoreName, lightNumber)
	if not light then
		DebugWarn("SetLightColor: Light is nil")
		return false
	end
	
	if not light:IsA("BasePart") then
		DebugWarn("SetLightColor: Light '%s' is not a BasePart (type: %s)", light.Name, light.ClassName)
		return false
	end
	
	-- Safety: Ensure part is anchored to prevent movement
	if not light.Anchored then
		DebugWarn("Light '%s' is not anchored! Anchoring to prevent movement.", light.Name)
		light.Anchored = true
	end
	
	-- Set part color and material
	local colorName = "UNKNOWN"
	if color == RED then
		colorName = "RED"
	elseif color == GREEN then
		colorName = "GREEN"
	elseif color == YELLOW then
		colorName = "YELLOW"
	elseif color == BLACK then
		colorName = "BLACK (OFF)"
	end
	
	light.Color = color
	
	if color == BLACK then
		-- When off, make it dark/plastic
		light.Material = Enum.Material.Plastic
		light.Transparency = 0.5  -- Semi-transparent when off
	else
		-- When on, make it bright/neon
		light.Material = Enum.Material.Neon
		light.Transparency = 0  -- Fully visible when on
	end

	-- PointLight support intentionally disabled: neon material provides glow.
	
	DebugPrint("Set light '%s' (Light%d) to %s on semaphore '%s'", light.Name, lightNumber or 0, colorName, semaphoreName or "unknown")
	return true
end

-- Turn off all lights
function Semaphore:TurnOffAllLights()
	DebugPrint("Turning off all lights for semaphore '%s'", self.Name)
	SetLightColor(self.Light1, BLACK, self.Name, 1)
	SetLightColor(self.Light2, BLACK, self.Name, 2)
	SetLightColor(self.Light3, BLACK, self.Name, 3)
	SetLightColor(self.Light4, BLACK, self.Name, 4)
	-- Stop any blinking on Light5
	if self._blinking then
		self._blinking = false
		if self.Light5 then
			SetLightColor(self.Light5, BLACK, self.Name, 5)
		end
	end
end

-- Command functions

-- !stop - Red at Light3
function Semaphore:SetStop()
	DebugPrint("Executing SetStop on semaphore '%s'", self.Name)
	self:TurnOffAllLights()
	SetLightColor(self.Light3, RED, self.Name, 3)
	self.CurrentState = "STOP"
	DebugPrint("Semaphore '%s' set to STOP (red)", self.Name)
end

-- !vmax - Green at Light1
function Semaphore:SetVmax()
	DebugPrint("Executing SetVmax on semaphore '%s'", self.Name)
	self:TurnOffAllLights()
	SetLightColor(self.Light1, GREEN, self.Name, 1)
	SetLightColor(self.Light3, BLACK, self.Name, 3)  -- Red light must be black when not in stop
	self.CurrentState = "VMAX"
	DebugPrint("Semaphore '%s' set to VMAX (green)", self.Name)
end

-- !yellow - Yellow at Light2 only
function Semaphore:SetYellow()
	DebugPrint("Executing SetYellow on semaphore '%s'", self.Name)
	self:TurnOffAllLights()
	SetLightColor(self.Light2, YELLOW, self.Name, 2)
	SetLightColor(self.Light3, BLACK, self.Name, 3)  -- Red light must be black
	self.CurrentState = "YELLOW"
	DebugPrint("Semaphore '%s' set to YELLOW", self.Name)
end

-- !doubleyellow - Yellow at Light2 and Light4
function Semaphore:SetDoubleYellow()
	DebugPrint("Executing SetDoubleYellow on semaphore '%s'", self.Name)
	self:TurnOffAllLights()
	SetLightColor(self.Light2, YELLOW, self.Name, 2)
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	SetLightColor(self.Light3, BLACK, self.Name, 3)  -- Red light must be black
	self.CurrentState = "DOUBLE YELLOW"
	DebugPrint("Semaphore '%s' set to DOUBLE YELLOW", self.Name)
end

-- !greenyellow - Green at Light1, Yellow at Light4
function Semaphore:SetGreenYellow()
	DebugPrint("Executing SetGreenYellow on semaphore '%s'", self.Name)
	self:TurnOffAllLights()
	SetLightColor(self.Light1, GREEN, self.Name, 1)
	SetLightColor(self.Light4, YELLOW, self.Name, 4)
	SetLightColor(self.Light3, BLACK, self.Name, 3)  -- Red light must be black
	self.CurrentState = "GREEN+YELLOW"
	DebugPrint("Semaphore '%s' set to GREEN+YELLOW", self.Name)
end

-- !shunt - Light3 red + Light5 blinking white (if Light5 exists)
function Semaphore:SetShunt()
	DebugPrint("Executing SetShunt on semaphore '%s'", self.Name)
	self:TurnOffAllLights()
	SetLightColor(self.Light3, RED, self.Name, 3)
	self.CurrentState = "SHUNT"

	if self.Light5 then
		-- Start blinking coroutine
		self._blinking = true
		spawn(function()
			while self._blinking do
				-- On
				SetLightColor(self.Light5, WHITE, self.Name, 5)
				wait(0.5)
				if not self._blinking then break end
				-- Off
				SetLightColor(self.Light5, BLACK, self.Name, 5)
				wait(0.5)
			end
			-- Ensure off when stopping
			if self.Light5 then
				SetLightColor(self.Light5, BLACK, self.Name, 5)
			end
		end)
	else
		DebugWarn("SetShunt: Light5 not found on semaphore '%s' — shunt light unavailable", self.Name)
	end
	DebugPrint("Semaphore '%s' set to SHUNT (red + blinking shunt)", self.Name)
end

-- ============================================================================
-- COMMAND HANDLER
-- ============================================================================

-- Command registry with descriptions and aliases
local commandMap = {
	["stop"] = {
		method = "SetStop",
		description = "Set signal to STOP (red light)",
		aliases = {"s", "halt"}
	},
	["vmax"] = {
		method = "SetVmax",
		description = "Set signal to VMAX (green light - maximum speed)",
		aliases = {"go", "green", "clear"}
	},
	["yellow"] = {
		method = "SetYellow",
		description = "Set signal to YELLOW (single yellow light)",
		aliases = {"y"}
	},
	["doubleyellow"] = {
		method = "SetDoubleYellow",
		description = "Set signal to DOUBLE YELLOW (two yellow lights)",
		aliases = {"dy", "yy"}
	},
	["greenyellow"] = {
		method = "SetGreenYellow",
		description = "Set signal to GREEN+YELLOW (green and yellow light)",
		aliases = {"gy"}
	},
	["help"] = {
		method = "ShowHelp",
		description = "Show available commands",
		aliases = {"h", "?"}
	},
	["list"] = {
		method = "ListSemaphores",
		description = "List all available semaphores",
		aliases = {"ls", "semaphores"}
	}
	,["shunt"] = {
		method = "SetShunt",
		description = "Set signal to SHUNT (red + blinking shunt light)",
		aliases = {"sht"}
	}
}

-- Store all semaphores
local semaphores = {}

-- Build reverse alias map for faster lookup
local aliasMap = {}
for cmd, data in pairs(commandMap) do
	aliasMap[cmd] = cmd
	for _, alias in ipairs(data.aliases or {}) do
		aliasMap[alias] = cmd
	end
end

local commandCount = 0
local aliasCount = 0
for _ in pairs(commandMap) do commandCount = commandCount + 1 end
for _ in pairs(aliasMap) do aliasCount = aliasCount + 1 end

DebugPrint("Command map initialized with %d commands and %d total aliases", 
	commandCount, aliasCount)

-- Initialize semaphores
function InitializeSemaphores()
	DebugPrint("Starting semaphore initialization...")
	DebugPrint("Searching for semaphores in workspace.Semaphores folder...")
	
	-- Look for Semaphores folder
	local semaphoresFolder = workspace:FindFirstChild("Semaphores")
	if not semaphoresFolder then
		warn("[Train Signal] ✗ Semaphores folder not found in workspace!")
		warn("[Train Signal] Create a folder named 'Semaphores' in workspace and place your semaphore models inside it.")
		DebugWarn("Semaphores folder missing - cannot initialize signals")
		return
	end
	
	DebugPrint("Found Semaphores folder in workspace")
	
	-- Find all semaphore models in the Semaphores folder
	local semaphoreCount = 0
	for _, child in pairs(semaphoresFolder:GetChildren()) do
		-- Look for models that might be semaphores (Model or Folder with Light1-Light4)
		if child:IsA("Model") or child:IsA("Folder") then
			local semName = child.Name
			DebugPrint("Checking potential semaphore: '%s'", semName)
			
			local light1 = child:FindFirstChild("Light1")
			local light2 = child:FindFirstChild("Light2")
			local light3 = child:FindFirstChild("Light3")
			local light4 = child:FindFirstChild("Light4")
			local light5 = child:FindFirstChild("Light5") -- optional shunt light
			
			DebugPrint("Light search results for '%s' - Light1: %s, Light2: %s, Light3: %s, Light4: %s",
				semName,
				light1 and light1.Name or "NOT FOUND",
				light2 and light2.Name or "NOT FOUND",
				light3 and light3.Name or "NOT FOUND",
				light4 and light4.Name or "NOT FOUND")
		
			if light1 and light2 and light3 and light4 then
				-- Verify all lights are BaseParts
				local allValid = true
				for i, light in ipairs({light1, light2, light3, light4}) do
					if not light:IsA("BasePart") then
						DebugWarn("Light%d ('%s') is not a BasePart (type: %s) in '%s'", i, light.Name, light.ClassName, semName)
						allValid = false
					end
				end
				
				if allValid then
					-- Safety: Ensure all lights are anchored to prevent movement
					local unanchoredLights = {}
					for i, light in ipairs({light1, light2, light3, light4}) do
						if not light.Anchored then
							light.Anchored = true
							table.insert(unanchoredLights, light.Name)
							DebugPrint("Anchored light '%s' (Light%d) to prevent movement in '%s'", light.Name, i, semName)
						end
					end
					
					if #unanchoredLights > 0 then
						warn(string.format("[Train Signal] ⚠ Some lights were unanchored in '%s' and have been anchored: %s", semName, table.concat(unanchoredLights, ", ")))
					end
					
					-- Register semaphore by its folder/model name
					semaphores[semName] = Semaphore.new(semName, light1, light2, light3, light4, light5)
					
					-- Register first semaphore as default if none exists
					if not semaphores["default"] then
						semaphores["default"] = semaphores[semName]
						DebugPrint("Registered '%s' as default semaphore", semName)
					end
					
					-- If it's "Semaphore1", also register as lowercase for compatibility
					if semName == "Semaphore1" or semName == "semaphore1" then
						semaphores["semaphore1"] = semaphores[semName]
					end
					
					DebugPrint("Semaphore created successfully. Initializing to STOP state...")
					semaphores[semName]:SetStop()  -- Initialize to red (stop) by default
					print(string.format("[Train Signal] ✓ %s initialized successfully (default: STOP)", semName))
					DebugPrint("%s fully initialized and ready", semName)
					semaphoreCount = semaphoreCount + 1
				else
					warn(string.format("[Train Signal] ✗ '%s' found but one or more lights are not BaseParts", semName))
				end
			else
				DebugPrint("'%s' does not have all required lights (Light1-Light4)", semName)
			end
		end
	end
	
	if semaphoreCount == 0 then
		warn("[Train Signal] ✗ No valid semaphores found in Semaphores folder!")
		warn("[Train Signal] Expected structure: workspace.Semaphores.Semaphore1 (with Light1, Light2, Light3, Light4)")
	else
		DebugPrint("Successfully initialized %d semaphore(s)", semaphoreCount)
	end
	
	-- All semaphores are now automatically discovered from the Semaphores folder
	-- To add more semaphores, just add more models/folders to workspace.Semaphores
	-- Each should contain Light1, Light2, Light3, Light4 as BaseParts
end


-- Send message to player via chat or output
local function SendMessage(player, message, color)
	if not player or not player:IsA("Player") then
		print(message)
		return
	end
	
	-- Send to chat using RemoteEvent (since SetCore only works in LocalScript)
	local chatRemote = ReplicatedStorage:FindFirstChild("TrainSignalChatMessage")
	
	if not chatRemote then
		-- Create RemoteEvent for chat messages
		chatRemote = Instance.new("RemoteEvent")
		chatRemote.Name = "TrainSignalChatMessage"
		chatRemote.Parent = ReplicatedStorage
		DebugPrint("Created TrainSignalChatMessage RemoteEvent")
	end
	
	-- Fire to client (which will display in chat via LocalScript)
	chatRemote:FireClient(player, message, color or Color3.fromRGB(100, 200, 255))
	
	-- Also print for Output window
	print("[Train Signal → " .. player.Name .. "] " .. message)
end

-- Send multiple lines to chat (for help/list commands)
local function SendChatLines(player, lines, color)
	if not player or not player:IsA("Player") then
		for _, line in ipairs(lines) do
			print(line)
		end
		return
	end
	
	-- Send each line as a separate chat message
	for _, line in ipairs(lines) do
		if line and line ~= "" then
			SendMessage(player, line, color)
		end
	end
end

-- Show help message
local function ShowHelp(player)
	local helpLines = {
		"═══════════════════════════════════════",
		"[Train Signal Help]",
		"═══════════════════════════════════════",
		"Available commands:",
		"  !stop / !s          - Set signal to STOP (red)",
		"  !vmax / !go / !green - Set signal to VMAX (green)",
		"  !yellow / !y         - Set signal to YELLOW",
		"  !doubleyellow / !dy  - Set signal to DOUBLE YELLOW",
		"  !greenyellow / !gy   - Set signal to GREEN+YELLOW",
		"  !list / !ls          - List all semaphores",
		"  !help / !h           - Show this help",
		"",
		"Usage: !command [semaphore_name]",
		"Examples:",
		"  !vmax                  - Set default signal to VMAX",
		"  !vmax Semaphore1       - Set Semaphore1 to VMAX",
		"  !stop Semaphore1       - Set Semaphore1 to STOP",
		"  !yellow Semaphore1     - Set Semaphore1 to YELLOW"
	}
	
	-- List available semaphores (show unique ones only)
	local uniqueNames = {}
	local seen = {}
	for name, sem in pairs(semaphores) do
		-- Use sem.Name as the unique identifier to avoid duplicates
		if not seen[sem.Name] then
			seen[sem.Name] = true
			-- Prefer the exact name match as primary
			local displayName = name
			if name ~= sem.Name and semaphores[sem.Name] then
				displayName = sem.Name
			end
			table.insert(uniqueNames, displayName)
		end
	end
	table.sort(uniqueNames)
	if #uniqueNames > 0 then
		table.insert(helpLines, "Available semaphores: " .. table.concat(uniqueNames, ", "))
	end
	table.insert(helpLines, "═══════════════════════════════════════")
	
	-- Print to Output
	print("\n" .. table.concat(helpLines, "\n") .. "\n")
	
	-- Send to chat
	SendChatLines(player, helpLines, Color3.fromRGB(100, 200, 255))
end

-- List all semaphores
local function ListSemaphores(player)
	-- Get unique semaphores (by their actual Name, not registration keys)
	local uniqueSemaphores = {}
	local registrationKeys = {}
	
	for key, sem in pairs(semaphores) do
		-- Use sem.Name as the unique identifier
		if not uniqueSemaphores[sem.Name] then
			uniqueSemaphores[sem.Name] = {}
			registrationKeys[sem.Name] = {}
		end
		-- Store all registration keys for this semaphore
		table.insert(registrationKeys[sem.Name], key)
	end
	
	-- Build display list
	local semDisplayList = {}
	for semName, keys in pairs(registrationKeys) do
		-- Find the primary key (prefer exact name match, then alphabetical)
		local primaryKey = semName
		for _, key in ipairs(keys) do
			if key == semName then
				primaryKey = key
				break
			end
		end
		-- If multiple keys, show primary and indicate aliases
		if #keys > 1 then
			local aliasText = ""
			local aliases = {}
			for _, key in ipairs(keys) do
				if key ~= primaryKey then
					table.insert(aliases, key)
				end
			end
			if #aliases > 0 then
				aliasText = " (aliases: " .. table.concat(aliases, ", ") .. ")"
			end
			table.insert(semDisplayList, primaryKey .. aliasText)
		else
			table.insert(semDisplayList, primaryKey)
		end
	end
	
	-- Sort alphabetically
	table.sort(semDisplayList)
	
	if #semDisplayList == 0 then
		local msg = "[Train Signal] No semaphores found."
		SendMessage(player, msg)
		print(msg)
	else
		local listLines = {
			"═══════════════════════════════════════",
			"[Train Signal] Available Semaphores:",
			table.concat(semDisplayList, ", "),
			"═══════════════════════════════════════"
		}
		
		-- Print to Output
		local outputMsg = "[Train Signal] Available semaphores: " .. table.concat(semDisplayList, ", ")
		print(outputMsg)
		
		-- Send to chat
		SendChatLines(player, listLines, Color3.fromRGB(150, 255, 150))
		
		DebugPrint("List command executed - showing %d unique semaphore(s)", #semDisplayList)
	end
end

-- Parse command from message
local function ParseCommand(message, playerName)
	DebugPrint("Parsing command from player '%s': '%s'", playerName or "unknown", message)
	
	message = message:gsub("%s+", " "):match("^%s*(.-)%s*$")  -- Trim whitespace
	local originalMessage = message  -- Keep original for semaphore name matching
	local lowerMessage = string.lower(message)
	
	-- Require commands to start with '!' in chat to avoid accidental triggers
	if not lowerMessage:match("^!") then
		DebugPrint("Chat message does not start with '!' - ignoring: %s", message)
		return nil, nil
	end

	local cmdText = lowerMessage:sub(2)  -- remove leading '!'
	DebugPrint("Command has ! prefix")
	
	-- Split command and arguments (using ORIGINAL message to preserve case for semaphore name)
	local originalCmdText = originalMessage:match("^!") and originalMessage:sub(2) or originalMessage
	local originalParts = {}
	for part in originalCmdText:gmatch("%S+") do
		table.insert(originalParts, part)
	end
	
	-- Split lowercase for command matching
	local parts = {}
	for part in cmdText:gmatch("%S+") do
		table.insert(parts, part)
	end
	
	if #parts == 0 then
		DebugPrint("No command parts found")
		return nil, nil
	end
	
	local command = parts[1]  -- Command (lowercase)
	local semaphoreName = nil
	
	DebugPrint("Command parsed: '%s' with %d parts", command, #parts)
	
	-- Check if second part is a semaphore name (use ORIGINAL case)
	if #parts > 1 and #originalParts > 1 then
		local requestedName = originalParts[2]  -- Use original case!
		
		-- Try exact match first (case-sensitive)
		if semaphores[requestedName] then
			semaphoreName = requestedName
			DebugPrint("Semaphore name specified (exact match): '%s'", semaphoreName)
		-- Try case-insensitive match
		else
			-- Check all registered semaphore names (case-insensitive)
			for registeredName, _ in pairs(semaphores) do
				if string.lower(registeredName) == string.lower(requestedName) then
					semaphoreName = registeredName  -- Use the registered name (correct case)
					DebugPrint("Semaphore name found (case-insensitive): '%s' -> '%s'", requestedName, semaphoreName)
					break
				end
			end
			
			if not semaphoreName then
				DebugPrint("Second part '%s' is not a valid semaphore name", requestedName)
			end
		end
	end
	
	return command, semaphoreName
end

-- Process command from chat
local function ProcessCommand(command, semaphoreName, player)
	command = string.lower(command or "")
	local playerName = player and player.Name or "unknown"
	
	DebugPrint("Processing command '%s' for semaphore '%s' by player '%s'", 
		command, semaphoreName or "default", playerName)

	-- Permission check + cooldown
	if player then
		local okPerm, permReason = HasPermission(player)
		if not okPerm then
			DebugWarn("Permission denied for player '%s': %s", playerName, permReason)
			return false, permReason
		end

		local last = lastCommandAt[player.UserId] or 0
		local elapsed = tick() - last
		if elapsed < Config.CooldownSeconds then
			local waitSec = math.ceil(Config.CooldownSeconds - elapsed)
			return false, "You're sending commands too quickly. Please wait " .. tostring(waitSec) .. "s"
		end
		-- Check if player is locked
		local locked, remaining = IsPlayerLockedById(player.UserId)
		if locked then
			return false, "Controls locked for " .. tostring(math.ceil(remaining)) .. "s"
		end
		lastCommandAt[player.UserId] = tick()
	end
	
	-- Resolve alias
	local resolvedCmd = aliasMap[command]
	if not resolvedCmd then
		DebugWarn("Unknown command '%s' from player '%s'", command, playerName)
		return false, "Unknown command: !" .. command .. ". Type !help for available commands."
	end
	
	DebugPrint("Command '%s' resolved to '%s'", command, resolvedCmd)
	
	local cmdData = commandMap[resolvedCmd]
	if not cmdData then
		DebugWarn("Command data not found for '%s'", resolvedCmd)
		return false, "Command data not found: " .. resolvedCmd
	end
	
	-- Handle special commands that don't need semaphore
	if resolvedCmd == "help" then
		DebugPrint("Showing help to player '%s'", playerName)
		ShowHelp(player)
		return true, "Help displayed"
	elseif resolvedCmd == "list" then
		DebugPrint("Listing semaphores for player '%s'", playerName)
		ListSemaphores(player)
		return true, "Semaphores listed"
	end
	
	-- Get semaphore (default to "Semaphore1" if not specified)
	local semName = semaphoreName or "Semaphore1"
	local sem = semaphores[semName]
	
	-- Try case-insensitive lookup if exact match failed
	if not sem and semaphoreName then
		-- Check all registered semaphore names (case-insensitive)
		for registeredName, registeredSem in pairs(semaphores) do
			if string.lower(registeredName) == string.lower(semaphoreName) then
				sem = registeredSem
				semName = registeredName  -- Use the registered name (correct case)
				DebugPrint("Found semaphore via case-insensitive match: '%s' -> '%s'", semaphoreName, semName)
				break
			end
		end
	end
	
	-- Try lowercase if still not found (for backward compatibility)
	if not sem and semaphoreName then
		sem = semaphores[string.lower(semaphoreName)]
		if sem then 
			semName = string.lower(semaphoreName)
			DebugPrint("Found semaphore via lowercase match: '%s'", semName)
		end
	end
	
	-- Final fallback: try default semaphore
	if not sem then
		if semaphoreName == "default" or not semaphoreName then
			sem = semaphores["default"]
			if sem then
				semName = sem.Name
				DebugPrint("Using default semaphore: '%s'", semName)
			else
				-- Last resort: try Semaphore1
				semName = "Semaphore1"
				sem = semaphores[semName]
				DebugPrint("Trying fallback to Semaphore1")
			end
		end
	end
	if not sem then
		local availableSems = {}
		for name, _ in pairs(semaphores) do
			table.insert(availableSems, name)
		end
		DebugWarn("Semaphore '%s' not found. Available semaphores: %s", 
			semName, table.concat(availableSems, ", "))
		return false, "Semaphore '" .. semName .. "' not found. Use !list to see available semaphores."
	end
	
	DebugPrint("Found semaphore '%s' (%s)", semName, sem.Name)
	
	-- Execute command
	local methodName = cmdData.method
	if sem[methodName] then
		DebugPrint("Executing method '%s' on semaphore '%s'", methodName, sem.Name)
		local success, err = pcall(function()
			sem[methodName](sem)
		end)
		
		if success then
			DebugPrint("Command executed successfully")
            
            -- Award XP for successful operation if player provided
            if player then
                -- Record operation and award XP
                if resolvedCmd == "shunt" then
                    TrainSignalAdmin.RecordSignalOperation(player, "shunting")
                elseif resolvedCmd == "stop" then
                    TrainSignalAdmin.RecordSignalOperation(player, "emergency")
                else
                    TrainSignalAdmin.RecordSignalOperation(player, "standard")
                    
                    -- Check for perfect timing bonus (can be expanded based on context)
                    if resolvedCmd == "vmax" or resolvedCmd == "yellow" then
                        -- Add timing logic here if needed
                        -- TrainSignalAdmin.AwardXP(player, TrainSignalAdmin.XP_REWARDS.PERFECT_TIMING, "perfect timing")
                    end
                end
            end
            
			return true, "Signal '" .. sem.Name .. "' set to " .. resolvedCmd:upper()
		else
			DebugWarn("Error executing command: %s", tostring(err))
			return false, "Error executing command: " .. tostring(err)
		end
	else
		DebugWarn("Method '%s' not found on semaphore '%s'", methodName, sem.Name)
		return false, "Method not found: " .. methodName
	end
end

-- Chat command handler
Players.PlayerAdded:Connect(function(player)
	DebugPrint("Player '%s' joined - setting up chat handler", player.Name)
	
	player.Chatted:Connect(function(message)
		DebugPrint("Player '%s' sent chat message: '%s'", player.Name, message)
		
		-- Parse command
		local command, semaphoreName = ParseCommand(message, player.Name)
		
		if command then
			DebugPrint("Valid command detected from '%s'", player.Name)
			-- If no semaphore specified, default to "Semaphore1"
			local targetSemaphore = semaphoreName or "Semaphore1"
			-- Process command
			local success, result = ProcessCommand(command, targetSemaphore, player)
			
			-- Send feedback to player
			if success then
				DebugPrint("Command successful for player '%s': %s", player.Name, result or "no message")
				-- Success feedback
				if result and result ~= "Help displayed" and result ~= "Semaphores listed" then
					SendMessage(player, "[Train Signal] " .. result, Color3.fromRGB(150, 255, 150))
				end
			else
				DebugWarn("Command failed for player '%s': %s", player.Name, result or "unknown error")
				-- Error feedback
				SendMessage(player, "[Train Signal] Error: " .. (result or "Unknown error"), Color3.fromRGB(255, 150, 150))
			end
		else
			DebugPrint("No valid command detected in message from '%s'", player.Name)
		end
	end)
end)

-- Handle players already in game
DebugPrint("Setting up chat handlers for players already in game (%d players)", #Players:GetPlayers())
for _, player in pairs(Players:GetPlayers()) do
	DebugPrint("Setting up chat handler for existing player '%s'", player.Name)
	player.Chatted:Connect(function(message)
		DebugPrint("Player '%s' sent chat message: '%s'", player.Name, message)
		
		local command, semaphoreName = ParseCommand(message, player.Name)
		if command then
			DebugPrint("Valid command detected from '%s'", player.Name)
			-- If no semaphore specified, default to "Semaphore1"
			local targetSemaphore = semaphoreName or "Semaphore1"
			local success, result = ProcessCommand(command, targetSemaphore, player)
			if success then
				DebugPrint("Command successful for player '%s': %s", player.Name, result or "no message")
				if result and result ~= "Help displayed" and result ~= "Semaphores listed" then
					SendMessage(player, "[Train Signal] " .. result, Color3.fromRGB(150, 255, 150))
				end
			else
				DebugWarn("Command failed for player '%s': %s", player.Name, result or "unknown error")
				SendMessage(player, "[Train Signal] Error: " .. (result or "Unknown error"), Color3.fromRGB(255, 150, 150))
			end
		end
	end)
end

-- Initialize function (called automatically or can be called manually)
local function InitializeSystem()
	DebugPrint("Waiting 1 second for workspace to fully load...")
	wait(1)  -- Wait for workspace to load
	DebugPrint("Starting semaphore initialization...")

	-- Ensure RemoteEvents exist for clients and remote handlers
	EnsureRemoteEvents()

	-- Initialize semaphores after remotes are ready
	InitializeSemaphores()

	-- Summary
	local semaphoreCount = 0
	for _ in pairs(semaphores) do
		semaphoreCount = semaphoreCount + 1
	end

	print(string.rep("=", 60))
	print("[Train Signal System] Initialization Complete")
	print(string.rep("=", 60))
	print("  Semaphores loaded: " .. semaphoreCount)
	local cmdCount = 0
	for _ in pairs(commandMap) do cmdCount = cmdCount + 1 end
	print("  Commands available: " .. cmdCount)
	print("  Debug mode: " .. (DEBUG_MODE and "ON" or "OFF"))
	print(string.rep("=", 60))
	DebugPrint("System ready. Waiting for commands...")
end

-- Auto-initialize on require (ModuleScript)
InitializeSystem()

-- Return module table for requiring from other server scripts
local TrainSignalSystem = {}
TrainSignalSystem.ProcessCommand = ProcessCommand
TrainSignalSystem.AddSemaphore = function(name, light1, light2, light3, light4)
	semaphores[name] = Semaphore.new(name, light1, light2, light3, light4)
	semaphores[name]:SetStop()  -- Initialize to red (stop) by default
	print("Semaphore added: " .. name .. " (default: stop)")
end
TrainSignalSystem.GetSemaphore = function(name)
	return semaphores[name]
end
TrainSignalSystem.GetAllSemaphores = function()
	-- Return copy of semaphores table for external access
	local result = {}
	for key, sem in pairs(semaphores) do
		result[key] = sem
	end
	return result
end
TrainSignalSystem.GetSemaphoreList = function()
	-- Return unique semaphore names
	local uniqueNames = {}
	local seen = {}
	for name, sem in pairs(semaphores) do
		if not seen[sem.Name] then
			seen[sem.Name] = true
			-- Prefer exact name match as primary
			local displayName = name
			if name ~= sem.Name and semaphores[sem.Name] then
				displayName = sem.Name
			end
			table.insert(uniqueNames, displayName)
		end
	end
	table.sort(uniqueNames)
	return uniqueNames
end

-- Public helper: validate parts and add semaphore safely
TrainSignalSystem.AddValidatedSemaphore = function(name, light1, light2, light3, light4)
	if not name or name == "" then
		return false, "Invalid semaphore name"
	end
	local parts = {light1, light2, light3, light4}
	for i, p in ipairs(parts) do
		if not p then
			return false, string.format("Light%d is missing for '%s'", i, name)
		end
		if not p:IsA("BasePart") then
			return false, string.format("Light%d ('%s') is not a BasePart", i, tostring(p and p.Name or "nil"), name)
		end
	end

	semaphores[name] = Semaphore.new(name, light1, light2, light3, light4)
	semaphores[name]:SetStop()
	return true
end

-- Public API: set semaphore state programmatically.
-- state can be one of: "stop", "vmax", "yellow", "doubleyellow", "greenyellow" (or aliases)
-- If a `player` is provided, permission checks and cooldown are applied; if nil, the call is treated as server-side.
TrainSignalSystem.SetSemaphoreState = function(semaphoreName, state, player)
	if not state then return false, "State not provided" end
	-- Use ProcessCommand to reuse existing validation, permission and cooldown logic
	local ok, msg = ProcessCommand(state, semaphoreName, player)
	return ok, msg
end

TrainSignalSystem.RemoveSemaphore = function(name)
	if not name then return false, "Name required" end
	if semaphores[name] then
		semaphores[name] = nil
		return true
	end
	return false, "Semaphore not found"
end

-- Admin API: Forcefully set semaphore state (server-only). Bypasses player permission and cooldown checks.
-- Use only from trusted server scripts.
TrainSignalSystem.ForceSetState = function(semaphoreName, state, reason)
	local ok, msg = ProcessCommand(state, semaphoreName, nil)
	if ok then
		print(string.format("[Train Signal][ADMIN] Forced state '%s' on '%s'%s", tostring(state), tostring(semaphoreName), reason and (" - reason: " .. tostring(reason)) or ""))
	else
		warn(string.format("[Train Signal][ADMIN] Failed to force state '%s' on '%s': %s", tostring(state), tostring(semaphoreName), tostring(msg)))
	end
	return ok, msg
end

-- Admin API: lock/unlock player's controls (UI & chat commands) for a duration (seconds)
-- duration = number of seconds to lock; if 0 then unlock immediately
TrainSignalSystem.LockPlayerControls = function(userId, duration, reason)
	if not userId then return false, "userId required" end
	if duration and duration > 0 then
		playerLocks[userId] = tick() + duration
		-- Notify player(s)
		local remaining = duration
		NotifyLockUpdate(userId, true, remaining)
		print(string.format("[Train Signal][ADMIN] Locked controls for user %d for %ds%s", userId, duration, reason and (" - " .. reason) or ""))
		return true
	else
		playerLocks[userId] = nil
		NotifyLockUpdate(userId, false, 0)
		print(string.format("[Train Signal][ADMIN] Unlocked controls for user %d%s", userId, reason and (" - " .. reason) or ""))
		return true
	end
end

TrainSignalSystem.IsPlayerLocked = function(player)
	if not player then return false end
	local locked, remaining = IsPlayerLockedById(player.UserId)
	return locked, remaining
end

return TrainSignalSystem

