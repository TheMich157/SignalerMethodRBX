--[[
	╔══════════════════════════════════════════════════════════════╗
	║  SPUSTI TENTO SCRIPT V ROBLOX STUDIO                         ║
	╚══════════════════════════════════════════════════════════════╝
	
	JAK NA TO:
	1. V Roblox Studio Explorer
	2. Right-click ServerScriptService
	3. Insert Object → Script (nie ModuleScript!)
	4. Pomenuj ho "AutoFix"
	5. Skopíruj TENTO celý obsah do toho scriptu
	6. Uložíš a SPUSTI GAME (F5)
	7. Pozri Output pre výsledky
	8. Po skončení ZMAŽ tento AutoFix script!
]]

local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local StarterPlayerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")

print("╔══════════════════════════════════════════════════════════════╗")
print("║            AUTO FIX - TRAIN SIGNAL SYSTEM                    ║")
print("╚══════════════════════════════════════════════════════════════╝")
print("")

local fixed = 0
local errors = 0

-- FIX 1: Check server Scripts
print("[1] Checking Server Scripts (.server.lua)...")
local serverScripts = {"Chattag", "TrainSignalServerBootstrap"}

for _, name in ipairs(serverScripts) do
	local script = ServerScriptService:FindFirstChild(name)
	if script then
		if script:IsA("Script") then
			print("  ✅ " .. name .. " is correct (Script)")
			fixed = fixed + 1
		else
			warn("  ❌ " .. name .. " is " .. script.ClassName .. ", should be Script!")
			warn("     → Right-click it → Convert to Script")
			errors = errors + 1
		end
	else
		warn("  ❌ " .. name .. " NOT FOUND in ServerScriptService!")
		errors = errors + 1
	end
end

-- FIX 2: Check ModuleScripts
print("")
print("[2] Checking ModuleScripts in ServerScriptService...")
local moduleNames = {
	"AdminPanelServer", "ErrorHandler", "SignalSystemConfig",
	"SignalSystemIntegration", "TrainSignalAchievements",
	"TrainSignalDispatchServer", "TrainSignalFaults",
	"TrainSignalLeaderboard", "TrainSignalMaintenance",
	"TrainSignalRanks", "TrainSignalRemoteHandler",
	"TrainSignalRemotes", "TrainSignalRewards",
	"TrainSignalRoutes", "TrainSignalStats",
	"TrainSignalSystem", "TrainSignalTraining", "TrainTracking"
}

for _, name in ipairs(moduleNames) do
	local mod = ServerScriptService:FindFirstChild(name)
	if mod then
		if mod:IsA("ModuleScript") then
			print("  ✅ " .. name)
			fixed = fixed + 1
		else
			warn("  ❌ " .. name .. " is " .. mod.ClassName .. ", should be ModuleScript!")
			warn("     → Right-click it → Convert to ModuleScript")
			errors = errors + 1
		end
	else
		warn("  ❌ " .. name .. " NOT FOUND!")
		errors = errors + 1
	end
end

-- FIX 3: Check LocalScripts and fix RunContext
print("")
print("[3] Checking LocalScripts in StarterPlayerScripts...")

if not StarterPlayerScripts then
	warn("  ❌ StarterPlayerScripts not found!")
	errors = errors + 1
else
	local clientScripts = {
		"AdminPanelUI", "ChatPrefix", "CustomLeaderboard",
		"OverheadTag", "TrainSignalChatHandler",
		"TrainSignalClientBootstrap", "TrainSignalDispatchPanel"
	}
	
	for _, name in ipairs(clientScripts) do
		local script = StarterPlayerScripts:FindFirstChild(name)
		if script then
			if script:IsA("LocalScript") then
				print("  ✅ " .. name .. " is LocalScript")
				
				-- Auto-fix RunContext
				if script.RunContext ~= Enum.RunContext.Legacy then
					script.RunContext = Enum.RunContext.Legacy
					print("     → Fixed RunContext to Legacy")
					fixed = fixed + 1
				else
					print("     → RunContext already Legacy")
					fixed = fixed + 1
				end
			else
				warn("  ❌ " .. name .. " is " .. script.ClassName .. ", should be LocalScript!")
				warn("     → Right-click it → Convert to LocalScript")
				errors = errors + 1
			end
		else
			warn("  ❌ " .. name .. " NOT FOUND in StarterPlayerScripts!")
			errors = errors + 1
		end
	end
end

-- SUMMARY
print("")
print("╔══════════════════════════════════════════════════════════════╗")
print("║                    RESULTS                                   ║")
print("╚══════════════════════════════════════════════════════════════╝")
print("✅ Fixed/OK: " .. fixed)
print("❌ Errors: " .. errors)
print("")

if errors > 0 then
	print("⚠️  MANUAL FIXES NEEDED:")
	print("")
	print("Look at the ❌ errors above and:")
	print("1. Right-click each wrong file")
	print("2. Convert to correct type:")
	print("   • .server.lua → Script")
	print("   • .lua (server) → ModuleScript")
	print("   • .lua (client) → LocalScript")
	print("")
	print("Then STOP game, and RUN again to re-check!")
	print("")
	print("DON'T FORGET: Delete this AutoFix script when done!")
else
	print("🎉 ALL CHECKS PASSED!")
	print("")
	print("✅ All 20 server files: OK")
	print("✅ All 7 client files: OK")
	print("✅ All RunContext: Fixed to Legacy")
	print("")
	print("NOW:")
	print("1. STOP the game")
	print("2. DELETE this AutoFix script from ServerScriptService")
	print("3. PLAY again (F5)")
	print("4. Check for Train Signal System messages!")
end

print("")
print("╚══════════════════════════════════════════════════════════════╝")

-- Auto-remove this script after 5 seconds (optional)
task.wait(5)
script:Destroy()
print("[AutoFix] Self-destructed ✓")

