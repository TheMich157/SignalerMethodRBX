--[[
    Signal System Configuration Module
    Author: Michal
    Location in Roblox:
    -> ServerScriptService
        -> SignalSystemConfig (ModuleScript)
    
    This module contains all configuration settings for the signal system.
    Must be placed in ServerScriptService as it contains sensitive settings.
]]

local SignalSystemConfig = {
    DEBUG_MODE = true,
    
    -- Signal System Settings
    SIGNAL = {
        DEFAULT_STATE = "STOP",
        POSITION_UPDATE_INTERVAL = 0.1, -- seconds
        MAX_SIGNALS_PER_BLOCK = 4,
        EMERGENCY_TIMEOUT = 30, -- seconds until emergency state auto-clears
        SHUNT_LIGHT_BLINK_INTERVAL = 0.5
    },
    
    -- Train Tracking Settings
    TRACKING = {
        UPDATE_INTERVAL = 0.1,
        POSITION_PRECISION = 0.1, -- meters
        SPEED_PRECISION = 0.1, -- km/h
        COLLISION_DISTANCE = 50, -- meters
        PLATFORM_DETECTION_RANGE = 10 -- meters
    },
    
    -- Weather Settings
    WEATHER = {
        UPDATE_INTERVAL = 60, -- seconds
        STORM_PROBABILITY = 0.1,
        RAIN_PROBABILITY = 0.2,
        CONDITIONS = {
            CLEAR = {
                speedMultiplier = 1.0,
                faultProbability = 0.001
            },
            RAIN = {
                speedMultiplier = 0.8,
                faultProbability = 0.005
            },
            STORM = {
                speedMultiplier = 0.5,
                faultProbability = 0.02
            },
            LIGHTNING = {
                speedMultiplier = 0.3,
                faultProbability = 0.05
            }
        }
    },
    
    -- Maintenance Settings
    MAINTENANCE = {
        ROUTINE_INTERVAL = 24 * 3600, -- Daily
        PREVENTIVE_INTERVAL = 7 * 24 * 3600, -- Weekly
        EMERGENCY_RESPONSE_TIME = 300, -- 5 minutes
        AUTO_SCHEDULE = true,
        MAX_CONCURRENT_MAINTENANCE = 3
    },
    
    -- Fault Settings
    FAULTS = {
        CHECK_INTERVAL = 30, -- seconds
        AUTO_RESOLVE_TIMEOUT = {
            MINOR = 1800, -- 30 minutes
            MODERATE = 3600, -- 1 hour
            MAJOR = 7200 -- 2 hours
        },
        TYPES = {
            MECHANICAL = {
                severity = 3,
                meanTimeToRepair = 3600
            },
            ELECTRICAL = {
                severity = 3,
                meanTimeToRepair = 1800
            },
            SOFTWARE = {
                severity = 2,
                meanTimeToRepair = 900
            },
            CALIBRATION = {
                severity = 1,
                meanTimeToRepair = 600
            }
        }
    },
    
    -- Admin Settings
    ADMIN = {
        MIN_RANK_FOR_MAINTENANCE = 3,
        MIN_RANK_FOR_EMERGENCY = 4,
        MIN_RANK_FOR_CONFIG = 5,
        SESSION_TIMEOUT = 3600,
        LOG_COMMANDS = true
    },
    
    -- Error Handling Settings
    ERROR_HANDLING = {
        MAX_RETRIES = 3,
        RETRY_DELAY = 1, -- seconds
        LOG_ALL_ERRORS = true,
        AUTO_RESOLVE_MINOR = true,
        MINOR_ERROR_TIMEOUT = 3600 -- 1 hour
    },
    
    -- Performance Settings
    PERFORMANCE = {
        MAX_SIGNALS_PER_UPDATE = 100,
        MAX_TRAINS_PER_UPDATE = 50,
        BATCH_PROCESSING = true,
        OPTIMIZATION_LEVEL = 2 -- 1: Low, 2: Medium, 3: High
    },
    
    -- Remote Events
    REMOTE_EVENTS = {
        COMMAND = "TrainSignalCommand",
        STATUS = "TrainSignalStatus",
        FAULT = "TrainSignalFault",
        MAINTENANCE = "TrainSignalMaintenance",
        ADMIN = "TrainSignalAdmin",
        WEATHER = "TrainSignalWeather",
        ERROR = "TrainSignalError"
    }
}

return SignalSystemConfig