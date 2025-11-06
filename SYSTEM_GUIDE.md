# 🚆 Train Signal System - Complete Guide

**Version**: 1.0 - Production Ready  
**Status**: ✅ All features working, fully integrated

---

## 📁 File Placement

### ServerScriptService
**Scripts** (.server.lua):
- `TrainSignalServerBootstrap.server.lua` - Loads all modules
- `TrainSignalRemoteHandler.lua` - Command gateway
- `Chattag.server.lua` - Chat tag system

**ModuleScripts** (.lua):
- All other .lua files (TrainSignalSystem, TrainSignalRanks, AdminPanelServer, etc.)

### StarterPlayerScripts
**LocalScripts** (.client.lua):
- `TrainSignalDispatchPanel.lua` - Signal control (F8)
- `AdminPanelUI.client.lua` - Admin panel (F9)
- `ChatPrefix.client.lua` - Chat prefix handler
- `OverheadTag.client.lua` - Overhead tags
- `TrainSignalClientBootstrap.client.lua`
- `TrainSignalChatHandler.lua`

### workspace
```
Semaphores/
  └─ Semaphore1/
      ├─ Light1 (BasePart) - GREEN (Vmax)
      ├─ Light2 (BasePart) - YELLOW (100 km/h)
      ├─ Light3 (BasePart) - RED (Stop)
      ├─ Light4 (BasePart) - YELLOW (40/60 km/h)
      ├─ Light5 (BasePart) - WHITE (shunting)
      └─ LightStrip (BasePart) - Pások: GREEN/YELLOW/OFF
```

**Note**: LightStrip je jeden pások ktorý sa mení:
- **GREEN** = Vmax alebo 100 km/h signály
- **YELLOW** = 40/60 km/h signály  
- **OFF (BLACK)** = STOP alebo žiadny pások

---

## 🎯 Rank System

| Rank | XP | Control | Shunt | Emergency | Admin | Tag |
|------|-----|---------|-------|-----------|-------|-----|
| Trainee | 0-100 | ❌ | ❌ | ❌ | ❌ | [TRAINEE] 🩶 |
| Operator | 101-500 | ✅ | ❌ | ❌ | ❌ | [OPERATOR] 💙 |
| Senior Op | 501-1500 | ✅ | ✅ | ✅ | ✅ Basic | [SENIOR OP] 💚 |
| Instructor | 1501-5000 | ✅ | ✅ | ✅ | ✅ Limited | [INSTRUCTOR] 💛 |
| Admin | 5001+ | ✅ | ✅ | ✅ | ✅ Full | [SIG-ADMIN] ❤️ |

---

## 🎮 Controls

**F8** - Dispatch Panel (all players, XP rank based permissions)
**F9** - Admin Panel (GROUP rank 240+ in group 35690715)

### Dispatch Panel (F8) - Polish PKP PLK Signals:
**Page 1** (Vmax & 100 km/h):
- S1: STOP (0 km/h)
- S2: VMAX (current: Vmax, next: Vmax)
- S3: Vmax→100 (GREEN blinking)
- S4: Vmax→40/60 (YELLOW blinking)
- S5: Vmax→Stop
- S6: 100→Vmax
- S7: 100→100 (GREEN blink + YELLOW)
- S8: 100→40/60 (YELLOW blink + YELLOW)
- S9: 100→Stop

**Page 2** (40 & 60 km/h):
- S10: 40→Vmax
- S10a: 60→Vmax
- S11: 40→100 (YELLOW blinking)
- S11a: 60→100 (YELLOW blinking)
- S12: 40→40/60 (GREEN blink + YELLOW)
- S12a: 60→40/60 (GREEN blink + YELLOW)
- S13: 40→Stop
- S13a: 60→Stop

**Shunting**: Sz (40/20 km/h, WHITE blinking)

**Legacy** (backward compatibility): YELLOW*, DOUBLE YELLOW*, GREEN+YELLOW*

**EMERGENCY** - XP Senior Op+ (requires confirmation)

### Admin Panel (F9 - GROUP Rank 240+):
**Access Requirements**:
- 240-252: Basic admin (signals, diagnostics)
- 253 (MOD): + Kick, logs, XP (≤100)
- 254 (ADMIN): + Promote, demote, blacklist
- 255 (SR-ADMIN): Full access

**👥 Players Tab**:
- View online players with XP rank, group rank, XP
- Info, Promote, Demote (254+)
- Kick (253+), Award XP (253+)
- Blacklist management (254+)

**🚦 Signals Tab**:
- Clear All to STOP (240+)
- Reset individual signals (240+)
- Unstuck frozen signals (240+)
- Reset System (255 only)

**📊 Diagnostics Tab** (240+):
- System uptime
- Player/signal counts
- Real-time stats

**📋 Audit Log Tab** (253+):
- Admin action history
- Who did what and when

**⛔ Blacklist Tab** (254+):
- Permanent bans
- Auto-kick on rejoin

---

## 💬 Chat Tags

Signal ranks combine with your existing group/team tags:

```
👑 [SR-ADMIN] [SIG-ADMIN] [CTRL] PlayerName
```

Order: Crown → Group → Signal → Team

---

## 🔧 Testing Commands

```lua
local Ranks = require(game.ServerScriptService.TrainSignalRanks)
local Admin = require(game.ServerScriptService.AdminPanelServer)
local player = game.Players.YourName
local target = game.Players.TargetName

-- Rank Management
Ranks.SetRank(player, "ADMIN")
Ranks.AwardXP(player, 500, "Testing")

-- Admin Functions  
Admin.PromotePlayer(player, target)
Admin.DemotePlayer(player, target)
Admin.AwardXP(player, target, 100, "Good work")
Admin.KickPlayer(player, target, "Reason")
Admin.BlacklistUser(player, userId, "Reason")
Admin.ClearAllSignals(player)
Admin.UnstuckSignal(player, "Semaphore1")
Admin.ResetSystem(player)

-- Get Info
local rank = Ranks.GetRank(player)
local ok, diag = Admin.GetSystemDiagnostics(player)
local ok, signals = Admin.GetSignalList(player)
local ok, log = Admin.GetAuditLog(player, 50)
```

---

## 🛡️ Security Features

- ✅ Server-side permission validation
- ✅ Rank-based access control
- ✅ Emergency anti-abuse (kicks after 3 uses in 10 min)
- ✅ Audit logging for all admin actions
- ✅ Blacklist with DataStore persistence
- ✅ Cannot kick equal/higher rank
- ✅ All actions validated and logged

---

## 🔍 Troubleshooting

**Admin panel not showing?**
- Need Rank 3+ (Senior Operator or higher)

**Chat tags not appearing?**
- Wait 2 seconds after joining (initialization delay)

**"No permission" errors?**
- Check your rank with `Ranks.GetRank(player)`
- Trainees cannot control signals

**Signals not changing?**
- Verify workspace.Semaphores exists
- Check Light1-5 parts exist

**Module errors on load?**
- Check server output for Bootstrap messages
- Ensure all files in correct locations

---

## 🎯 Admin Panel Permissions (GROUP RANK Based)

| Feature | 240-252 | 253 (MOD) | 254 (ADMIN) | 255 (SR-ADMIN) |
|---------|---------|-----------|-------------|----------------|
| View players | ✅ | ✅ | ✅ | ✅ |
| View player info | ✅ | ✅ | ✅ | ✅ |
| Promote | ❌ | ❌ | ✅ | ✅ |
| Demote | ❌ | ❌ | ✅ | ✅ |
| Kick | ❌ | ✅ | ✅ | ✅ |
| Blacklist | ❌ | ❌ | ✅ | ✅ |
| Award XP (≤100) | ❌ | ✅ | ✅ | ✅ |
| Award XP (unlimited) | ❌ | ❌ | ✅ | ✅ |
| Reset XP | ❌ | ❌ | ❌ | ✅ |
| Clear signals | ✅ | ✅ | ✅ | ✅ |
| Unstuck signals | ✅ | ✅ | ✅ | ✅ |
| Reset system | ❌ | ❌ | ❌ | ✅ |
| View diagnostics | ✅ | ✅ | ✅ | ✅ |
| View audit log | ❌ | ✅ | ✅ | ✅ |

**Note**: Admin panel uses GROUP rank from group 35690715, NOT XP-based signal ranks!

---

## 📊 System Architecture

```
TrainSignalServerBootstrap (loads everything in order)
  ↓
Phase 1: Config + Remotes
Phase 2: TrainSignalSystem (core)
Phase 3: TrainSignalRanks (data)
Phase 4: Core modules (ErrorHandler, Faults, etc.)
Phase 5: Player features (Stats, Achievements, etc.)
Phase 6: Integration (AdminPanel, etc.)
  ↓
TrainSignalRemoteHandler (command gateway)
  ├─ Checks permissions via TrainSignalRanks
  └─ Executes via TrainSignalSystem
  ↓
Chattag.server.lua (adds signal ranks to chat tags)
  ↓
All systems working together ✅
```

---

## ✅ What's Working

- ✅ **18 Polish PKP PLK signals** (S1-S13a from SimRail) + Sz shunting
- ✅ **3 legacy signals** (backward compatibility)
- ✅ Rank progression (5 XP levels)
- ✅ Permission system (dual: Group for admin, XP for signals)
- ✅ Multi-layer chat tags (Group + Signal + Team)
- ✅ Admin panel (GROUP rank 240+, 4 permission tiers)
- ✅ Emergency system (anti-abuse)
- ✅ Blacklist system
- ✅ Audit logging
- ✅ System diagnostics
- ✅ All integrated and synchronized

---

---

## 📊 Complete PKP PLK Signal Reference

Based on [Polish Railway Signals (SimRail Wiki)](https://wiki.simrail.eu/en/Tips_and_Tricks/Signal_Systems/Poland)

### Main Signals - Page 1

| Signal | Speed | Next Signal | Lights | Strip | Description |
|--------|-------|-------------|--------|-------|-------------|
| **S1** | 0 | - | L3: RED | OFF | STOP |
| **S2** | Vmax | Vmax | L1: GREEN | OFF | Full speed ahead |
| **S3** | Vmax | 100 | L1: GREEN *blink* | OFF | Vmax now, 100 next |
| **S4** | Vmax | 40/60 | L2: YELLOW *blink* | OFF | Vmax now, slow next |
| **S5** | Vmax | Stop | L1 G + L2 Y + L4 Y | OFF | Vmax, prepare to stop |
| **S6** | 100 | Vmax | L4: YELLOW | GREEN | 100 now, Vmax next |
| **S7** | 100 | 100 | L1 G *blink* + L4 Y | GREEN | Continue 100 |
| **S8** | 100 | 40/60 | L2 Y *blink* + L4 Y | GREEN | 100, slow down next |
| **S9** | 100 | Stop | L2 Y + L4 Y | YELLOW | 100, prepare to stop |

### Main Signals - Page 2

| Signal | Speed | Next Signal | Lights | Strip | Description |
|--------|-------|-------------|--------|-------|-------------|
| **S10** | 40 | Vmax | L1 G + L2 Y | OFF | 40 now, Vmax next |
| **S10a** | 60 | Vmax | L1 G + L4 Y | OFF | 60 now, Vmax next |
| **S11** | 40 | 100 | L2: YELLOW *blink* | YELLOW | 40 now, 100 next |
| **S11a** | 60 | 100 | L4: YELLOW *blink* | YELLOW | 60 now, 100 next |
| **S12** | 40 | 40/60 | L1 G *blink* + L2 Y | YELLOW | 40 with caution |
| **S12a** | 60 | 40/60 | L1 G *blink* + L4 Y | YELLOW | 60 with caution |
| **S13** | 40 | Stop | L2: YELLOW | YELLOW | 40, prepare to stop |
| **S13a** | 60 | Stop | L4: YELLOW | YELLOW | 60, prepare to stop |

### Shunting Signal

| Signal | Speed | Use | Lights | Strip |
|--------|-------|-----|--------|-------|
| **Sz** | 40/20 | Shunting | L3 RED + L5 WHITE *blink* | OFF |

### Light Strip Color Logic

- **GREEN strip** = Train at 100 km/h (S6, S7, S8)
- **YELLOW strip** = Train at 40/60 km/h or slowing (S9, S11-S13a)  
- **OFF (black)** = STOP or no strip needed (S1-S5, S10-S10a, Sz)

---

**For visual quick start, see**: `START_HERE.txt`

