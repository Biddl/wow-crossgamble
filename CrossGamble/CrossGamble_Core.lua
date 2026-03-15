-- CrossGamble_Core.lua
-- Addon initialization, event registration, minimap button

local eventFrame = CreateFrame("Frame", "CrossGambleEventFrame", UIParent)

-- ───────────────────────────────────────────────
-- Minimap / Toolbar Button
-- ───────────────────────────────────────────────

local minimapBtn

local function CreateMinimapButton()
    if minimapBtn then return end

    minimapBtn = CreateFrame("Button", "CrossGambleMinimapButton", Minimap)
    minimapBtn:SetSize(32, 32)
    minimapBtn:SetFrameStrata("MEDIUM")
    minimapBtn:SetFrameLevel(8)

    -- Circular backdrop
    local bg = minimapBtn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(32, 32)
    bg:SetAllPoints()
    bg:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    -- Icon
    local icon = minimapBtn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 0)
    -- Use a coin/gold bag icon available in base WoW
    icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
    minimapBtn.icon = icon

    -- Highlight
    local hi = minimapBtn:CreateTexture(nil, "HIGHLIGHT")
    hi:SetSize(32, 32)
    hi:SetAllPoints()
    hi:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    hi:SetBlendMode("ADD")

    -- Tooltip
    minimapBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("CrossGamble", 1, 0.84, 0)
        GameTooltip:AddLine("Click to open the gambling panel", 1, 1, 1)
        GameTooltip:Show()
    end)
    minimapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    minimapBtn:SetScript("OnClick", function(self, btn)
        if btn == "LeftButton" then
            CrossGamble.UI_Toggle()
        end
    end)

    -- Position on minimap edge
    local angle = math.rad(220)
    local radius = 80
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER",
        radius * math.cos(angle),
        radius * math.sin(angle))

    -- Allow dragging around the minimap
    minimapBtn:RegisterForDrag("LeftButton")
    minimapBtn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function(self)
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale  = UIParent:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local dx, dy = cx - mx, cy - my
            local a = math.atan2(dy, dx)
            self:SetPoint("CENTER", Minimap, "CENTER",
                radius * math.cos(a),
                radius * math.sin(a))
        end)
    end)
    minimapBtn:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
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
    CreateMinimapButton()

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
