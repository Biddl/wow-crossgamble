-- CrossGamble_Core.lua
-- Addon initialization, event registration, minimap button

local eventFrame = CreateFrame("Frame", "CrossGambleEventFrame", UIParent)

-- ───────────────────────────────────────────────
-- Minimap / Toolbar Button
-- ───────────────────────────────────────────────

local minimapBtn

function CrossGamble:InitMinimap()
    local LDB = LibStub("LibDataBroker-1.1")
    local LDBIcon = LibStub("LibDBIcon-1.0")

    -- Create the LDB object
    local minimapLDB = LDB:NewDataObject("CrossGambleIcon", {
        type = "data source",
        text = "CrossGamble",
        icon = "Interface\\Icons\\INV_Misc_Coin_01",  -- your icon
        OnClick = function(_, button)
            if button == "LeftButton" then
                CrossGamble.UI_Toggle()
            end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("CrossGamble")
            tooltip:AddLine("Click to open the gambling panel")
        end,
    })

    -- Register with LibDBIcon using saved variables table
    LDBIcon:Register("CrossGambleIcon", minimapLDB, CrossGambleDB.minimap or {})

    -- Optional: hide/show toggle function
    function CrossGamble:ToggleMinimap()
        if CrossGambleDB.minimap.hide then
            LDBIcon:Show("CrossGambleIcon")
            CrossGambleDB.minimap.hide = false
        else
            LDBIcon:Hide("CrossGambleIcon")
            CrossGambleDB.minimap.hide = true
        end
    end
end

-- ───────────────────────────────────────────────
-- Event Handlers
-- ───────────────────────────────────────────────

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("CHAT_MSG_ADDON")
eventFrame:RegisterEvent("CHAT_MSG_SYSTEM")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("PLAYER_LOGOUT")

eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local addonName = ...
        if addonName == "CrossGamble" then
            CrossGamble.OnLoad()
        end

    elseif event == "CHAT_MSG_ADDON" then
        local prefix, message, channel, sender = ...
        CrossGamble.OnAddonMessage(prefix, message, channel, sender)

    elseif event == "CHAT_MSG_SYSTEM" then
        local msg = ...
        CrossGamble.OnChatMessage(msg)

    elseif event == "GROUP_ROSTER_UPDATE" then
        CrossGamble.OnGroupRosterUpdate()

    elseif event == "PLAYER_LOGOUT" then
        CrossGamble.OnLogout()
    end
end)

-- ───────────────────────────────────────────────
-- Addon load
-- ───────────────────────────────────────────────

function CrossGamble.OnLoad()
    CrossGamble.RegisterComm()
    CrossGamble:InitMinimap()

    -- Initialise SavedVariables
    CrossGambleDB = CrossGambleDB or {}
    CrossGambleDB.sessionHistory = CrossGambleDB.sessionHistory or {}
    CrossGamble.EnsureAccountCharacter()

    -- Slash commands
    SLASH_CROSSGAMBLE1 = "/cg"
    SLASH_CROSSGAMBLE2 = "/crossgamble"
    SlashCmdList["CROSSGAMBLE"] = function(msg)
        local cmd = msg:lower():match("^(%S*)")
        if cmd == "hide" then
            CrossGamble.UI_Hide()
        elseif cmd == "help" then
            CrossGamble.PrintHelp()
        else
            CrossGamble.UI_Toggle()
        end
    end

    CrossGamble.UI_ShowMessage("Loaded! Click the minimap button or type /cg")
end

function CrossGamble.OnGroupRosterUpdate()
    -- If we're waiting and the group dissolved, cancel
    local s = CrossGamble.session
    if s.state == CrossGamble.STATE.WAITING or s.state == CrossGamble.STATE.ACTIVE then
        if GetNumGroupMembers() < 2 then
            CrossGamble.UI_ShowMessage("Group disbanded – session cancelled.")
            CrossGamble.ResetSession()
            CrossGamble.UI_RefreshMain()
        end
    end
end

function CrossGamble.OnLogout()
    -- Nothing to persist; CrossGambleDB is available if needed later
end

function CrossGamble.PrintHelp()
    CrossGamble.UI_ShowMessage("Commands: /cg  |  /cg hide  |  /cg reset  |  /cg help")
    CrossGamble.UI_ShowMessage("Open the panel, configure rounds & gold, then Start Session.")
    CrossGamble.UI_ShowMessage("Others in your party need CrossGamble installed to participate.")
end
