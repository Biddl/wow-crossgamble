-- CrossGamble_State.lua
-- Central mutable state for the session

CrossGamble.session = {
    state           = CrossGamble.STATE.IDLE,
    isLeader        = false,
    leaderName      = nil,

    -- Config
    goldPerRound    = 100,
    gameMode        = CrossGamble.GAMEMODE.ROLL_DIFF,

    -- Participants: { ["Name-Realm"] = { accepted=bool, rolled=false, rollValue=nil } }
    participants    = {},

    currentRound    = 0,

    -- votes: { ["Name-Realm"] = "NEXT" | "END" }  — reset each between-rounds phase
    votes           = {},

    -- roundHistory: array of { round=N, rolls={...}, winner, loser, debt }
    roundHistory    = {},

    -- netDebt[A][B] = X means A owes B X gold
    netDebt         = {},

    -- payout confirmations: only creditors confirm receipt
    payout          = {
        confirmations = {}, -- [creditorName] = true
    },

    -- event config for this session
    events          = {
        double = { enabled = false, chance = 10.00 },
    },

    -- active event state (e.g., double or nothing)
    event           = nil,

    -- deathroll state
    deathroll       = nil,

    -- pending sound for last round (resolved after event logic)
    soundPending    = nil,
}

function CrossGamble.ResetSession()
    local s = CrossGamble.session
    s.state         = CrossGamble.STATE.IDLE
    s.isLeader      = false
    s.leaderName    = nil
    s.goldPerRound  = 100
    s.gameMode      = CrossGamble.GAMEMODE.ROLL_DIFF
    s.participants  = {}
    s.currentRound  = 0
    s.votes         = {}
    s.roundHistory  = {}
    s.netDebt       = {}
    s.payout        = { confirmations = {} }
    s.events        = { double = { enabled = false, chance = 10.00 } }
    s.event         = nil
    s.deathroll     = nil
    s.soundPending  = nil
end

-- Add or reset a participant entry
function CrossGamble.AddParticipant(name)
    if not CrossGamble.session.participants[name] then
        CrossGamble.session.participants[name] = {
            accepted    = false,
            rolled      = false,
            rollValue   = nil,
        }
    end
end

-- Update net debt table after a round result
-- loser owes winner `amount` gold
function CrossGamble.AddDebt(loser, winner, amount)
    if loser == winner or amount <= 0 then return end
    local nd = CrossGamble.session.netDebt

    -- Ensure tables exist
    nd[loser]           = nd[loser]  or {}
    nd[winner]          = nd[winner] or {}
    nd[loser][winner]   = nd[loser][winner] or 0
    nd[winner][loser]   = nd[winner][loser] or 0

    -- Apply: loser owes winner more, or cancels existing debt
    local owedByLoserToWinner   = nd[loser][winner]
    local owedByWinnerToLoser   = nd[winner][loser]

    if owedByWinnerToLoser > 0 then
        -- winner already owed loser something – net it off
        if amount >= owedByWinnerToLoser then
            nd[winner][loser] = 0
            nd[loser][winner] = owedByLoserToWinner + (amount - owedByWinnerToLoser)
        else
            nd[winner][loser] = owedByWinnerToLoser - amount
        end
    else
        nd[loser][winner] = owedByLoserToWinner + amount
    end
end

-- Archive the current finished session into SavedVariables
function CrossGamble.ArchiveSession()
    local s = CrossGamble.session

    -- Initialise DB
    CrossGambleDB = CrossGambleDB or {}
    CrossGambleDB.sessionHistory = CrossGambleDB.sessionHistory or {}

    -- Build final debt list from current netDebt
    local debts = CrossGamble.GetNetDebtList()  -- { debtor, creditor, amount }

    -- Store participant names so Balance tab can count all-tie sessions too
    local participants = {}
    for name, p in pairs(s.participants) do
        if p.accepted then
            table.insert(participants, name)
        end
    end

    -- Timestamp: "YYYY-MM-DD HH:MM"
    local t = C_DateAndTime.GetCurrentCalendarTime()
    local timestamp = string.format("%04d-%02d-%02d %02d:%02d",
        t.year, t.month, t.monthDay, t.hour, t.minute)

    local record = {
        timestamp    = timestamp,
        leader       = s.leaderName or "Unknown",
        rounds       = s.currentRound,   -- actual rounds played
        gold         = s.goldPerRound,
        mode         = s.gameMode or CrossGamble.GAMEMODE.ROLL_DIFF,
        debts        = debts,
        participants = participants,
    }

    table.insert(CrossGambleDB.sessionHistory, record)

    -- Cap history at 50 entries to avoid bloat
    while #CrossGambleDB.sessionHistory > 50 do
        table.remove(CrossGambleDB.sessionHistory, 1)
    end
end
function CrossGamble.GetNetDebtList()
    local list = {}
    local nd = CrossGamble.session.netDebt
    local seen = {}

    for debtor, creditors in pairs(nd) do
        for creditor, amount in pairs(creditors) do
            if amount > 0 then
                local key = debtor < creditor and (debtor.."|"..creditor) or (creditor.."|"..debtor)
                if not seen[key] then
                    seen[key] = true
                    table.insert(list, { debtor = debtor, creditor = creditor, amount = amount })
                end
            end
        end
    end

    table.sort(list, function(a, b)
        return a.amount > b.amount
    end)
    return list
end
