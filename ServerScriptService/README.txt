═══════════════════════════════════════════════════════════════════════════════
🚆 TRAIN SIGNAL SYSTEM - SERVER SCRIPTS
═══════════════════════════════════════════════════════════════════════════════

📁 This folder contains ALL server-side code (20 files)

═══════════════════════════════════════════════════════════════════════════════

🔧 INSTALLATION:
  Copy ALL files from this folder to:
  → Roblox Studio → ServerScriptService

═══════════════════════════════════════════════════════════════════════════════

📋 FILE TYPES:

  🔴 SCRIPTS (.server.lua) → Convert to Script in Roblox:
    • Chattag.server.lua
    • TrainSignalServerBootstrap.server.lua
  
  🟦 MODULES (.lua) → Convert to ModuleScript in Roblox:
    • AdminPanelServer.lua
    • ErrorHandler.lua
    • SignalSystemConfig.lua
    • SignalSystemIntegration.lua
    • TrainSignalAchievements.lua
    • TrainSignalDispatchServer.lua
    • TrainSignalFaults.lua
    • TrainSignalLeaderboard.lua
    • TrainSignalMaintenance.lua
    • TrainSignalRanks.lua
    • TrainSignalRemoteHandler.lua
    • TrainSignalRemotes.lua
    • TrainSignalRewards.lua
    • TrainSignalRoutes.lua
    • TrainSignalStats.lua
    • TrainSignalSystem.lua
    • TrainSignalTraining.lua
    • TrainTracking.lua

═══════════════════════════════════════════════════════════════════════════════

🎯 CORE MODULES:

  TrainSignalServerBootstrap.server.lua
    ↳ Main server initializer - loads all modules in correct order
  
  TrainSignalSystem.lua
    ↳ Core signal logic - 18 PKP PLK signals + shunting
  
  TrainSignalRanks.lua
    ↳ XP & rank progression system
  
  Chattag.server.lua
    ↳ Multi-layer chat tags (Group + Signal + Team)
  
  AdminPanelServer.lua
    ↳ Admin panel backend (rank 240+)
  
  ErrorHandler.lua
    ↳ Centralized error logging

═══════════════════════════════════════════════════════════════════════════════

✅ After copying to Roblox:
  1. Check that .server.lua files are Scripts (red icon)
  2. Check that .lua files are ModuleScripts (blue icon)
  3. Run game and check output for:
     [Bootstrap][SERVER] ✓ All modules loaded successfully!

═══════════════════════════════════════════════════════════════════════════════

