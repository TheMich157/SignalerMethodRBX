--[[
	AUTO FIX SCRIPT FOR ROBLOX STUDIO
	
	HOW TO USE:
	1. Copy this ENTIRE file
	2. In Roblox Studio, open Command Bar (View → Command Bar)
	3. Paste this entire script into Command Bar
	4. Press Enter
	5. Check Output for results
]]

local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local StarterPlayerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")

print("=== AUTO FIX STARTING ===")
print("")

local fixed = 0
local errors = 0

-- FIX 1: Convert server .server.lua files to Scripts
print("[FIX 1] Converting .server.lua to Scripts...")
local serverScripts = {
	"Chattag",
	"TrainSignalServerBootstrap"
}

for _, name in ipairs(serverScripts) do
	local script = ServerScriptService:FindFirstChild(name)
	if script then
		if not script:IsA("Script") then
			warn("  → " .. name .. " is " .. script.ClassName .. ", should be Script!")
			-- Can't auto-convert in Command Bar, must do manually
			errors = errors + 1
		else
			print("  ✓ " .. name .. " is correct (Script)")
			fixed = fixed + 1
		end
	else
		warn("  ✗ " .. name .. " NOT FOUND in ServerScriptService!")
		errors = errors + 1
	end
end

-- FIX 2: Convert server .lua files to ModuleScripts
print("")
print("[FIX 2] Checking ModuleScripts in ServerScriptService...")
local moduleNames = {
	"AdminPanelServer",
	"ErrorHandler",
	"SignalSystemConfig",
	"SignalSystemIntegration",
	"TrainSignalAchievements",
	"TrainSignalDispatchServer",
	"TrainSignalFaults",
	"TrainSignalLeaderboard",
	"TrainSignalMaintenance",
	"TrainSignalRanks",
	"TrainSignalRemoteHandler",
	"TrainSignalRemotes",
	"TrainSignalRewards",
	"TrainSignalRoutes",
	"TrainSignalStats",
	"TrainSignalSystem",
	"TrainSignalTraining",
	"TrainTracking"
}

for _, name in ipairs(moduleNames) do
	local mod = ServerScriptService:FindFirstChild(name)
	if mod then
		if not mod:IsA("ModuleScript") then
			warn("  → " .. name .. " is " .. mod.ClassName .. ", should be ModuleScript!")
			errors = errors + 1
		else
			print("  ✓ " .. name .. " is correct (ModuleScript)")
			fixed = fixed + 1
		end
	else
		warn("  ✗ " .. name .. " NOT FOUND in ServerScriptService!")
		errors = errors + 1
	end
end

-- FIX 3: Convert client scripts to LocalScripts and fix RunContext
print("")
print("[FIX 3] Checking LocalScripts in StarterPlayerScripts...")

if not StarterPlayerScripts then
	warn("  ✗ StarterPlayerScripts not found!")
	errors = errors + 1
else
	local clientScripts = {
		"AdminPanelUI",
		"ChatPrefix",
		"CustomLeaderboard",
		"OverheadTag",
		"TrainSignalChatHandler",
		"TrainSignalClientBootstrap",
		"TrainSignalDispatchPanel"
	}
	
	for _, name in ipairs(clientScripts) do
		local script = StarterPlayerScripts:FindFirstChild(name)
		if script then
			if not script:IsA("LocalScript") then
				warn("  → " .. name .. " is " .. script.ClassName .. ", should be LocalScript!")
				errors = errors + 1
			else
				print("  ✓ " .. name .. " is LocalScript")
				
				-- Fix RunContext
				if script.RunContext ~= Enum.RunContext.Legacy then
					script.RunContext = Enum.RunContext.Legacy
					print("    → Fixed RunContext to Legacy")
					fixed = fixed + 1
				else
					print("    → RunContext already Legacy")
					fixed = fixed + 1
				end
			end
		else
			warn("  ✗ " .. name .. " NOT FOUND in StarterPlayerScripts!")
			errors = errors + 1
		end
	end
end

-- SUMMARY
print("")
print("=== AUTO FIX COMPLETE ===")
print("Fixed: " .. fixed)
print("Errors: " .. errors)
print("")

if errors > 0 then
	print("⚠️ MANUAL FIXES NEEDED:")
	print("1. Check Output above for missing/wrong type files")
	print("2. Right-click each wrong file → Convert to correct type")
	print("3. Scripts (.server.lua) → Convert to Script")
	print("4. Modules (.lua) → Convert to ModuleScript")
	print("5. Client files → Convert to LocalScript")
	print("")
	print("Then run this script again!")
else
	print("✅ All checks passed!")
	print("Press F5 to test the game.")
end

print("")
print("=== END ===")

