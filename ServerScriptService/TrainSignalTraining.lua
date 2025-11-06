-- Train Signal Training System
-- Server-side module for training and certification features

local TrainSignalTraining = {}

-- Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Get Ranks module
local TrainSignalRanks = require(ServerScriptService:WaitForChild("TrainSignalRanks"))

-- Constants
local TRAINING_CONFIG = {
    RequiredScore = 80, -- Percentage needed to pass
    MaxAttempts = 3,    -- Maximum attempts per session
    CooldownTime = 3600, -- 1 hour between attempts
    QuestionTime = 30,   -- Seconds per question
    CertificationDuration = math.huge, -- Permanent until revoked
    XPRewards = {
        COMPLETION = 50,    -- Base XP for completing training
        PERFECT_SCORE = 25, -- Additional XP for 100% score
        FIRST_TRY = 25,    -- Additional XP for passing on first attempt
        PER_CORRECT = 5     -- XP per correct answer
    }
}

-- Training session states
local trainingSessions = {
    -- [userId] = {
    --     isActive = bool,
    --     startTime = timestamp,
    --     score = number,
    --     attempts = number,
    --     lastAttempt = timestamp,
    --     currentQuestion = number,
    --     answers = {},
    --     instructor = userId
    -- }
}

-- Certification states
local certifications = {
    -- [userId] = {
    --     certified = bool,
    --     certifiedAt = timestamp,
    --     expiresAt = timestamp,
    --     certifiedBy = userId,
    --     level = number,
    --     permissions = {permissions table}
    -- }
}

-- Training questions database
local trainingQuestions = {
    {
        question = "What does a red signal (Light3) indicate?",
        options = {
            "Continue at maximum speed",
            "Stop and wait for signal change",
            "Proceed with caution",
            "Change tracks immediately"
        },
        correctAnswer = 2,
        explanation = "A red signal (Light3) always means STOP and wait for the signal to change."
    },
    {
        question = "When is the shunting signal used?",
        options = {
            "For maximum speed operations",
            "When approaching a station",
            "For slow speed maneuvering and coupling operations",
            "During emergency stops"
        },
        correctAnswer = 3,
        explanation = "The shunting signal (Light3 red + Light5 blinking white) is used for slow speed maneuvering and coupling operations."
    },
    {
        question = "What does a double yellow signal indicate?",
        options = {
            "Stop immediately",
            "Proceed at maximum speed",
            "Expect two signals at danger ahead",
            "Change tracks immediately"
        },
        correctAnswer = 3,
        explanation = "Double yellow (Light2 and Light4 yellow) indicates to expect two signals at danger ahead."
    },
    -- Add more questions as needed
}

-- Create RemoteEvents for training system
local trainingEvent = ReplicatedStorage:FindFirstChild("TrainSignalTraining")
if not trainingEvent then
    trainingEvent = Instance.new("RemoteEvent")
    trainingEvent.Name = "TrainSignalTraining"
    trainingEvent.Parent = ReplicatedStorage
end

-- Start a training session
function TrainSignalTraining.StartSession(student, instructor)
    if not student or not instructor then return false, "Invalid players" end
    
    local userId = student.UserId
    -- Check cooldown
    if trainingSessions[userId] and trainingSessions[userId].lastAttempt then
        local elapsed = tick() - trainingSessions[userId].lastAttempt
        if elapsed < TRAINING_CONFIG.CooldownTime then
            return false, string.format("Must wait %d minutes between attempts", 
                math.ceil((TRAINING_CONFIG.CooldownTime - elapsed) / 60))
        end
    end
    
    -- Initialize session
    trainingSessions[userId] = {
        isActive = true,
        startTime = tick(),
        score = 0,
        attempts = (trainingSessions[userId] and trainingSessions[userId].attempts or 0) + 1,
        lastAttempt = tick(),
        currentQuestion = 1,
        answers = {},
        instructor = instructor.UserId
    }
    
    -- Send first question
    TrainSignalTraining.SendQuestion(student)
    return true
end

-- Send current question to student
function TrainSignalTraining.SendQuestion(student)
    local session = trainingSessions[student.UserId]
    if not session or not session.isActive then return false end
    
    local question = trainingQuestions[session.currentQuestion]
    if not question then return false end
    
    -- Remove correct answer before sending
    local clientQuestion = {
        question = question.question,
        options = question.options,
        questionNumber = session.currentQuestion,
        totalQuestions = #trainingQuestions
    }
    
    trainingEvent:FireClient(student, "question", clientQuestion)
    return true
end

-- Process answer from student
function TrainSignalTraining.ProcessAnswer(student, questionNumber, answer)
    local session = trainingSessions[student.UserId]
    if not session or not session.isActive then return false end
    
    local question = trainingQuestions[questionNumber]
    if not question then return false end
    
    -- Record answer
    session.answers[questionNumber] = {
        answer = answer,
        correct = answer == question.correctAnswer
    }
    
    -- Move to next question or finish
    if questionNumber >= #trainingQuestions then
        return TrainSignalTraining.FinishSession(student)
    else
        session.currentQuestion = questionNumber + 1
        return TrainSignalTraining.SendQuestion(student)
    end
end

-- Finish training session
function TrainSignalTraining.FinishSession(student)
    local session = trainingSessions[student.UserId]
    if not session then return false end
    
    -- Calculate score
    local correct = 0
    for _, answer in pairs(session.answers) do
        if answer.correct then
            correct = correct + 1
        end
    end
    
    local score = math.floor((correct / #trainingQuestions) * 100)
    session.score = score
    session.isActive = false
    
    -- Check if passed
    local passed = score >= TRAINING_CONFIG.RequiredScore
    
    -- If passed, grant certification and XP rewards
    if passed then
        -- Base certification
        certifications[student.UserId] = {
            certified = true,
            certifiedAt = tick(),
            expiresAt = tick() + TRAINING_CONFIG.CertificationDuration,
            certifiedBy = session.instructor,
            level = 1,
            permissions = {
                canOperate = true,
                canTrain = false,
                canCertify = false
            }
        }
        
        -- Calculate XP rewards
        local totalXP = TRAINING_CONFIG.XPRewards.COMPLETION
        
        -- Perfect score bonus
        if score == 100 then
            totalXP = totalXP + TRAINING_CONFIG.XPRewards.PERFECT_SCORE
        end
        
        -- First try bonus
        if session.attempts == 1 then
            totalXP = totalXP + TRAINING_CONFIG.XPRewards.FIRST_TRY
        end
        
        -- Per correct answer XP
        totalXP = totalXP + (correct * TRAINING_CONFIG.XPRewards.PER_CORRECT)
        
        -- Award XP through admin system
        TrainSignalRanks.AwardXP(student, totalXP, "Training Completion")
        
        -- Record training completion in admin system
        TrainSignalRanks.CompleteTraining(student, "BASIC")
        
        -- Check for achievements
        TrainSignalRanks.CheckAchievements(student)
    end
    
    -- Send results
    trainingEvent:FireClient(student, "results", {
        score = score,
        passed = passed,
        answers = session.answers,
        questions = trainingQuestions, -- Include full questions with correct answers
        certification = passed and certifications[student.UserId] or nil
    })
    
    return true
end

-- Check if player is certified
function TrainSignalTraining.IsCertified(player)
    if not player then return false end
    
    local cert = certifications[player.UserId]
    if not cert or not cert.certified then return false end
    
    -- Check if certification has expired
    if tick() >= cert.expiresAt then
        cert.certified = false
        return false
    end
    
    return true, cert
end

-- Revoke certification
function TrainSignalTraining.RevokeCertification(player, revokedBy, reason)
    if not player then return false end
    
    local cert = certifications[player.UserId]
    if not cert then return false end
    
    cert.certified = false
    cert.revokedAt = tick()
    cert.revokedBy = revokedBy and revokedBy.UserId or nil
    cert.revokeReason = reason
    
    trainingEvent:FireClient(player, "certification_revoked", {
        reason = reason,
        revokedBy = revokedBy and revokedBy.Name or "System"
    })
    
    return true
end

-- Get training statistics
function TrainSignalTraining.GetStats(player)
    if not player then return nil end
    
    local userId = player.UserId
    local stats = {
        attempts = trainingSessions[userId] and trainingSessions[userId].attempts or 0,
        lastAttempt = trainingSessions[userId] and trainingSessions[userId].lastAttempt or 0,
        bestScore = 0,
        certification = certifications[userId],
        canAttempt = true,
        cooldownRemaining = 0
    }
    
    -- Find best score
    if trainingSessions[userId] then
        stats.bestScore = trainingSessions[userId].score or 0
    end
    
    -- Check if can attempt
    if stats.lastAttempt > 0 then
        local elapsed = tick() - stats.lastAttempt
        if elapsed < TRAINING_CONFIG.CooldownTime then
            stats.canAttempt = false
            stats.cooldownRemaining = TRAINING_CONFIG.CooldownTime - elapsed
        end
    end
    
    return stats
end

-- Listen for client events
trainingEvent.OnServerEvent:Connect(function(player, action, ...)
    if action == "start_training" then
        local instructor = ...
        TrainSignalTraining.StartSession(player, instructor)
    elseif action == "submit_answer" then
        local questionNumber, answer = ...
        TrainSignalTraining.ProcessAnswer(player, questionNumber, answer)
    elseif action == "get_stats" then
        local stats = TrainSignalTraining.GetStats(player)
        trainingEvent:FireClient(player, "stats", stats)
    end
end)

return TrainSignalTraining