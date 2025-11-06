# Train Signal System

A comprehensive train signaling system with advanced training, certification, rank management, and full admin panel.

**✅ Production Ready** | **F8** = Signals | **F9** = Admin Panel

## 🎮 Quick Start

1. **Admin Panel (F9)** - Requires GROUP rank 240+ in group 35690715
   - Your group rank automatically determines permissions
   - No console setup needed if you have group rank

2. **Signal Control (F8)** - Set XP rank for testing:
```lua
local Ranks = require(game.ServerScriptService.TrainSignalRanks)
Ranks.SetRank(game.Players.YourName, "SENIOR_OPERATOR")
```

3. **Press F8** - Dispatch Panel (signal control with XP rank permissions)
4. **Press F9** - Admin Panel (group rank 240+ required)
5. **See chat tags** - Shows both group and XP ranks

---

## 🆕 New Features

### Admin Panel (F9 - GROUP Rank 240+)
- **Access Based on Group Rank** in group 35690715 (NOT XP rank)
- **240-252**: Basic admin - Clear/unstuck signals, diagnostics
- **253 (MOD)**: Limited admin - + Kick, logs, award XP (≤100)
- **254 (ADMIN)**: Full admin - + Promote, demote, blacklist
- **255 (SR-ADMIN)**: Super admin - + System reset, unlimited XP
- **Player Management**: View, promote, demote, kick, blacklist, award XP
- **Signal Management**: Clear all, reset, unstuck signals
- **System Diagnostics**: Uptime, player counts, signal states
- **Audit Logging**: Complete action history

### Chat Tags (Automatic)
- Shows rank in chat: `[TRAINEE]`, `[OPERATOR]`, `[SENIOR OP]`, etc.
- Combines with group tags: `👑 [SR-ADMIN] [SIG-ADMIN] PlayerName`
- Auto-updates when rank changes
- Color-coded by rank

### Permission System
**Signal Control (XP-based)**:
- Trainees (0-100 XP) cannot control signals
- Operators (101-500 XP) have basic control
- Senior Operators (501+ XP) can use shunting + emergency
- Server-side validation (cannot bypass)

**Admin Panel (Group-based)**:
- Requires group rank 240+ in group 35690715
- Different permission levels: 240/253/254/255
- Completely separate from XP rank system

---

## Core Features

### Experience System

#### XP Rewards
- **Signal Operations**
  - Correct signal changes: +10 XP
  - Successful shunting operations: +15 XP
  - Emergency stop handling: +20 XP
  - Perfect timing bonuses: +5 XP

- **Training Activities**
  - Completing training sessions: +50 XP
  - Passing certification tests: +100 XP
  - Teaching other players: +25 XP per session
  - Creating training scenarios: +30 XP

- **Route Management** (Future)
  - Route completion: +25-100 XP (based on complexity)
  - Train management: +15 XP per successful journey
  - Schedule adherence: +20 XP per on-time arrival
  - Network optimization: +50 XP

#### Level Progression
- Level 1: 0-100 XP (Trainee)
- Level 2: 101-500 XP (Operator)
- Level 3: 501-1500 XP (Senior Operator)
- Level 4: 1501-5000 XP (Instructor)
- Level 5: 5001+ XP (Admin eligible)

#### Achievements
- **Signal Master**: Control 100 signals correctly
- **Safety First**: 1000 operations without incidents
- **Teacher's Pride**: Help 10 trainees get certified
- **Network Navigator**: Manage 50 different routes
- **Time Keeper**: Maintain 95% schedule accuracy

### Future Integration Plans

#### Routes System
- Dynamic route creation and management
- Schedule integration with signals
- Real-time train tracking
- Automated safety checks
- Traffic optimization algorithms

#### Train Integration
- Multiple train class support
- Speed management system
- Automatic signal response
- Emergency protocols
- Driver assistance features

#### Player Progression
- Specialization paths
  - Signal Operations
  - Route Management
  - Train Control
  - Network Planning
- Skill trees per specialization
- Special certifications
- Performance tracking
- Competitive leaderboards

### Signal States (Polish PKP PLK System)

**Main Signals - Page 1** (Based on [SimRail Wiki](https://wiki.simrail.eu/en/Tips_and_Tricks/Signal_Systems/Poland)):
- **S1**: STOP (Speed: 0, Next: -)
- **S2**: VMAX (Speed: Vmax, Next: Vmax)
- **S3**: VMAX→100 (Speed: Vmax, Next: 100) *GREEN blinking*
- **S4**: VMAX→40/60 (Speed: Vmax, Next: 40/60) *YELLOW blinking*
- **S5**: VMAX→Stop (Speed: Vmax, Next: Stop)
- **S6**: 100→VMAX (Speed: 100, Next: Vmax)
- **S7**: 100→100 (Speed: 100, Next: 100) *GREEN blink + YELLOW*
- **S8**: 100→40/60 (Speed: 100, Next: 40/60) *YELLOW blink + YELLOW*
- **S9**: 100→Stop (Speed: 100, Next: Stop)

**Main Signals - Page 2**:
- **S10**: 40→VMAX (Speed: 40, Next: Vmax)
- **S10a**: 60→VMAX (Speed: 60, Next: Vmax)
- **S11**: 40→100 (Speed: 40, Next: 100) *YELLOW blinking*
- **S11a**: 60→100 (Speed: 60, Next: 100) *YELLOW blinking*
- **S12**: 40→40/60 (Speed: 40, Next: 40/60) *GREEN blink + YELLOW*
- **S12a**: 60→40/60 (Speed: 60, Next: 40/60) *GREEN blink + YELLOW*
- **S13**: 40→Stop (Speed: 40, Next: Stop)
- **S13a**: 60→Stop (Speed: 60, Next: Stop)

**Shunting Signal**:
- **Sz**: Shunting (Speed: 40/20 km/h) *RED + WHITE blinking*

**Legacy Signals** (kept for backward compatibility):
- YELLOW, DOUBLE YELLOW, GREEN+YELLOW

### Rank System
1. **Trainee** (Level 1: 0-100 XP)
   - View-only access
   - Can take training modules
   - Default rank for new users
   - Required: Complete Basic Training Module
   - Earns XP from training activities

2. **Operator** (Level 2: 101-500 XP)
   - Basic signal control
   - Requires permanent certification
   - Standard cooldowns apply
   - Required:
     - Basic Signal Operations certification
     - 100+ XP from training activities
     - Pass operator examination
   - Certification remains until revoked

3. **Senior Operator** (Level 3: 501-1500 XP)
   - Full signal control
   - Shunting permissions
   - Reduced cooldowns
   - Required:
     - Advanced Operations certification
     - 500+ XP from operations
     - 50+ successful signal operations
     - Route Management training completion

4. **Instructor** (Level 4: 1501-5000 XP)
   - Training management
   - Can certify operators
   - No cooldowns
   - Required:
     - 1500+ XP total
     - All training modules completed
     - 5+ successful trainee certifications
     - Advanced safety certification
     - Network management qualification

5. **Admin** (Level 5: 5001+ XP)
   - Full system access
   - Complete rank management
   - XP and certification control
   - System configuration
   - Required:
     - 5000+ XP total
     - Outstanding service record
     - All specializations mastered
     - Network planning certification
     - System administration training

## Training System

### Training Modules
1. **Basic Signal Operations** (Level 1)
   - Signal types and meanings
   - Basic control commands
   - Safety procedures
   - Emergency protocols

2. **Advanced Operations** (Level 2)
   - Complex signal sequences
   - Shunting operations
   - Traffic management
   - Incident response

3. **Route Management** (Level 3)
   - Route planning
   - Schedule creation
   - Network optimization
   - Traffic flow analysis

4. **Instructor Training** (Level 4)
   - Teaching methods
   - Assessment techniques
   - Certification procedures
   - Performance evaluation

### Training Commands
- `!train start [module]` - Start a training session
- `!train complete` - Complete current module
- `!train progress` - View training progress
- `!train schedule` - View available sessions
- `!train help` - List training commands

### XP Commands
- `!xp` - View your current XP and level
- `!xp [player]` - View another player's XP
- `!leaderboard` - Show XP leaderboard
- `!achievements` - List your achievements
- `!stats` - View detailed performance stats

## Admin Commands

### Rank Management
- `!setrank [player] [rank]` - Set player's rank
- `!getrank [player]` - Check player's rank
- `!ranks` - List all available ranks
- `!promote [player]` - Promote player to next rank
- `!demote [player]` - Demote player to previous rank
- `!addxp [player] [amount]` - Award XP to player
- `!resetxp [player]` - Reset player's XP
- `!setlevel [player] [level]` - Set player's level

### Certification Control
- `!certify [player]` - Grant permanent certification (until revoked)
- `!revoke [player]` - Revoke player's certification
- `!nocooldown [player]` - Remove cooldowns for player
- `!certlist` - List all certified players
- `!certinfo [player]` - View player's certification details

### System Management
- `!lock [player] [duration]` - Lock player controls
- `!unlock [player]` - Unlock player controls
- `!status [player]` - Check player status

## Commands

Use these chat commands in-game to control the signal:

- `!stop` - Red light at Light3 (Stop signal)
- `!vmax` - Green light at Light1 (Maximum speed)
- `!yellow` - Yellow light at Light2 only
- `!doubleyellow` - Yellow lights at Light2 and Light4
- `!greenyellow` - Green at Light1, Yellow at Light4

Note: Chat commands require the leading `!` prefix. Typing `green` or `yellow` without `!` in chat will not trigger a command.

## Important Rules

- When the signal is NOT in stop state, Light3 (the main red stop signal) must be set to **Black** (off)
- Green light always appears at Light1 (top)
- Yellow lights appear at Light2 and/or Light4 based on the state
- Lights are controlled as **parts** (color and material), not PointLights

## Setup Instructions

### Step 1: Prepare Your Roblox Model

1. Create a **folder** in workspace named `Semaphores`
2. Create your train signal models/folders inside `Semaphores`
3. Each semaphore should contain **6 light parts**:
   - `Light1` (GREEN - Vmax)
   - `Light2` (YELLOW - 100 km/h)
   - `Light3` (RED - Stop)
   - `Light4` (YELLOW - 40/60 km/h)
   - `Light5` (WHITE - shunting)
   - `LightStrip` (Pások pod signálom - mení sa GREEN/YELLOW/OFF)
4. Example structure: `workspace.Semaphores.Semaphore1` (with Light1-5 + LightStrip)

### Step 2: Add Script to Roblox Studio

1. Open Roblox Studio
2. Go to **ServerScriptService**
3. Add `TrainSignalSystem.lua` as a **ModuleScript** in `ServerScriptService` (name it `TrainSignalSystem`) and keep `TrainSignalRemoteHandler.lua` as a Server Script. The `TrainSignalRemoteHandler` will require the module automatically.

### Step 3: Model Structure

No configuration needed! The system automatically finds all semaphores in `workspace.Semaphores` folder.

**Required structure:**
```
workspace
  └── Semaphores (Folder)
      ├── Semaphore1 (Model/Folder)
      │   ├── Light1 (BasePart) - GREEN (Vmax)
      │   ├── Light2 (BasePart) - YELLOW (100)
      │   ├── Light3 (BasePart) - RED (Stop)
      │   ├── Light4 (BasePart) - YELLOW (40/60)
      │   ├── Light5 (BasePart) - WHITE (shunt)
      │   └── LightStrip (BasePart) - Pások: GREEN/YELLOW/OFF
      └── Semaphore2 (Model/Folder) [optional]
          ├── Light1-5 (same as above)
          └── LightStrip

```

### Step 4: Test

1. Run your game
2. Type in chat: `!vmax`, `!stop`, `!yellow`, etc.
3. The signal should change accordingly!

## Future Route System Integration

### Route Management
- Create and manage complex train routes
- Integrate signals with route planning
- Real-time schedule management
- Traffic flow optimization
- Automatic safety checks

### Train Integration
- Multiple train class support
  - Passenger
  - Freight
  - Express
  - Maintenance
- Automated signal responses
- Speed management
- Emergency protocols
- Driver assistance

### Network Features
- Dynamic route creation
- Real-time traffic monitoring
- Schedule optimization
- Incident management
- Performance analytics

### XP Integration
- Route completion bonuses
- Schedule adherence rewards
- Network optimization points
- Safety performance multipliers
- Special event bonuses

## Multiple Semaphores (Future Expansion)

The system supports multiple semaphores. Each semaphore can be controlled independently.

### Adding Multiple Semaphores

Simply add more models/folders to `workspace.Semaphores` folder! The system automatically discovers all semaphores.

**To add Semaphore2:**
1. Create `workspace.Semaphores.Semaphore2`
2. Add `Light1`, `Light2`, `Light3`, `Light4` inside it
3. The system will automatically detect and register it on next server start

No code changes needed!

### Programmatic Control

You can also control signals programmatically:

```lua
local TrainSignal = require(ServerScriptService.TrainSignalSystem)

-- Get a semaphore
local signal = TrainSignal.GetSemaphore("default")
if signal then
	signal:SetVmax()
	signal:SetStop()
	-- etc.
end

-- Or add a new one
TrainSignal.AddSemaphore("mySignal", light1, light2, light3, light4)
```

## Dispatch Panel UI (Optional)

A modern GUI panel for controlling train signals with buttons instead of chat commands.

### Setup for Dispatch Panel

1. **Add Remote Handler** (Server):
   - Place `TrainSignalRemoteHandler.lua` as a **Server Script** in **ServerScriptService**
   - This handles commands from the UI panel

2. **Add Chat Handler** (Client):
   - Place `TrainSignalChatHandler.lua` as a **LocalScript** in:
     - `StarterGui`, OR
     - `StarterPlayer` > `StarterPlayerScripts`
   - This handles displaying `!help` and `!list` messages in chat

3. **Add UI Panel** (Client - Optional):
   - Place `TrainSignalDispatchPanel.lua` as a **LocalScript** in:
     - `StarterGui`, OR
     - `StarterPlayer` > `StarterPlayerScripts`
   - This creates the GUI panel for players

### Features

- **Modern UI Design**: Clean, rounded interface with hover effects
- **Button Controls**: Click buttons instead of typing commands
- **Status Display**: See current signal state at a glance
- **Toggle Panel**: Show/hide the panel with the train icon button
- **Real-time Updates**: Status updates immediately when buttons are clicked

### UI Controls

- **STOP** - Red button (sets signal to stop)
- **VMAX** - Green button (sets signal to maximum speed)
- **YELLOW** - Yellow button (single yellow)
- **DOUBLE YELLOW** - Yellow button (double yellow)
- **GREEN+YELLOW** - Green/Yellow button (green + yellow)

The panel can be toggled with the 🚂 button that appears when the panel is closed.

## Files

- **TrainSignalSystem.lua** - Complete system (Server Script)
- **TrainSignalRemoteHandler.lua** - Remote handler for UI (Server Script)
- **TrainSignalChatHandler.lua** - Chat message display (LocalScript for clients)
- **TrainSignalDispatchPanel.lua** - UI Panel (LocalScript for clients - optional)

## RemoteEvents & API

- RemoteEvent names created/used in `ReplicatedStorage`:
   - `TrainSignalCommand` — UI -> Server command (FireServer(command, semaphoreName)) and Server -> Client feedback (FireClient(player, status, messageOrState)).
   - `TrainSignalGetList` — UI requests list of semaphores (FireServer) and server responds with FireClient(player, semaphoreList).
   - `TrainSignalGetStatus` — UI requests current status for a semaphore (FireServer(semaphoreName)) and server responds with FireClient(player, semName, state).
   - `TrainSignalChatMessage` — Server -> Client chat messages (FireClient(player, message, color)).

The system is exported as a ModuleScript (`ServerScriptService.TrainSignalSystem`). Require it from other server scripts:

```lua
local TrainSignal = require(game:GetService("ServerScriptService"):WaitForChild("TrainSignalSystem"))

-- Example:
local list = TrainSignal.GetSemaphoreList()
print("Semaphores:", table.concat(list, ", "))
```

Programmatic API (server-side)

The module exposes small helper functions you can call from other server scripts. Examples:

```lua
local TrainSignal = require(game:GetService("ServerScriptService"):WaitForChild("TrainSignalSystem"))

-- Set state programmatically (server-side, bypasses cooldown/permission when player is nil):
local ok, err = TrainSignal.SetSemaphoreState("Semaphore1", "vmax")
if not ok then
   warn(err)
end

-- Set state on behalf of a player (applies permission/cooldown checks):
local ok2, err2 = TrainSignal.SetSemaphoreState("Semaphore1", "stop", player)
if not ok2 then
   warn(err2)
end

-- Add a semaphore programmatically (validated):
local ok3, err3 = TrainSignal.AddValidatedSemaphore("MySem", light1, light2, light3, light4)
if not ok3 then warn(err3) end

local list = TrainSignal.GetSemaphoreList()
```

Security note: Chat commands must include the leading `!` prefix (for example `!vmax`) — plain chat words like `vmax` or `green` will not trigger chat commands. Programmatic API calls are explicit server-side calls and are not invoked from chat automatically.

Admin API

The module exposes a server-only admin helper that lets you force a semaphore state regardless of player permissions or cooldowns. Use this only in trusted server scripts.

```lua
local TrainSignal = require(game:GetService("ServerScriptService"):WaitForChild("TrainSignalSystem"))

-- Force set (server-side/admin)
local ok, err = TrainSignal.ForceSetState("Semaphore1", "stop", "maintenance")
if not ok then
   warn(err)
end
```

This will execute the command immediately and log the admin action to the server output.

Configuration options (edit at top of `TrainSignalSystem.lua`):
- `Config.Whitelist` — list of allowed UserIds (empty = allow all)
- `Config.RequiredGroupId` / `Config.RequiredGroupRank` — optional group rank requirement
- `Config.CooldownSeconds` — per-player cooldown between commands (default 2s)
- `Config.UsePointLights` — toggle automatic PointLight children for glow
