
--[[
    Admin Panel Server
    Location: ServerScriptService
    
    Comprehensive admin panel with rank-based permissions
    Features:
    - Player management (promote, demote, kick, ban)
    - Signal management (clear, reset, unstuck)
    - System diagnostics
    - Blacklist management
    - Emergency controls
    - Audit logging
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DataStoreService = game:GetService("DataStoreService")

-- Load dependencies
local TrainSignalRanks = require(ServerScriptService:WaitForChild("TrainSignalRanks"))
local TrainSignalRemotes = require(ServerScriptService:WaitForChild("TrainSignalRemotes"))

task.wait(1)
local TSS = (_G.TrainSignalSystem :: any)

-- GROUP CONFIGURATION
local GROUP_ID = 35690715
local MIN_ADMIN_RANK = 240  -- Minimum group rank for admin panel access

-- ADMIN RANK (XP-based) PROTECTION
-- The "ADMIN" XP rank (ID 5) can only be given to staff members (GROUP rank 240+)
-- Requirements to promote someone to ADMIN XP rank:
--   - Admin must be GROUP rank 254+ (ADMIN) or 255 (SR-ADMIN/Owner)
--   - Target must be GROUP rank 240+ (staff member)

-- DataStores
local BlacklistStore = DataStoreService:GetDataStore("TrainSignalBlacklist")
local AuditLogStore = DataStoreService:GetDataStore("TrainSignalAuditLog")

-- RemoteEvents
local AdminEvent = TrainSignalRemotes.GetRemote("TrainSignalAdminPanel") or (function()
	local ev = Instance.new("RemoteEvent")
	ev.Name = "TrainSignalAdminPanel"
	ev.Parent = ReplicatedStorage
	return ev
end)()

local AdminPanel = {}

-- Blacklist storage
local blacklistedUsers: {[number]: {reason: string, by: number, at: number}} = {}

-- Audit log (in-memory, recent 100 entries)
local auditLog: {{timestamp: number, admin: string, action: string, target: string?, details: string?}} = {}
local MAX_AUDIT_ENTRIES = 100

-------------------------------------------------
-- PERMISSION CHECKING (GROUP RANK BASED)
-------------------------------------------------

-- Get player's group rank
local function getGroupRank(player: Player): number
	local ok, rank = pcall(function()
		return player:GetRankInGroup(GROUP_ID)
	end)
	return ok and rank or 0
end

-- Admin permission levels based on GROUP rank
local ADMIN_PERMISSIONS = {
	-- Rank 255: SR-ADMIN - Full access
	[255] = {
		canPromote = true,
		canDemote = true,
		canBlacklist = true,
		canUnblacklist = true,
		canKick = true,
		canClearSignals = true,
		canResetSystem = true,
		canViewAuditLog = true,
		canManageEmergency = true,
		canUnstuck = true,
		canViewDiagnostics = true,
		canAwardXP = true,
		canResetXP = true
	},
	-- Rank 254: ADMIN - Almost full access
	[254] = {
		canPromote = true,
		canDemote = true,
		canBlacklist = true,
		canUnblacklist = true,
		canKick = true,
		canClearSignals = true,
		canResetSystem = true,
		canViewAuditLog = true,
		canManageEmergency = true,
		canUnstuck = true,
		canViewDiagnostics = true,
		canAwardXP = true,
		canResetXP = false
	},
	-- Rank 253: MOD - Limited admin
	[253] = {
		canPromote = false,
		canDemote = false,
		canBlacklist = false,
		canUnblacklist = false,
		canKick = true,
		canClearSignals = true,
		canResetSystem = false,
		canViewAuditLog = true,
		canManageEmergency = true,
		canUnstuck = true,
		canViewDiagnostics = true,
		canAwardXP = true,  -- Limited XP awarding
		canResetXP = false
	},
	-- Rank 240+: Basic admin access
	[240] = {
		canPromote = false,
		canDemote = false,
		canBlacklist = false,
		canUnblacklist = false,
		canKick = false,
		canClearSignals = true,
		canResetSystem = false,
		canViewAuditLog = false,
		canManageEmergency = true,
		canUnstuck = true,
		canViewDiagnostics = true,
		canAwardXP = false,
		canResetXP = false
	}
}

local function getAdminPermissions(player: Player): {[string]: boolean}?
	local groupRank = getGroupRank(player)
	
	-- Check exact rank first
	if ADMIN_PERMISSIONS[groupRank] then
		return ADMIN_PERMISSIONS[groupRank]
	end
	
	-- Check if rank is 240+ (basic admin)
	if groupRank >= 240 then
		return ADMIN_PERMISSIONS[240]
	end
	
	return nil
end

local function hasPermission(player: Player, permission: string): boolean
	local perms = getAdminPermissions(player)
	if not perms then return false end
	return perms[permission] == true
end

-------------------------------------------------
-- AUDIT LOGGING
-------------------------------------------------

local function logAction(admin: Player, action: string, target: string?, details: string?)
	local entry = {
		timestamp = os.time(),
		admin = admin.Name,
		adminId = admin.UserId,
		action = action,
		target = target or "N/A",
		details = details or ""
	}
	
	table.insert(auditLog, 1, entry)
	
	-- Keep only last MAX_AUDIT_ENTRIES
	if #auditLog > MAX_AUDIT_ENTRIES then
		table.remove(auditLog, #auditLog)
	end
	
	-- Save to DataStore (async)
	task.spawn(function()
		pcall(function()
			local key = os.date("!%Y-%m-%d")
			local dayLogs = AuditLogStore:GetAsync(key) or {}
			table.insert(dayLogs, entry)
			AuditLogStore:SetAsync(key, dayLogs)
		end)
	end)
	
	print(string.format("[AdminPanel] %s: %s (target: %s)", admin.Name, action, target or "N/A"))
end

-------------------------------------------------
-- BLACKLIST MANAGEMENT
-------------------------------------------------

local function loadBlacklist()
	local ok, data = pcall(function()
		return BlacklistStore:GetAsync("blacklist") or {}
	end)
	if ok and data then
		blacklistedUsers = data
	end
end

local function saveBlacklist()
	pcall(function()
		BlacklistStore:SetAsync("blacklist", blacklistedUsers)
	end)
end

function AdminPanel.BlacklistUser(admin: Player, targetUserId: number, reason: string): (boolean, string)
	if not hasPermission(admin, "canBlacklist") then
		return false, "No permission to blacklist users"
	end
	
	blacklistedUsers[targetUserId] = {
		reason = reason,
		by = admin.UserId,
		at = os.time()
	}
	
	saveBlacklist()
	logAction(admin, "BLACKLIST_USER", tostring(targetUserId), reason)
	
	-- Kick if online
	local target = Players:GetPlayerByUserId(targetUserId)
	if target then
		target:Kick("You have been blacklisted: " .. reason)
	end
	
	return true, "User blacklisted successfully"
end

function AdminPanel.UnblacklistUser(admin: Player, targetUserId: number): (boolean, string)
	if not hasPermission(admin, "canUnblacklist") then
		return false, "No permission to unblacklist users"
	end
	
	if not blacklistedUsers[targetUserId] then
		return false, "User is not blacklisted"
	end
	
	blacklistedUsers[targetUserId] = nil
	saveBlacklist()
	logAction(admin, "UNBLACKLIST_USER", tostring(targetUserId))
	
	return true, "User unblacklisted successfully"
end

function AdminPanel.IsBlacklisted(userId: number): boolean
	return blacklistedUsers[userId] ~= nil
end

-------------------------------------------------
-- PLAYER MANAGEMENT
-------------------------------------------------

function AdminPanel.PromotePlayer(admin: Player, targetPlayer: Player): (boolean, string)
	if not hasPermission(admin, "canPromote") then
		return false, "No permission to promote players"
	end
	
	local currentRank = TrainSignalRanks.GetRank(targetPlayer)
	if not currentRank then
		return false, "Target player has no rank"
	end
	
	-- Find next rank
	local nextRankId = currentRank.id + 1
	local nextRankName = nil
	local RANKS = TrainSignalRanks.GetRanks()
	
	for rankName, rankData in pairs(RANKS) do
		if rankData.id == nextRankId then
			nextRankName = rankName
			break
		end
	end
	
	if not nextRankName then
		return false, "Player is already at maximum rank"
	end
	
	-- SIGNALLER ADMIN RANK PROTECTION (rank ID 5 = ADMIN)
	-- Only GROUP rank 250+ OR owner can promote to Admin rank
	-- Target must be staff (GROUP rank 240+) to receive Admin rank
	if nextRankId == 5 then  -- ADMIN is rank ID 5 (highest XP rank)
		local adminGroupRank = getGroupRank(admin)
		local targetGroupRank = getGroupRank(targetPlayer)
		
		-- Owner bypass (GROUP rank 255)
		if adminGroupRank == 255 then
			print("[AdminPanel] ✅ Owner/SR-ADMIN bypass - allowing Admin rank promotion")
		-- Must be GROUP rank 254+ (ADMIN) to promote to Admin XP rank
		elseif adminGroupRank < 254 then
			return false, "Only GROUP rank 254+ (ADMIN/SR-ADMIN) can promote to Admin XP rank"
		-- Target must be GROUP rank 240+ (staff) to receive Admin XP rank
		elseif targetGroupRank < 240 then
			return false, "Target must be GROUP rank 240+ (staff) to receive Admin XP rank"
		end
	end
	
	-- Mods (253) can only promote to Operator (rank 2)
	local adminGroupRank = getGroupRank(admin)
	if adminGroupRank == 253 and nextRankId > 2 then
		return false, "Moderators can only promote to Operator rank"
	end
	
	local success, err = TrainSignalRanks.SetRank(targetPlayer, nextRankName, admin)
	if success then
		logAction(admin, "PROMOTE", targetPlayer.Name, currentRank.name .. " → " .. nextRankName)
		return true, string.format("Promoted %s to %s", targetPlayer.Name, nextRankName)
	end
	
	return false, err or "Failed to promote player"
end

function AdminPanel.DemotePlayer(admin: Player, targetPlayer: Player): (boolean, string)
	if not hasPermission(admin, "canDemote") then
		return false, "No permission to demote players"
	end
	
	local currentRank = TrainSignalRanks.GetRank(targetPlayer)
	if not currentRank then
		return false, "Target player has no rank"
	end
	
	if currentRank.id <= 1 then
		return false, "Cannot demote below Trainee rank"
	end
	
	-- Find previous rank
	local prevRankId = currentRank.id - 1
	local prevRankName = nil
	local RANKS = TrainSignalRanks.GetRanks()
	
	for rankName, rankData in pairs(RANKS) do
		if rankData.id == prevRankId then
			prevRankName = rankName
			break
		end
	end
	
	if not prevRankName then
		return false, "Cannot find previous rank"
	end
	
	local success, err = TrainSignalRanks.SetRank(targetPlayer, prevRankName, admin)
	if success then
		logAction(admin, "DEMOTE", targetPlayer.Name, currentRank.name .. " → " .. prevRankName)
		return true, string.format("Demoted %s to %s", targetPlayer.Name, prevRankName)
	end
	
	return false, err or "Failed to demote player"
end

function AdminPanel.KickPlayer(admin: Player, targetPlayer: Player, reason: string): (boolean, string)
	if not hasPermission(admin, "canKick") then
		return false, "No permission to kick players"
	end
	
	if targetPlayer == admin then
		return false, "Cannot kick yourself"
	end
	
	-- Check if target has higher group rank than admin
	local adminGroupRank = getGroupRank(admin)
	local targetGroupRank = getGroupRank(targetPlayer)
	
	if targetGroupRank >= adminGroupRank then
		return false, "Cannot kick player of equal or higher group rank"
	end
	
	logAction(admin, "KICK", targetPlayer.Name, reason)
	targetPlayer:Kick("Kicked by admin: " .. reason)
	
	return true, string.format("Kicked %s", targetPlayer.Name)
end

function AdminPanel.AwardXP(admin: Player, targetPlayer: Player, amount: number, reason: string): (boolean, string)
	if not hasPermission(admin, "canAwardXP") then
		return false, "No permission to award XP"
	end
	
	-- Mods (253) can only award up to 100 XP at a time
	local adminGroupRank = getGroupRank(admin)
	if adminGroupRank == 253 and amount > 100 then
		return false, "Moderators can only award up to 100 XP at a time"
	end
	
	TrainSignalRanks.AwardXP(targetPlayer, amount, reason or "Admin award")
	logAction(admin, "AWARD_XP", targetPlayer.Name, string.format("%d XP: %s", amount, reason or "N/A"))
	
	return true, string.format("Awarded %d XP to %s", amount, targetPlayer.Name)
end

function AdminPanel.ResetXP(admin: Player, targetPlayer: Player): (boolean, string)
	if not hasPermission(admin, "canResetXP") then
		return false, "No permission to reset XP"
	end
	
	local data = TrainSignalRanks.LoadPlayerData(targetPlayer)
	if not data then
		return false, "Could not load player data"
	end
	
	local oldXP = data.xp
	data.xp = 0
	data.rank = "TRAINEE"
	TrainSignalRanks.SavePlayerData(targetPlayer)
	TrainSignalRanks.SetRank(targetPlayer, "TRAINEE", admin)
	
	logAction(admin, "RESET_XP", targetPlayer.Name, string.format("Reset from %d XP", oldXP))
	
	return true, string.format("Reset %s to Trainee (was %d XP)", targetPlayer.Name, oldXP)
end

-------------------------------------------------
-- SIGNAL MANAGEMENT
-------------------------------------------------

function AdminPanel.ClearAllSignals(admin: Player): (boolean, string)
	if not hasPermission(admin, "canClearSignals") then
		return false, "No permission to clear signals"
	end
	
	if not TSS then
		return false, "TrainSignalSystem not available"
	end
	
	local cleared = 0
	local ok, allSems = pcall(function() return TSS.GetAllSemaphores() end)
	
	if ok and typeof(allSems) == "table" then
		for name, sem in pairs(allSems) do
			if sem and type(sem.SetStop) == "function" then
				pcall(function() sem:SetStop() end)
				cleared += 1
			end
		end
	end
	
	logAction(admin, "CLEAR_ALL_SIGNALS", nil, string.format("Cleared %d signals", cleared))
	
	return true, string.format("Cleared %d signals to STOP", cleared)
end

function AdminPanel.ResetSignal(admin: Player, semaphoreName: string): (boolean, string)
	if not hasPermission(admin, "canClearSignals") then
		return false, "No permission to reset signals"
	end
	
	if not TSS then
		return false, "TrainSignalSystem not available"
	end
	
	local ok, sem = pcall(function() return TSS.GetSemaphore(semaphoreName) end)
	if not ok or not sem then
		return false, "Semaphore not found: " .. semaphoreName
	end
	
	if type(sem.SetStop) == "function" then
		pcall(function() sem:SetStop() end)
		logAction(admin, "RESET_SIGNAL", semaphoreName)
		return true, string.format("Reset %s to STOP", semaphoreName)
	end
	
	return false, "Could not reset signal"
end

function AdminPanel.UnstuckSignal(admin: Player, semaphoreName: string): (boolean, string)
	if not hasPermission(admin, "canUnstuck") then
		return false, "No permission to unstuck signals"
	end
	
	if not TSS then
		return false, "TrainSignalSystem not available"
	end
	
	local ok, sem = pcall(function() return TSS.GetSemaphore(semaphoreName) end)
	if not ok or not sem then
		return false, "Semaphore not found: " .. semaphoreName
	end
	
	-- Unstuck procedure: Turn off all, wait, then set to stop
	if type(sem.TurnOffAllLights) == "function" and type(sem.SetStop) == "function" then
		pcall(function()
			sem:TurnOffAllLights()
			task.wait(0.5)
			sem:SetStop()
		end)
		logAction(admin, "UNSTUCK_SIGNAL", semaphoreName)
		return true, string.format("Unstuck %s (reset to STOP)", semaphoreName)
	end
	
	return false, "Could not unstuck signal"
end

-------------------------------------------------
-- SYSTEM MANAGEMENT
-------------------------------------------------

function AdminPanel.ResetSystem(admin: Player): (boolean, string)
	if not hasPermission(admin, "canResetSystem") then
		return false, "No permission to reset system"
	end
	
	-- Clear all signals
	AdminPanel.ClearAllSignals(admin)
	
	-- Reset emergency state (if RemoteHandler has global state)
	if _G.TrainSignalEmergencyState then
		_G.TrainSignalEmergencyState = {
			isLocked = false,
			lockedUntil = 0,
			cooldownUntil = 0
		}
	end
	
	logAction(admin, "RESET_SYSTEM", nil, "Full system reset")
	
	return true, "System reset complete"
end

function AdminPanel.GetSystemDiagnostics(admin: Player): (boolean, any)
	if not hasPermission(admin, "canViewDiagnostics") then
		return false, "No permission to view diagnostics"
	end
	
	local diagnostics = {
		uptime = os.time() - (_G.SystemStartTime or os.time()),
		players = {
			total = #Players:GetPlayers(),
			byRank = {}
		},
		signals = {
			total = 0,
			byState = {}
		},
		system = {
			emergencyActive = false,
			blacklistedUsers = 0
		}
	}
	
	-- Count players by rank
	for _, player in ipairs(Players:GetPlayers()) do
		local rank = TrainSignalRanks.GetRank(player)
		if rank then
			diagnostics.players.byRank[rank.name] = (diagnostics.players.byRank[rank.name] or 0) + 1
		end
	end
	
	-- Count signals by state
	if TSS then
		local ok, allSems = pcall(function() return TSS.GetAllSemaphores() end)
		if ok and typeof(allSems) == "table" then
			for _, sem in pairs(allSems) do
				diagnostics.signals.total += 1
				local state = sem.CurrentState or "UNKNOWN"
				diagnostics.signals.byState[state] = (diagnostics.signals.byState[state] or 0) + 1
			end
		end
	end
	
	diagnostics.system.blacklistedUsers = 0
	for _ in pairs(blacklistedUsers) do
		diagnostics.system.blacklistedUsers += 1
	end
	
	return true, diagnostics
end

-------------------------------------------------
-- PLAYER LIST & INFO
-------------------------------------------------

function AdminPanel.GetOnlinePlayers(admin: Player): (boolean, any)
	local adminGroupRank = getGroupRank(admin)
	if adminGroupRank < MIN_ADMIN_RANK then
		return false, "Requires group rank 240 or higher"
	end
	
	local playerList = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local pRank = TrainSignalRanks.GetRank(player)
		local pData = TrainSignalRanks.LoadPlayerData(player)
		local pGroupRank = getGroupRank(player)
		
		table.insert(playerList, {
			userId = player.UserId,
			name = player.Name,
			displayName = player.DisplayName,
			rank = pRank and pRank.name or "Unknown",
			rankId = pRank and pRank.id or 0,
			groupRank = pGroupRank,
			xp = pData and pData.xp or 0,
			isBlacklisted = blacklistedUsers[player.UserId] ~= nil
		})
	end
	
	-- Sort by group rank first, then XP
	table.sort(playerList, function(a, b)
		if a.groupRank ~= b.groupRank then
			return a.groupRank > b.groupRank
		end
		return a.xp > b.xp
	end)
	
	return true, playerList
end

function AdminPanel.GetPlayerInfo(admin: Player, targetPlayer: Player): (boolean, any)
	local adminGroupRank = getGroupRank(admin)
	if adminGroupRank < MIN_ADMIN_RANK then
		return false, "Requires group rank 240 or higher"
	end
	
	local tRank = TrainSignalRanks.GetRank(targetPlayer)
	local tData = TrainSignalRanks.LoadPlayerData(targetPlayer)
	local tGroupRank = getGroupRank(targetPlayer)
	
	if not tData then
		return false, "Could not load player data"
	end
	
	local info = {
		userId = targetPlayer.UserId,
		name = targetPlayer.Name,
		displayName = targetPlayer.DisplayName,
		rank = tRank and tRank.name or "Unknown",
		rankId = tRank and tRank.id or 0,
		groupRank = tGroupRank,
		xp = tData.xp,
		stats = tData.stats,
		certifications = tData.certifications or {},
		achievements = tData.achievements or {},
		isBlacklisted = blacklistedUsers[targetPlayer.UserId] ~= nil,
		blacklistInfo = blacklistedUsers[targetPlayer.UserId]
	}
	
	return true, info
end

-------------------------------------------------
-- SIGNAL DIAGNOSTICS
-------------------------------------------------

function AdminPanel.GetSignalList(admin: Player): (boolean, any)
	if not hasPermission(admin, "canViewDiagnostics") then
		return false, "No permission to view signal diagnostics"
	end
	
	if not TSS then
		return false, "TrainSignalSystem not available"
	end
	
	local signalList = {}
	local ok, allSems = pcall(function() return TSS.GetAllSemaphores() end)
	
	if ok and typeof(allSems) == "table" then
		for name, sem in pairs(allSems) do
			table.insert(signalList, {
				name = name,
				state = sem.CurrentState or "UNKNOWN",
				hasLight1 = sem.Light1 ~= nil,
				hasLight2 = sem.Light2 ~= nil,
				hasLight3 = sem.Light3 ~= nil,
				hasLight4 = sem.Light4 ~= nil,
				hasLight5 = sem.Light5 ~= nil,
				hasStrips = sem.LightStrip1 ~= nil
			})
		end
	end
	
	table.sort(signalList, function(a, b)
		return a.name < b.name
	end)
	
	return true, signalList
end

-------------------------------------------------
-- AUDIT LOG
-------------------------------------------------

function AdminPanel.GetAuditLog(admin: Player, limit: number?): (boolean, any)
	if not hasPermission(admin, "canViewAuditLog") then
		return false, "No permission to view audit log"
	end
	
	limit = math.min(limit or 50, MAX_AUDIT_ENTRIES)
	
	local logEntries = {}
	for i = 1, math.min(limit, #auditLog) do
		table.insert(logEntries, auditLog[i])
	end
	
	return true, logEntries
end

-------------------------------------------------
-- REMOTE EVENT HANDLER
-------------------------------------------------

AdminEvent.OnServerEvent:Connect(function(player: Player, action: string, ...)
	local args = {...}
	
	print("[AdminPanel] 📥 Request from", player.Name, "- Action:", action)
	
	-- Check if player has any admin permissions
	local perms = getAdminPermissions(player)
	if not perms then
		print("[AdminPanel] ❌ No permissions for", player.Name)
		-- Send 3 parameters: (status, action, data)
		AdminEvent:FireClient(player, "error", action, "No admin permissions")
		return
	end
	
	print("[AdminPanel] ✓ Permissions OK - Processing action:", action)
	
	local success, result, extra
	
	if action == "get_players" then
		success, result = AdminPanel.GetOnlinePlayers(player)
		
	elseif action == "get_player_info" then
		local targetPlayer = args[1]
		success, result = AdminPanel.GetPlayerInfo(player, targetPlayer)
		
	elseif action == "promote" then
		local targetPlayer = args[1]
		success, result = AdminPanel.PromotePlayer(player, targetPlayer)
		
	elseif action == "demote" then
		local targetPlayer = args[1]
		success, result = AdminPanel.DemotePlayer(player, targetPlayer)
		
	elseif action == "kick" then
		local targetPlayer = args[1]
		local reason = args[2] or "No reason provided"
		success, result = AdminPanel.KickPlayer(player, targetPlayer, reason)
		
	elseif action == "blacklist" then
		local targetUserId = args[1]
		local reason = args[2] or "No reason provided"
		success, result = AdminPanel.BlacklistUser(player, targetUserId, reason)
		
	elseif action == "unblacklist" then
		local targetUserId = args[1]
		success, result = AdminPanel.UnblacklistUser(player, targetUserId)
		
	elseif action == "award_xp" then
		local targetPlayer = args[1]
		local amount = args[2] or 0
		local reason = args[3] or "Admin award"
		success, result = AdminPanel.AwardXP(player, targetPlayer, amount, reason)
		
	elseif action == "reset_xp" then
		local targetPlayer = args[1]
		success, result = AdminPanel.ResetXP(player, targetPlayer)
		
	elseif action == "clear_signals" then
		success, result = AdminPanel.ClearAllSignals(player)
		
	elseif action == "reset_signal" then
		local semName = args[1]
		success, result = AdminPanel.ResetSignal(player, semName)
		
	elseif action == "unstuck_signal" then
		local semName = args[1]
		success, result = AdminPanel.UnstuckSignal(player, semName)
		
	elseif action == "reset_system" then
		success, result = AdminPanel.ResetSystem(player)
		
	elseif action == "get_diagnostics" then
		success, result = AdminPanel.GetSystemDiagnostics(player)
		
	elseif action == "get_signals" then
		success, result = AdminPanel.GetSignalList(player)
		
	elseif action == "get_audit_log" then
		local limit = args[1] or 50
		success, result = AdminPanel.GetAuditLog(player, limit)
		
	elseif action == "get_permissions" then
		-- Send back player's permissions
		success = true
		result = perms
		
	else
		success = false
		result = "Unknown action: " .. tostring(action)
	end
	
	if success then
		print("[AdminPanel] ✅ Success - Action:", action, "Result:", type(result) == "table" and (#result.." items") or tostring(result))
		AdminEvent:FireClient(player, "success", action, result)
	else
		print("[AdminPanel] ❌ Failed - Action:", action, "Error:", tostring(result))
		-- IMPORTANT: Always send 3 parameters (status, action, data) so client receives correctly
		AdminEvent:FireClient(player, "error", action, result)
	end
end)

-- Check blacklist on player join
Players.PlayerAdded:Connect(function(player)
	if blacklistedUsers[player.UserId] then
		local info = blacklistedUsers[player.UserId]
		player:Kick(string.format("You are blacklisted. Reason: %s", info.reason))
	end
end)

-- Initialize
loadBlacklist()
_G.SystemStartTime = _G.SystemStartTime or os.time()

print("[AdminPanelServer] Comprehensive admin panel ready")
print("[AdminPanelServer] Group ID: " .. GROUP_ID .. " | Min Rank: " .. MIN_ADMIN_RANK)
print("[AdminPanelServer] Loaded " .. tostring(#auditLog) .. " audit log entries")

return AdminPanel

