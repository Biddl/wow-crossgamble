-- CrossGamble_Constants.lua
-- All constants used across the addon

CrossGamble = CrossGamble or {}

-- Addon metadata
CrossGamble.NAME         = "CrossGamble"
CrossGamble.VERSION      = "0.3.0"
CrossGamble.PREFIX       = "CG12"   -- addon comm channel prefix (max 16 chars)

-- Session states
CrossGamble.STATE = {
    IDLE            = "IDLE",
    WAITING         = "WAITING",        -- waiting for accepts
    ACTIVE          = "ACTIVE",         -- rolling phase
    BETWEEN_ROUNDS  = "BETWEEN_ROUNDS", -- round done, waiting for votes
    PAYOUT_CONFIRM  = "PAYOUT_CONFIRM", -- waiting for gold receipt confirmations
    FINISHED        = "FINISHED",
}

CrossGamble.GAMEMODE = {
    ROLL_DIFF = "ROLL_DIFF",
    DEATHROLL = "DEATHROLL",
}

-- Message types sent over addon channel
CrossGamble.MSG = {
    -- Leader → All
    INVITE          = "INVITE",
    START           = "START",
    NEXT_ROUND      = "NEXT_ROUND",
    SESSION_END     = "SESSION_END",
    CANCEL          = "CANCEL",
    ROUND_RESULT    = "ROUND_RESULT",
    SESSION_RESET   = "SESSION_RESET",  -- kept for backward compat, no longer sent
    PAYOUT_START    = "PAYOUT_START",
    VERSION_CHECK   = "VERSION_CHECK",
    VERSION_MISMATCH= "VERSION_MISMATCH",
    EVENT_TRIGGER   = "EVENT_TRIGGER",
    EVENT_RESULT    = "EVENT_RESULT",

    -- Member → All
    ACCEPT          = "ACCEPT",
    DECLINE         = "DECLINE",
    ROLL_RESULT     = "ROLL_RESULT",
    VOTE            = "VOTE",   -- payload: "playerName|NEXT" or "playerName|END"
    PAYOUT_CONFIRM  = "PAYOUT_CONFIRM",
}

-- UI colours
CrossGamble.COLOR = {
    GOLD    = "|cFFFFD700",
    GREEN   = "|cFF00FF00",
    RED     = "|cFFFF4444",
    BLUE    = "|cFF66AAFF",
    WHITE   = "|cFFFFFFFF",
    GREY    = "|cFFAAAAAA",
    ORANGE  = "|cFFFF8C00",
    RESET   = "|r",
}

-- UI sizing
CrossGamble.UI = {
    MAIN_W      = 520,
    MAIN_H      = 680,
    TAB_H       = 28,
    ROW_H       = 20,
    PADDING     = 10,
}
