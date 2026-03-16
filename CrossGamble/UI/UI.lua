-- CrossGamble_UI.lua
-- Tabs: Play | Sessions | Balance

local UI = CrossGamble.UI
local doublePopup

-- ───────────────────────────────────────────────
-- Helpers
-- ───────────────────────────────────────────────

local function ColorText(color, text)
    return color .. tostring(text) .. CrossGamble.COLOR.RESET
end

local function MakeButton(parent, w, h, label, onClick)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(w, h)
    btn:SetText(label)
    btn:SetScript("OnClick", onClick)
    return btn
end

local function MakeEditBox(parent, w, h, numeric)
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetSize(w, h)
    eb:SetAutoFocus(false)
    if numeric then eb:SetNumeric(true) end
    eb:SetMaxLetters(8)
    return eb
end

local function MakeScrollArea(parent, w, h)
    local sf = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    sf:SetSize(w, h)

    -- Move the scrollbar to sit INSIDE the right edge of the scroll frame
    -- UIPanelScrollFrameTemplate attaches it outside by default
    local bar = sf.ScrollBar
    if bar then
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT",    sf, "TOPRIGHT",    -2, -16)
        bar:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", -2,  16)
    end

    local inner = CreateFrame("Frame", nil, sf)
    -- Inner content width leaves room for the scrollbar (16px) + 2px gap on right
    inner:SetSize(w - 20, 10)
    sf:SetScrollChild(inner)
    return sf, inner
end

local function MakeDivider(parent, yOffset)
    local d = parent:CreateTexture(nil, "ARTWORK")
    d:SetColorTexture(0.5, 0.42, 0.1, 0.7)
    d:SetHeight(1)
    d:SetPoint("TOPLEFT",  parent, "TOPLEFT",  10, yOffset)
    d:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -10, yOffset)
    return d
end

-- ───────────────────────────────────────────────
-- Confirmation popup (shared)
-- ───────────────────────────────────────────────

local confirmPopup

local function ShowConfirmPopup(title, body, onConfirm)
    if not confirmPopup then
        confirmPopup = CreateFrame("Frame", "CrossGambleConfirmPopup", UIParent,
                                   "BasicFrameTemplateWithInset")
        confirmPopup:SetSize(320, 150)
        confirmPopup:SetPoint("CENTER", 0, 60)
        confirmPopup:SetMovable(true)
        confirmPopup:EnableMouse(true)
        confirmPopup:RegisterForDrag("LeftButton")
        confirmPopup:SetScript("OnDragStart", confirmPopup.StartMoving)
        confirmPopup:SetScript("OnDragStop",  confirmPopup.StopMovingOrSizing)
        confirmPopup:SetClampedToScreen(true)
        confirmPopup:SetFrameStrata("TOOLTIP")

        confirmPopup.body = confirmPopup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        confirmPopup.body:SetPoint("TOP", confirmPopup, "TOP", 0, -38)
        confirmPopup.body:SetWidth(290)
        confirmPopup.body:SetJustifyH("CENTER")

        confirmPopup.yesBtn = MakeButton(confirmPopup, 110, 28, "Confirm", function()
            if confirmPopup.onConfirm then confirmPopup.onConfirm() end
            confirmPopup:Hide()
        end)
        confirmPopup.yesBtn:SetPoint("BOTTOMLEFT", confirmPopup, "BOTTOMLEFT", 20, 14)

        confirmPopup.noBtn = MakeButton(confirmPopup, 110, 28, "Cancel", function()
            confirmPopup:Hide()
        end)
        confirmPopup.noBtn:SetPoint("BOTTOMRIGHT", confirmPopup, "BOTTOMRIGHT", -20, 14)
    end
    if confirmPopup.TitleText then confirmPopup.TitleText:SetText(title) end
    confirmPopup.body:SetText(body)
    confirmPopup.onConfirm = onConfirm
    confirmPopup:Show()
end

-- ───────────────────────────────────────────────
-- Main window
-- ───────────────────────────────────────────────

local mainFrame
local bodyFrame
local tabs    = {}
local tabBtns = {}
local currentTab = 1

function CrossGamble.UI_Build()
    if mainFrame then return end

    mainFrame = CreateFrame("Frame", "CrossGambleMainFrame", UIParent,
                            "BasicFrameTemplateWithInset")
    mainFrame:SetSize(UI.MAIN_W, UI.MAIN_H)
    mainFrame:SetPoint("CENTER")
    mainFrame:SetMovable(true)
    mainFrame:EnableMouse(true)
    mainFrame:RegisterForDrag("LeftButton")
    mainFrame:SetScript("OnDragStart", mainFrame.StartMoving)
    mainFrame:SetScript("OnDragStop",  mainFrame.StopMovingOrSizing)
    mainFrame:SetClampedToScreen(true)
    mainFrame:SetFrameStrata("DIALOG")
    mainFrame:Hide()

    if mainFrame.TitleText then
        mainFrame.TitleText:SetText("CrossGamble  v" .. CrossGamble.VERSION)
    end

    bodyFrame = CreateFrame("Frame", nil, mainFrame)
    bodyFrame:SetPoint("TOPLEFT",     mainFrame, "TOPLEFT",      8, -26)
    bodyFrame:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -8,   8)

    CrossGamble.UI_BuildTabButtons()
    CrossGamble.UI_BuildPlayTab()
    CrossGamble.UI_BuildSummaryTab()
    CrossGamble.UI_BuildBalanceTab()

    CrossGamble.UI_SelectTab(1)
end

function CrossGamble.UI_Show()
    CrossGamble.UI_Build()
    mainFrame:Show()
    CrossGamble.UI_RefreshMain()
end

function CrossGamble.UI_Hide()
    if mainFrame then mainFrame:Hide() end
end

function CrossGamble.UI_Toggle()
    CrossGamble.UI_Build()
    if mainFrame:IsShown() then
        mainFrame:Hide()
    else
        mainFrame:Show()
        CrossGamble.UI_RefreshMain()
    end
end

-- ───────────────────────────────────────────────
-- Tab buttons
-- ───────────────────────────────────────────────

local TAB_LABELS = { "Play", "Session History", "Balance" }
local TAB_W, TAB_H = 168, 26  -- 3 × 168 = 504 = bodyFrame width (MAIN_W 520 - 2×8 margins)

function CrossGamble.UI_BuildTabButtons()
    for i, label in ipairs(TAB_LABELS) do
        local btn = CreateFrame("Button", "CrossGambleTabBtn" .. i, bodyFrame)
        btn:SetSize(TAB_W, TAB_H)
        btn:SetPoint("TOPLEFT", bodyFrame, "TOPLEFT", (i - 1) * (TAB_W + 2), 0)

        local bg = btn:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.12, 0.10, 0.04, 0.95)

        local hi = btn:CreateTexture(nil, "HIGHLIGHT")
        hi:SetAllPoints()
        hi:SetColorTexture(0.9, 0.75, 0.1, 0.18)

        local sel = btn:CreateTexture(nil, "ARTWORK")
        sel:SetAllPoints()
        sel:SetColorTexture(0.9, 0.75, 0.1, 0.28)
        sel:Hide()
        btn.selTex = sel

        local line = btn:CreateTexture(nil, "OVERLAY")
        line:SetSize(TAB_W, 2)
        line:SetPoint("BOTTOM", btn, "BOTTOM", 0, 0)
        line:SetColorTexture(1, 0.82, 0.1, 1)
        line:Hide()
        btn.line = line

        local lbl = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        lbl:SetAllPoints()
        lbl:SetJustifyH("CENTER")
        lbl:SetText(label)

        local idx = i
        btn:SetScript("OnClick", function() CrossGamble.UI_SelectTab(idx) end)
        tabBtns[i] = btn

        local content = CreateFrame("Frame", nil, bodyFrame)
        content:SetPoint("TOPLEFT",     bodyFrame, "TOPLEFT",      0, -(TAB_H + 4))
        content:SetPoint("BOTTOMRIGHT", bodyFrame, "BOTTOMRIGHT",  0,  0)
        content:Hide()
        tabs[i] = content
    end
end

function CrossGamble.UI_SelectTab(id)
    currentTab = id
    for i = 1, #TAB_LABELS do
        tabs[i]:SetShown(i == id)
        tabBtns[i].selTex:SetShown(i == id)
        tabBtns[i].line:SetShown(i == id)
    end
end

-- ───────────────────────────────────────────────
-- Tab 1 – Play  (Setup panel + Round panel, swapped by state)
-- ───────────────────────────────────────────────

local pw = {}   -- play widgets

function CrossGamble.UI_BuildPlayTab()
    local f = tabs[1]

    -- ══ SETUP PANEL (shown when IDLE or WAITING) ══════════════════
    pw.setupPanel = CreateFrame("Frame", nil, f)
    pw.setupPanel:SetAllPoints(f)

    local title = pw.setupPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 10, -8)
    title:SetText(ColorText(CrossGamble.COLOR.GOLD, "CrossGamble"))

    pw.statusLbl = pw.setupPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pw.statusLbl:SetPoint("TOPLEFT", 10, -32)
    pw.statusLbl:SetText("Status: Idle")

    MakeDivider(pw.setupPanel, -52)

    -- Gamemode toggle + Max Roll
    local mLbl = pw.setupPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    mLbl:SetPoint("TOPLEFT", 10, -62)
    mLbl:SetText("Gamemode:")

    pw.modeRollDiffBtn = MakeButton(pw.setupPanel, 120, 22, "Roll difference", function()
        CrossGamble.UI_SetGamemode(CrossGamble.GAMEMODE.ROLL_DIFF, true)
    end)
    pw.modeRollDiffBtn:SetPoint("LEFT", mLbl, "RIGHT", 6, 0)

    pw.modeDeathrollBtn = MakeButton(pw.setupPanel, 90, 22, "Deathroll", function()
        CrossGamble.UI_SetGamemode(CrossGamble.GAMEMODE.DEATHROLL, true)
    end)
    pw.modeDeathrollBtn:SetPoint("LEFT", pw.modeRollDiffBtn, "RIGHT", 6, 0)

    local gLbl = pw.setupPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    gLbl:SetPoint("TOPLEFT", 320, -62)
    gLbl:SetText("Max Roll (gold):")

    pw.goldEB = MakeEditBox(pw.setupPanel, 80, 22, true)
    pw.goldEB:SetPoint("LEFT", gLbl, "RIGHT", 8, 0)
    pw.goldEB:SetText("100")

    -- Events section
    pw.eventsHeader = pw.setupPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pw.eventsHeader:SetPoint("TOPLEFT", 10, -98)
    pw.eventsHeader:SetText(ColorText(CrossGamble.COLOR.BLUE, "Events"))

    pw.eventDoubleCheck = CreateFrame("CheckButton", nil, pw.setupPanel, "ChatConfigCheckButtonTemplate")
    pw.eventDoubleCheck:SetPoint("TOPLEFT", 10, -120)
    pw.eventDoubleCheck:SetSize(20, 20)
    pw.eventDoubleCheck:SetChecked(false)

    pw.eventDoubleLabel = pw.setupPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pw.eventDoubleLabel:SetPoint("LEFT", pw.eventDoubleCheck, "RIGHT", 6, 0)
    pw.eventDoubleLabel:SetText("Double or Nothing")

    pw.eventChanceLbl = pw.setupPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pw.eventChanceLbl:SetPoint("LEFT", pw.eventDoubleLabel, "RIGHT", 12, 0)
    pw.eventChanceLbl:SetText("Chance %:")

    pw.eventDoubleChance = MakeEditBox(pw.setupPanel, 70, 22, false)
    pw.eventDoubleChance:SetPoint("LEFT", pw.eventChanceLbl, "RIGHT", 6, 0)
    pw.eventDoubleChance:SetText("10.00")

    -- Start / Cancel
    pw.startBtn = MakeButton(pw.setupPanel, 155, 28, "Start Session",
        CrossGamble.OnStartSessionClick)
    pw.startBtn:SetPoint("TOPLEFT", 10, -154)

    pw.cancelBtn = MakeButton(pw.setupPanel, 140, 28, "Cancel Session",
        CrossGamble.OnCancelSessionClick)
    pw.cancelBtn:SetPoint("LEFT", pw.startBtn, "RIGHT", 8, 0)
    pw.cancelBtn:Hide()

    MakeDivider(pw.setupPanel, -190)

    local pHdr = pw.setupPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pHdr:SetPoint("TOPLEFT", 10, -198)
    pHdr:SetText(ColorText(CrossGamble.COLOR.BLUE, "Participants"))

    pw.partScroll, pw.partContent = MakeScrollArea(pw.setupPanel, UI.MAIN_W - 22, 200)
    pw.partScroll:SetPoint("TOPLEFT", 6, -218)
    pw.partRows = {}

    pw.initiateBtn = MakeButton(pw.setupPanel, 200, 32, "Initiate Rounds!",
        CrossGamble.LeaderInitiateRounds)
    pw.initiateBtn:SetPoint("BOTTOM", pw.setupPanel, "BOTTOM", 0, 8)
    pw.initiateBtn:Hide()

    -- ══ ROUND PANEL (shown when ACTIVE or BETWEEN_ROUNDS) ═════════
    pw.roundPanel = CreateFrame("Frame", nil, f)
    pw.roundPanel:SetAllPoints(f)
    pw.roundPanel:Hide()

    -- ── Top bar: Round N  |  Max Roll ──
    pw.roundHdr = pw.roundPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    pw.roundHdr:SetPoint("TOPLEFT", pw.roundPanel, "TOPLEFT", 10, -10)
    pw.roundHdr:SetText("Round —")

    pw.potLbl = pw.roundPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pw.potLbl:SetPoint("LEFT", pw.roundHdr, "RIGHT", 16, 0)
    pw.potLbl:SetText("Max Roll: —")

    -- ?????? Section 1: Roll Status ??????
    MakeDivider(pw.roundPanel, -36)

    local sHdr = pw.roundPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    sHdr:SetPoint("TOPLEFT", pw.roundPanel, "TOPLEFT", 10, -44)
    sHdr:SetText(ColorText(CrossGamble.COLOR.BLUE, "Roll Status"))

    pw.rollScroll, pw.rollContent = MakeScrollArea(pw.roundPanel, UI.MAIN_W - 22, 90)
    pw.rollScroll:SetPoint("TOPLEFT", pw.roundPanel, "TOPLEFT", 6, -64)
    pw.rollRows = {}

    -- ?????? Section 2: Previous Rounds ??????
    MakeDivider(pw.roundPanel, -164)

    local prevHdr = pw.roundPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    prevHdr:SetPoint("TOPLEFT", pw.roundPanel, "TOPLEFT", 10, -172)
    prevHdr:SetText(ColorText(CrossGamble.COLOR.BLUE, "Previous Rounds"))

    pw.prevScroll, pw.prevContent = MakeScrollArea(pw.roundPanel, UI.MAIN_W - 22, 130)
    pw.prevScroll:SetPoint("TOPLEFT", pw.roundPanel, "TOPLEFT", 6, -192)
    pw.prevRows = {}

    -- ?????? Section 3: Session Standings ??????
    MakeDivider(pw.roundPanel, -332)

    pw.standHdr = pw.roundPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pw.standHdr:SetPoint("TOPLEFT", pw.roundPanel, "TOPLEFT", 10, -340)
    pw.standHdr:SetText(ColorText(CrossGamble.COLOR.BLUE, "Session Standings"))

    -- Scroll area: leave 6px left margin, 6px right margin; scrollbar sits inside right edge
    pw.standScroll, pw.standContent = MakeScrollArea(pw.roundPanel, UI.MAIN_W - 22, 80)
    pw.standScroll:SetPoint("TOPLEFT", pw.roundPanel, "TOPLEFT", 6, -360)
    pw.standRows = {}

    -- ── Roll instruction (above bottom buttons) ──
    pw.instrLbl = pw.roundPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    pw.instrLbl:SetPoint("BOTTOM", pw.roundPanel, "BOTTOM", 0, 52)
    pw.instrLbl:SetWidth(UI.MAIN_W - 40)
    pw.instrLbl:SetJustifyH("CENTER")
    pw.instrLbl:SetText("Type /roll <max> in chat, or press Roll Now!")

    -- ── Roll Now! – bottom center ──
    pw.rollBtn = MakeButton(pw.roundPanel, 200, 36, "Roll Now!", CrossGamble.OnRollButtonClick)
    pw.rollBtn:SetPoint("BOTTOM", pw.roundPanel, "BOTTOM", 0, 10)

    -- ── Vote buttons – bottom center (same position, shown instead of roll btn) ──
    pw.voteStatusLbl = pw.roundPanel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    pw.voteStatusLbl:SetPoint("BOTTOM", pw.roundPanel, "BOTTOM", 0, 52)
    pw.voteStatusLbl:SetWidth(UI.MAIN_W - 30)
    pw.voteStatusLbl:SetJustifyH("CENTER")
    pw.voteStatusLbl:SetText("")
    pw.voteStatusLbl:Hide()

    pw.eventToggleBtn = MakeButton(pw.roundPanel, 220, 26, "Resolving event... (show)", function()
        local s = CrossGamble.session
        if doublePopup and doublePopup:IsShown() then
            doublePopup:Hide()
            if s.event then s.event.uiHidden = true end
        else
            if s.event then s.event.uiHidden = false end
            CrossGamble.UI_ShowDoubleOrNothingPopup()
        end
        CrossGamble.UI_UpdateVoteStatus()
    end)
    pw.eventToggleBtn:SetPoint("BOTTOM", pw.roundPanel, "BOTTOM", 0, 52)
    pw.eventToggleBtn:Hide()

    pw.nextRoundBtn = MakeButton(pw.roundPanel, 190, 36, "Next Round", function()
        CrossGamble.CastVote("NEXT")
    end)
    pw.nextRoundBtn:SetPoint("BOTTOMRIGHT", pw.roundPanel, "BOTTOM", -4, 10)

    pw.endSessionBtn = MakeButton(pw.roundPanel, 190, 36, "End Session", function()
        CrossGamble.CastVote("END")
    end)
    pw.endSessionBtn:SetPoint("BOTTOMLEFT", pw.roundPanel, "BOTTOM", 4, 10)

    -- Vote header label (above buttons)
    pw.voteHdr = pw.roundPanel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    pw.voteHdr:SetPoint("BOTTOM", pw.roundPanel, "BOTTOM", 0, 52)
    pw.voteHdr:SetText(ColorText(CrossGamble.COLOR.BLUE, "Vote"))

    -- vote buttons hidden until between-rounds
    pw.nextRoundBtn:Hide()
    pw.endSessionBtn:Hide()
    pw.voteHdr:Hide()
    pw.eventToggleBtn:Hide()
end

-- ── Play tab update functions ──────────────────

function CrossGamble.UI_UpdateSetupTab()
    if not pw.statusLbl then return end
    local s = CrossGamble.session

    -- Which panel to show
    local inRound = (s.state == CrossGamble.STATE.ACTIVE
                  or s.state == CrossGamble.STATE.BETWEEN_ROUNDS
                  or s.state == CrossGamble.STATE.PAYOUT_CONFIRM)
    local finished = (s.state == CrossGamble.STATE.FINISHED)
    pw.setupPanel:SetShown(not inRound and not finished)
    pw.roundPanel:SetShown(inRound)

    -- Status label
    local col = CrossGamble.COLOR.GREY
    if s.state == CrossGamble.STATE.WAITING        then col = CrossGamble.COLOR.ORANGE
    elseif s.state == CrossGamble.STATE.ACTIVE     then col = CrossGamble.COLOR.GREEN
    elseif s.state == CrossGamble.STATE.BETWEEN_ROUNDS then col = CrossGamble.COLOR.BLUE
    elseif s.state == CrossGamble.STATE.PAYOUT_CONFIRM then col = CrossGamble.COLOR.ORANGE
    elseif s.state == CrossGamble.STATE.FINISHED   then col = CrossGamble.COLOR.GOLD
    end
    local tag = s.isLeader and ("  " .. ColorText(CrossGamble.COLOR.GOLD, "(Leader)")) or ""
    pw.statusLbl:SetText("Status: " .. ColorText(col, s.state) .. tag)

    local idle    = (s.state == CrossGamble.STATE.IDLE)
    local waiting = (s.state == CrossGamble.STATE.WAITING)

    pw.goldEB:SetEnabled(idle)
    pw.startBtn:SetShown(idle)
    pw.cancelBtn:SetShown(not idle and not inRound and not finished)
    pw.initiateBtn:SetShown(waiting and s.isLeader)
    if pw.modeRollDiffBtn and pw.modeDeathrollBtn then
        pw.modeRollDiffBtn:SetEnabled(idle)
        pw.modeDeathrollBtn:SetEnabled(idle)
        local mode = CrossGamble.pendingGameMode or s.gameMode
        CrossGamble.UI_SetGamemode(mode, false)
    end
    local showEvents = (CrossGamble.pendingGameMode or s.gameMode) == CrossGamble.GAMEMODE.ROLL_DIFF
    if pw.eventsHeader then pw.eventsHeader:SetShown(showEvents) end
    if pw.eventDoubleCheck then pw.eventDoubleCheck:SetShown(showEvents) end
    if pw.eventDoubleLabel then pw.eventDoubleLabel:SetShown(showEvents) end
    if pw.eventChanceLbl then pw.eventChanceLbl:SetShown(showEvents) end
    if pw.eventDoubleChance then pw.eventDoubleChance:SetShown(showEvents) end

    -- Participant list
    for _, r in ipairs(pw.partRows) do r:Hide() end
    local y, i = 0, 0
    for name, p in pairs(s.participants) do
        i = i + 1
        local row = pw.partRows[i]
        if not row then
            row = pw.partContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row:SetWidth(UI.MAIN_W - 60)
            pw.partRows[i] = row
        end
        local st = p.accepted
            and ColorText(CrossGamble.COLOR.GREEN, " Accepted")
            or  ColorText(CrossGamble.COLOR.ORANGE, " Pending...")
        row:SetPoint("TOPLEFT", pw.partContent, "TOPLEFT", 4, -y)
        row:SetText(CrossGamble.ShortName(name) .. st)
        row:Show()
        y = y + UI.ROW_H
    end
    pw.partContent:SetHeight(math.max(y, 10))
end

function CrossGamble.UI_ShowDoubleOrNothingPopup()
    local s = CrossGamble.session
    if not s.event or s.event.type ~= "DOUBLE" then
        if doublePopup then doublePopup:Hide() end
        return
    end

    if not doublePopup then
        doublePopup = CreateFrame("Frame", "CrossGambleDoublePopup", UIParent,
                                  "BasicFrameTemplateWithInset")
        doublePopup:SetSize(340, 270)
        doublePopup:SetPoint("CENTER", 0, 120)
        doublePopup:SetMovable(true)
        doublePopup:EnableMouse(true)
        doublePopup:RegisterForDrag("LeftButton")
        doublePopup:SetScript("OnDragStart", doublePopup.StartMoving)
        doublePopup:SetScript("OnDragStop",  doublePopup.StopMovingOrSizing)
        doublePopup:SetScript("OnHide", function()
            local s = CrossGamble.session
            if s.event and (s.event.pending or s.event.waiting) then
                s.event.uiHidden = true
                CrossGamble.UI_UpdateVoteStatus()
            end
        end)
        doublePopup:SetClampedToScreen(true)
        doublePopup:SetFrameStrata("TOOLTIP")
        if doublePopup.TitleText then
            doublePopup.TitleText:SetText("DOUBLE OR NOTHING")
        end

        doublePopup.body = doublePopup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        doublePopup.body:SetPoint("TOP", doublePopup, "TOP", 0, -36)
        doublePopup.body:SetWidth(230)
        doublePopup.body:SetJustifyH("CENTER")
        doublePopup.body:SetText("Roll 1: double your debt\nRoll 2: erase your debt")

        doublePopup.status = doublePopup:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        doublePopup.status:SetPoint("TOP", doublePopup, "TOP", 0, -58)
        doublePopup.status:SetWidth(230)
        doublePopup.status:SetJustifyH("CENTER")

        doublePopup.rollBtn = MakeButton(doublePopup, 140, 28, "Roll 1-2", function()
            RandomRoll(1, 2)
        end)
        doublePopup.rollBtn:SetPoint("BOTTOM", doublePopup, "BOTTOM", 0, 34)

        doublePopup.animTex = doublePopup:CreateTexture(nil, "ARTWORK")
        doublePopup.animTex:SetPoint("TOP", doublePopup, "TOP", 0, -86)
        doublePopup.animTex:SetSize(160, 160)
        doublePopup.animTex:SetTexture("Interface\\AddOns\\CrossGamble\\Assets\\doubleornothing_atlas.tga")
        doublePopup.animTex:Hide()

        doublePopup.animFrame = 0
        doublePopup.animElapsed = 0
        doublePopup.animFps = 20
        doublePopup.animFrames = 155
        doublePopup.animCols = 12
        doublePopup.animRows = 13
        doublePopup.animFrameW = 323
        doublePopup.animFrameH = 315
        doublePopup.animAtlasW = 4096
        doublePopup.animAtlasH = 4096
        doublePopup.animPlaying = false

        doublePopup.barBg = doublePopup:CreateTexture(nil, "BACKGROUND")
        doublePopup.barBg:SetColorTexture(0, 0, 0, 0.4)
        doublePopup.barBg:SetPoint("BOTTOMLEFT", doublePopup, "BOTTOMLEFT", 14, 12)
        doublePopup.barBg:SetPoint("BOTTOMRIGHT", doublePopup, "BOTTOMRIGHT", -14, 12)
        doublePopup.barBg:SetHeight(6)

        doublePopup.barFill = doublePopup:CreateTexture(nil, "ARTWORK")
        doublePopup.barFill:SetColorTexture(1, 0.82, 0.1, 0.9)
        doublePopup.barFill:SetPoint("BOTTOMLEFT", doublePopup.barBg, "BOTTOMLEFT", 0, 0)
        doublePopup.barFill:SetHeight(6)
        doublePopup.barFill:SetWidth(0)

        doublePopup.timerActive = false
        doublePopup.startTime = 0
        doublePopup.duration = 5
        doublePopup:SetScript("OnUpdate", function(self, elapsed)
            if self.animPlaying then
                self.animElapsed = self.animElapsed + elapsed
                local frameAdvance = math.floor(self.animElapsed * self.animFps)
                if frameAdvance > 0 then
                    self.animElapsed = self.animElapsed - (frameAdvance / self.animFps)
                    self.animFrame = (self.animFrame + frameAdvance) % self.animFrames
                    local col = self.animFrame % self.animCols
                    local row = math.floor(self.animFrame / self.animCols)
                    local u1 = (col * self.animFrameW) / self.animAtlasW
                    local v1 = (row * self.animFrameH) / self.animAtlasH
                    local u2 = (col * self.animFrameW + self.animFrameW) / self.animAtlasW
                    local v2 = (row * self.animFrameH + self.animFrameH) / self.animAtlasH
                    self.animTex:SetTexCoord(u1, u2, v1, v2)
                end
            end
            if not self.timerActive then return end
            self.startTime = self.startTime + elapsed
            local p = math.min(self.startTime / self.duration, 1)
            local w = self.barBg:GetWidth() * p
            self.barFill:SetWidth(w)
            if p >= 1 then
                self.timerActive = false
                self:Hide()
                CrossGamble.OnEventDisplayDone()
            end
        end)
    end

    local isLoser = (s.event.loser == CrossGamble.PlayerName())
    doublePopup.rollBtn:SetShown(isLoser and s.event.pending)

    if s.event.pending then
        doublePopup.status:SetText(ColorText(CrossGamble.COLOR.GREY, "Waiting for roll..."))
        doublePopup.animTex:Hide()
        doublePopup.animPlaying = false
        doublePopup.barFill:SetWidth(0)
        doublePopup.timerActive = false
    else
        if s.event.result == "DOUBLE" then
            doublePopup.status:SetText(ColorText(CrossGamble.COLOR.RED, "Debt doubled"))
            doublePopup.animTex:Show()
            doublePopup.animPlaying = true
        elseif s.event.result == "ERASE" then
            doublePopup.status:SetText(ColorText(CrossGamble.COLOR.GREEN, "Debt erased"))
            doublePopup.animTex:Hide()
            doublePopup.animPlaying = false
        else
            doublePopup.status:SetText(ColorText(CrossGamble.COLOR.GREY, "Result: —"))
            doublePopup.animTex:Hide()
            doublePopup.animPlaying = false
        end
        if not doublePopup.timerActive then
            doublePopup.startTime = 0
            doublePopup.timerActive = true
        end
    end

    s.event.uiHidden = false
    s.event.uiInit = true
    doublePopup:Show()
end

function CrossGamble.UI_HideDoubleOrNothingPopup()
    if doublePopup then
        doublePopup.animPlaying = false
        doublePopup.timerActive = false
        doublePopup:Hide()
    end
end

function CrossGamble.UI_GetEventConfig()
    local enabled = pw.eventDoubleCheck and pw.eventDoubleCheck:GetChecked() or false
    local chance = tonumber(pw.eventDoubleChance and pw.eventDoubleChance:GetText() or "") or 0
    if chance < 0.01 then chance = 0.01 end
    if chance > 100.00 then chance = 100.00 end
    if pw.eventDoubleChance then
        pw.eventDoubleChance:SetText(string.format("%.2f", chance))
    end
    return {
        double = { enabled = enabled, chance = chance },
    }
end

function CrossGamble.UI_SetGamemode(mode, updateSession)
    if updateSession then
        CrossGamble.session.gameMode = mode
    end
    CrossGamble.pendingGameMode = mode
    local isRollDiff = (mode == CrossGamble.GAMEMODE.ROLL_DIFF)
    if pw.modeRollDiffBtn then
        pw.modeRollDiffBtn:SetText(isRollDiff and "Roll difference *" or "Roll difference")
    end
    if pw.modeDeathrollBtn then
        pw.modeDeathrollBtn:SetText(not isRollDiff and "Deathroll *" or "Deathroll")
    end
    local showEvents = isRollDiff
    if pw.eventsHeader then pw.eventsHeader:SetShown(showEvents) end
    if pw.eventDoubleCheck then pw.eventDoubleCheck:SetShown(showEvents) end
    if pw.eventDoubleLabel then pw.eventDoubleLabel:SetShown(showEvents) end
    if pw.eventChanceLbl then pw.eventChanceLbl:SetShown(showEvents) end
    if pw.eventDoubleChance then pw.eventDoubleChance:SetShown(showEvents) end
end

function CrossGamble.UI_UpdateWaitingList()
    CrossGamble.UI_UpdateSetupTab()
end

function CrossGamble.UI_ShowRoundScreen(roundNum)
    local s = CrossGamble.session
    CrossGamble.UI_Build()
    mainFrame:Show()
    CrossGamble.UI_SelectTab(1)
    CrossGamble.UI_UpdateSetupTab()

    if s.gameMode == CrossGamble.GAMEMODE.DEATHROLL then
        pw.roundHdr:SetText(ColorText(CrossGamble.COLOR.GOLD, "Deathroll"))
        pw.potLbl:SetText("Base: " .. ColorText(CrossGamble.COLOR.GOLD, s.goldPerRound .. "g"))
    else
        pw.roundHdr:SetText(ColorText(CrossGamble.COLOR.GOLD, "Round " .. roundNum))
        pw.potLbl:SetText("Max Roll: " .. ColorText(CrossGamble.COLOR.GOLD, s.goldPerRound .. "g"))
    end

    local me = s.participants[CrossGamble.PlayerName()]
    local rolling = (s.state == CrossGamble.STATE.ACTIVE)
    local between = (s.state == CrossGamble.STATE.BETWEEN_ROUNDS)

    -- Bottom: roll widgets OR vote widgets, never both
    pw.rollBtn:SetShown(rolling and me and not me.rolled)
    pw.instrLbl:SetShown(rolling)
    pw.nextRoundBtn:SetShown(between)
    pw.endSessionBtn:SetShown(between)
    pw.voteHdr:Hide()  -- not used; voteStatusLbl replaces it
    pw.voteStatusLbl:SetShown(between)

    CrossGamble.UI_UpdateRollStatus()
    CrossGamble.UI_UpdateDeathrollUI()
    CrossGamble.UI_UpdateStandings()
    CrossGamble.UI_RefreshLastRoundResult()
end

function CrossGamble.UI_ShowBetweenRounds()
    CrossGamble.UI_Build()
    mainFrame:Show()
    CrossGamble.UI_SelectTab(1)

    local s = CrossGamble.session
    pw.rollBtn:Hide()
    pw.instrLbl:Hide()

    if s.gameMode == CrossGamble.GAMEMODE.DEATHROLL then
        pw.nextRoundBtn:Hide()
    else
        pw.nextRoundBtn:Show()
    end
    pw.endSessionBtn:Show()
    pw.voteHdr:Hide()    -- shares BOTTOM anchor with instrLbl; tally label serves as the caption
    pw.voteStatusLbl:Show()
    pw.voteStatusLbl:SetText(ColorText(CrossGamble.COLOR.GREY, "Waiting for votes..."))
    if pw.eventToggleBtn then pw.eventToggleBtn:Hide() end

    local myVote = s.votes[CrossGamble.PlayerName()]
    pw.nextRoundBtn:SetEnabled(not myVote)
    pw.endSessionBtn:SetEnabled(not myVote)

    CrossGamble.UI_UpdateVoteStatus()
end

function CrossGamble.UI_UpdateVoteStatus()
    if not pw.voteStatusLbl then return end
    local s = CrossGamble.session
    if s.state ~= CrossGamble.STATE.BETWEEN_ROUNDS then return end

    if s.event and (s.event.pending or s.event.waiting) then
        pw.nextRoundBtn:SetEnabled(false)
        pw.endSessionBtn:SetEnabled(false)
        if pw.voteStatusLbl then pw.voteStatusLbl:Hide() end
        if pw.eventToggleBtn then
            local label = (doublePopup and doublePopup:IsShown())
                and "Resolving event... (hide)"
                or  "Resolving event... (show)"
            pw.eventToggleBtn:SetText(label)
            pw.eventToggleBtn:Show()
        end
        if not s.event.uiHidden and not s.event.uiInit then
            CrossGamble.UI_ShowDoubleOrNothingPopup()
        end
        return
    end
    if pw.eventToggleBtn then pw.eventToggleBtn:Hide() end
    if pw.voteStatusLbl then pw.voteStatusLbl:Show() end

    -- Disable own buttons if voted
    local myVote = s.votes[CrossGamble.PlayerName()]
    pw.nextRoundBtn:SetEnabled(not myVote)
    pw.endSessionBtn:SetEnabled(not myVote)

    -- Build vote tally string
    local nextCount, endCount, totalCount = 0, 0, 0
    for _, p in pairs(s.participants) do
        if p.accepted then totalCount = totalCount + 1 end
    end
    for _, v in pairs(s.votes) do
        if v == "NEXT" then nextCount = nextCount + 1
        elseif v == "END" then endCount = endCount + 1
        end
    end

    local vstr = ColorText(CrossGamble.COLOR.GREEN, nextCount .. " Next")
               .. "  /  "
               .. ColorText(CrossGamble.COLOR.RED, endCount .. " End")
               .. ColorText(CrossGamble.COLOR.GREY, "  (" .. (nextCount + endCount) .. "/" .. totalCount .. " voted)")
    pw.voteStatusLbl:SetText(vstr)
end

function CrossGamble.UI_ShowPayoutConfirmation()
    CrossGamble.UI_Build()
    mainFrame:Show()
    CrossGamble.UI_SelectTab(1)

    pw.rollBtn:Hide()
    pw.instrLbl:Hide()

    pw.nextRoundBtn:Hide()
    pw.endSessionBtn:Hide()
    pw.voteHdr:Hide()
    pw.voteStatusLbl:Show()
    if pw.eventToggleBtn then pw.eventToggleBtn:Hide() end

    CrossGamble.UI_UpdatePayoutStatus()
    CrossGamble.UI_UpdateStandings()
end

function CrossGamble.UI_UpdatePayoutStatus()
    if not pw.voteStatusLbl then return end
    local s = CrossGamble.session
    if s.state ~= CrossGamble.STATE.PAYOUT_CONFIRM then return end

    local targets = CrossGamble.GetPayoutTargets()
    local totalCount, confirmedCount = 0, 0
    local list = CrossGamble.GetNetDebtList()
    for _, entry in ipairs(list) do
        totalCount = totalCount + 1
        local key = entry.debtor .. "|" .. entry.creditor .. "|" .. entry.amount
        if s.payout.confirmations[key] then
            confirmedCount = confirmedCount + 1
        end
    end
    if totalCount == 0 then
        pw.voteStatusLbl:SetText(ColorText(CrossGamble.COLOR.GREY, "No debts to confirm"))
        return
    end

    local vstr = ColorText(CrossGamble.COLOR.GOLD, "Payout confirmations: ")
               .. ColorText(CrossGamble.COLOR.GREEN, confirmedCount)
               .. ColorText(CrossGamble.COLOR.GREY, "/" .. totalCount .. " confirmed")
    pw.voteStatusLbl:SetText(vstr)
end

function CrossGamble.UI_UpdateRollStatus()
    if not pw.rollRows then return end
    local s = CrossGamble.session
    for _, r in ipairs(pw.rollRows) do r:Hide() end
    local y, i = 0, 0
    if s.gameMode == CrossGamble.GAMEMODE.DEATHROLL and s.deathroll then
        if s.deathroll.phase == "ORDER" then
            for name, p in pairs(s.participants) do
                if p.accepted then
                    i = i + 1
                    local row = pw.rollRows[i]
                    if not row then
                        row = pw.rollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                        row:SetWidth(UI.MAIN_W - 60)
                        pw.rollRows[i] = row
                    end
                    local rollStr = p.rolled
                        and ColorText(CrossGamble.COLOR.GREEN, " order roll " .. p.rollValue)
                        or  ColorText(CrossGamble.COLOR.ORANGE, " waiting...")
                    row:SetPoint("TOPLEFT", pw.rollContent, "TOPLEFT", 4, -y)
                    row:SetText(CrossGamble.ShortName(name) .. rollStr)
                    row:Show()
                    y = y + UI.ROW_H
                end
            end
        else
            -- Show actual deathroll sequence
            for ri = #s.deathroll.rollLog, 1, -1 do
                local entry = s.deathroll.rollLog[ri]
                i = i + 1
                local row = pw.rollRows[i]
                if not row then
                    row = pw.rollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row:SetWidth(UI.MAIN_W - 60)
                    pw.rollRows[i] = row
                end
                row:SetPoint("TOPLEFT", pw.rollContent, "TOPLEFT", 4, -y)
                local line = CrossGamble.ShortName(entry.name) .. " rolled " .. entry.val
                if entry.val == 1 then
                    line = ColorText(CrossGamble.COLOR.RED, line .. " (ELIMINATED)")
                else
                    line = ColorText(CrossGamble.COLOR.GOLD, line)
                end
                row:SetText(line)
                row:Show()
                y = y + UI.ROW_H
            end
        end
    else
        for name, p in pairs(s.participants) do
            if p.accepted then
                i = i + 1
                local row = pw.rollRows[i]
                if not row then
                    row = pw.rollContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    row:SetWidth(UI.MAIN_W - 60)
                    pw.rollRows[i] = row
                end
                local rollStr = p.rolled
                    and ColorText(CrossGamble.COLOR.GREEN, " rolled " .. p.rollValue)
                    or  ColorText(CrossGamble.COLOR.ORANGE, " waiting...")
                row:SetPoint("TOPLEFT", pw.rollContent, "TOPLEFT", 4, -y)
                row:SetText(CrossGamble.ShortName(name) .. rollStr)
                row:Show()
                y = y + UI.ROW_H
            end
        end
    end
    pw.rollContent:SetHeight(math.max(y, 10))

    local me = s.participants[CrossGamble.PlayerName()]
    if s.gameMode ~= CrossGamble.GAMEMODE.DEATHROLL then
        if me and me.rolled then pw.rollBtn:Hide() end
    end
end

function CrossGamble.UI_UpdateDeathrollUI()
    local s = CrossGamble.session
    if s.gameMode ~= CrossGamble.GAMEMODE.DEATHROLL then
        pw.instrLbl:SetText("Type /roll <max> in chat, or press Roll Now!")
        pw.rollBtn:SetEnabled(true)
        return
    end
    if not s.deathroll then return end

    pw.rollBtn:Show()
    pw.instrLbl:Show()

    if s.deathroll.phase == "ORDER" then
        pw.instrLbl:SetText("Deathroll order: roll 1-100")
        local me = s.participants[CrossGamble.PlayerName()]
        pw.rollBtn:SetEnabled(me and not me.rolled)
    elseif s.deathroll.phase == "ACTIVE" then
        local current = s.deathroll.order[s.deathroll.currentIndex]
        if current then
            pw.instrLbl:SetText("Deathroll: " .. CrossGamble.ShortName(current)
                .. " rolls 1-" .. s.deathroll.currentMax)
        end
        pw.rollBtn:SetEnabled(current == CrossGamble.PlayerName())
    else
        pw.rollBtn:SetEnabled(false)
    end
end

function CrossGamble.OnRollButtonClick()
    local s = CrossGamble.session
    if s.state ~= CrossGamble.STATE.ACTIVE then return end
    local me = s.participants[CrossGamble.PlayerName()]
    if s.gameMode == CrossGamble.GAMEMODE.DEATHROLL then
        if not s.deathroll then return end
        if s.deathroll.phase == "ORDER" then
            if me and me.rolled then return end
            RandomRoll(1, 100)
        elseif s.deathroll.phase == "ACTIVE" then
            local current = s.deathroll.order[s.deathroll.currentIndex]
            if current ~= CrossGamble.PlayerName() then return end
            RandomRoll(1, s.deathroll.currentMax)
        end
        return
    end

    if me and me.rolled then return end
    RandomRoll(1, s.goldPerRound)
end

-- Previous Rounds - full scrollable history for current session
function CrossGamble.UI_UpdatePreviousRounds()
    if not pw.prevRows then return end
    for _, r in ipairs(pw.prevRows) do r:Hide() end

    local s = CrossGamble.session
    if #s.roundHistory == 0 then
        local r = pw.prevRows[1]
        if not r then
            r = pw.prevContent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            r:SetPoint("TOPLEFT", pw.prevContent, "TOPLEFT", 4, 0)
            r:SetWidth(UI.MAIN_W - 60)
            pw.prevRows[1] = r
        end
        r:SetText(ColorText(CrossGamble.COLOR.GREY, "No rounds played yet"))
        r:Show()
        pw.prevContent:SetHeight(UI.ROW_H)
        return
    end

    local y, i = 0, 0
    -- Show most recent round first
    for ri = #s.roundHistory, 1, -1 do
        local hr = s.roundHistory[ri]

        -- Round header
        i = i + 1
        local hdr = pw.prevRows[i]
        if not hdr then
            hdr = pw.prevContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            hdr:SetWidth(UI.MAIN_W - 60)
            pw.prevRows[i] = hdr
        end
        hdr:SetPoint("TOPLEFT", pw.prevContent, "TOPLEFT", 4, -y)
        hdr:SetText(ColorText(CrossGamble.COLOR.BLUE, "Round " .. hr.round))
        hdr:Show()
        y = y + UI.ROW_H

        -- Per-player roll lines
        local ordered = {}
        for name, val in pairs(hr.rolls) do
            table.insert(ordered, { name = name, val = val })
        end
        table.sort(ordered, function(a, b) return a.val > b.val end)

        for _, entry in ipairs(ordered) do
            i = i + 1
            local r = pw.prevRows[i]
            if not r then
                r = pw.prevContent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                r:SetWidth(UI.MAIN_W - 60)
                pw.prevRows[i] = r
            end
            r:SetPoint("TOPLEFT", pw.prevContent, "TOPLEFT", 10, -y)

            local nameStr = CrossGamble.ShortName(entry.name)
            local valStr  = tostring(entry.val)
            local color
            if entry.name == hr.winner then
                color = CrossGamble.COLOR.GREEN
            elseif entry.name == hr.loser then
                color = CrossGamble.COLOR.RED
            else
                color = CrossGamble.COLOR.GOLD
            end

            r:SetText(ColorText(color, nameStr .. " rolled " .. valStr))
            r:Show()
            y = y + UI.ROW_H
        end

        -- Debt summary line for this round
        i = i + 1
        local dr = pw.prevRows[i]
        if not dr then
            dr = pw.prevContent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            dr:SetWidth(UI.MAIN_W - 60)
            pw.prevRows[i] = dr
        end
        dr:SetPoint("TOPLEFT", pw.prevContent, "TOPLEFT", 10, -y)
        if hr.debt > 0 then
            dr:SetText(
                ColorText(CrossGamble.COLOR.RED,   CrossGamble.ShortName(hr.loser))
                .. " owes "
                .. ColorText(CrossGamble.COLOR.GREEN, CrossGamble.ShortName(hr.winner))
                .. "  " .. ColorText(CrossGamble.COLOR.GOLD, hr.debt .. "g"))
        else
            dr:SetText(ColorText(CrossGamble.COLOR.GREY, "Tie - no debt"))
        end
        dr:Show()
        y = y + UI.ROW_H + 4
    end

    pw.prevContent:SetHeight(math.max(y, 10))
end

-- Called from Logic after each round resolves
function CrossGamble.UI_ShowLastRoundResult(hr)
    CrossGamble.UI_UpdatePreviousRounds()
end

function CrossGamble.UI_RefreshLastRoundResult()
    CrossGamble.UI_UpdatePreviousRounds()
end

function CrossGamble.UI_UpdateStandings()
    if not pw.standRows then return end
    for _, r in ipairs(pw.standRows) do r:Hide() end

    local function GetOrCreateRow(idx)
        local row = pw.standRows[idx]
        if not row then
            row = CreateFrame("Frame", nil, pw.standContent)
            row:SetSize(UI.MAIN_W - 60, UI.ROW_H)
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            row.text:SetPoint("LEFT", row, "LEFT", 0, 0)
            row.text:SetWidth(UI.MAIN_W - 90)
            row.check = CreateFrame("CheckButton", nil, row, "ChatConfigCheckButtonTemplate")
            row.check:SetPoint("RIGHT", row, "RIGHT", 4, 0)
            row.check:SetSize(20, 20)
            pw.standRows[idx] = row
        end
        return row
    end

    local s = CrossGamble.session
    if s.state == CrossGamble.STATE.PAYOUT_CONFIRM then
        if pw.standHdr then
            pw.standHdr:SetText(ColorText(CrossGamble.COLOR.BLUE, "PAYOUT CONFIRMATION"))
        end

        local list = CrossGamble.GetNetDebtList()
        if #list == 0 then
            local r = GetOrCreateRow(1)
            r:SetPoint("TOPLEFT", pw.standContent, "TOPLEFT", 4, 0)
            r.text:SetText(ColorText(CrossGamble.COLOR.GREY, "No debts to confirm"))
            r.check:Hide()
            r:Show()
            pw.standContent:SetHeight(UI.ROW_H)
            return
        end

        local y = 0
        local me = CrossGamble.PlayerName()
        for idx, entry in ipairs(list) do
            local r = GetOrCreateRow(idx)
            r:SetPoint("TOPLEFT", pw.standContent, "TOPLEFT", 4, -y)

            local key = entry.debtor .. "|" .. entry.creditor .. "|" .. entry.amount
            local confirmed = s.payout.confirmations[key]
            local status = confirmed
                and ColorText(CrossGamble.COLOR.GREEN, " confirmed")
                or  ColorText(CrossGamble.COLOR.GREY, " waiting")

            r.text:SetText(
                ColorText(CrossGamble.COLOR.RED,   CrossGamble.ShortName(entry.debtor))
                .. " owes "
                .. ColorText(CrossGamble.COLOR.GREEN, CrossGamble.ShortName(entry.creditor))
                .. "  " .. ColorText(CrossGamble.COLOR.GOLD, entry.amount .. "g")
                .. status)

            if entry.creditor == me then
                r.check:Show()
                r.check:SetChecked(confirmed or false)
                r.check:SetEnabled(not confirmed)
                r.check:SetScript("OnClick", function(self)
                    if self:GetChecked() then
                        CrossGamble.ConfirmPayout(entry.debtor, entry.creditor, entry.amount)
                    else
                        self:SetChecked(true)
                    end
                end)
            else
                r.check:Hide()
            end

            r:Show()
            y = y + UI.ROW_H + 4
        end
        pw.standContent:SetHeight(math.max(y, 10))
        return
    end

    if pw.standHdr then
        pw.standHdr:SetText(ColorText(CrossGamble.COLOR.BLUE, "Session Standings"))
    end

    local y = 0
    local rowIdx = 0
    if s.gameMode == CrossGamble.GAMEMODE.DEATHROLL and s.deathroll and #s.deathroll.eliminated > 0 then
        for _, name in ipairs(s.deathroll.eliminated) do
            rowIdx = rowIdx + 1
            local r = GetOrCreateRow(rowIdx)
            r:SetPoint("TOPLEFT", pw.standContent, "TOPLEFT", 4, -y)
            r.text:SetText(ColorText(CrossGamble.COLOR.RED,
                CrossGamble.ShortName(name) .. " eliminated"))
            r.check:Hide()
            r:Show()
            y = y + UI.ROW_H + 4
        end
    end

    local list = CrossGamble.GetNetDebtList()
    if #list == 0 then
        rowIdx = rowIdx + 1
        local r = GetOrCreateRow(rowIdx)
        r:SetPoint("TOPLEFT", pw.standContent, "TOPLEFT", 4, -y)
        r.text:SetText(ColorText(CrossGamble.COLOR.GREY, "No debts yet - standings update after each round"))
        r.check:Hide()
        r:Show()
        pw.standContent:SetHeight(math.max(y + UI.ROW_H, 10))
        return
    end

    for idx, entry in ipairs(list) do
        rowIdx = rowIdx + 1
        local r = GetOrCreateRow(rowIdx)
        r:SetPoint("TOPLEFT", pw.standContent, "TOPLEFT", 4, -y)
        r.text:SetText(
            ColorText(CrossGamble.COLOR.RED,   CrossGamble.ShortName(entry.debtor))
            .. " owes "
            .. ColorText(CrossGamble.COLOR.GREEN, CrossGamble.ShortName(entry.creditor))
            .. "  " .. ColorText(CrossGamble.COLOR.GOLD, entry.amount .. "g"))
        r.check:Hide()
        r:Show()
        y = y + UI.ROW_H + 4
    end
    pw.standContent:SetHeight(math.max(y, 10))
end

-- ───────────────────────────────────────────────
-- Tab 2 – Session History
-- ───────────────────────────────────────────────

local smw = {}
local histRowPool = {}

local function GetOrCreateHistRow(parent, poolIdx)
    if histRowPool[poolIdx] then return histRowPool[poolIdx] end
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(UI.MAIN_W - 36, 20)

    local del = CreateFrame("Button", nil, row, "UIPanelCloseButton")
    del:SetSize(18, 18)
    del:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
    row.delBtn = del

    row.hdr = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.hdr:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -1)
    row.hdr:SetPoint("TOPRIGHT", del, "TOPLEFT", -4, -1)

    row.debtLines = {}
    histRowPool[poolIdx] = row
    return row
end

function CrossGamble.UI_BuildSummaryTab()
    local f = tabs[2]

    local hdr = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    hdr:SetPoint("TOPLEFT", 10, -8)
    hdr:SetText(ColorText(CrossGamble.COLOR.GOLD, "Session History"))

    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    sub:SetPoint("TOPLEFT", 10, -30)
    sub:SetWidth(UI.MAIN_W - 120)
    sub:SetText(ColorText(CrossGamble.COLOR.GREY, "Completed sessions saved across logins"))

    smw.sessResetAllBtn = MakeButton(f, 90, 22, "Reset All", function()
        ShowConfirmPopup(
            "Reset Session History",
            "Delete ALL session records?\nThis cannot be undone.",
            function()
                CrossGambleDB.sessionHistory = {}
                CrossGamble.UI_UpdateSessionHistory()
                CrossGamble.UI_UpdateBalance()
            end)
    end)
    smw.sessResetAllBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -8)

    smw.histScroll, smw.histContent = MakeScrollArea(f, UI.MAIN_W - 22, 0)
    smw.histScroll:SetPoint("TOPLEFT",     f, "TOPLEFT",       6, -52)
    smw.histScroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT",  -6,   6)
end

-- stub – no longer used but called from RefreshMain
function CrossGamble.UI_UpdateSummaryResetBtn() end
function CrossGamble.UI_UpdateDebtSummary()
    -- Debt summary now lives in Play tab as Session Standings
    CrossGamble.UI_UpdateStandings()
end

function CrossGamble.UI_UpdateSessionHistory()
    if not smw.histContent then return end
    for _, row in ipairs(histRowPool) do
        row:Hide()
        for _, dl in ipairs(row.debtLines) do dl:Hide() end
    end

    local db = CrossGambleDB and CrossGambleDB.sessionHistory or {}
    if #db == 0 then
        local row = GetOrCreateHistRow(smw.histContent, 1)
        row:SetPoint("TOPLEFT", smw.histContent, "TOPLEFT", 0, 0)
        row.hdr:SetText(ColorText(CrossGamble.COLOR.GREY, "No completed sessions yet."))
        row.delBtn:Hide()
        row:SetHeight(UI.ROW_H)
        row:Show()
        smw.histContent:SetHeight(UI.ROW_H)
        return
    end

    local y, poolIdx = 0, 0
    for si = #db, 1, -1 do
        local entry = db[si]
        poolIdx = poolIdx + 1
        local row = GetOrCreateHistRow(smw.histContent, poolIdx)

        row.hdr:SetText(
            ColorText(CrossGamble.COLOR.GOLD, entry.timestamp)
            .. "  " .. ColorText(CrossGamble.COLOR.GREY, "Leader: ")
            .. ColorText(CrossGamble.COLOR.BLUE, CrossGamble.ShortName(entry.leader))
            .. ColorText(CrossGamble.COLOR.GREY,
                "  [" .. entry.rounds .. "r x " .. entry.gold .. "g]"))
        if entry.mode then
            local modeLabel = (entry.mode == CrossGamble.GAMEMODE.DEATHROLL) and "Deathroll" or "Roll difference"
            row.hdr:SetText(row.hdr:GetText()
                .. "  " .. ColorText(CrossGamble.COLOR.GREY, "Mode: ")
                .. ColorText(CrossGamble.COLOR.GOLD, modeLabel))
        end

        local realIdx = si
        row.delBtn:SetScript("OnClick", function()
            ShowConfirmPopup("Delete Session",
                "Remove this session record?\nBalance data will be updated.",
                function()
                    table.remove(CrossGambleDB.sessionHistory, realIdx)
                    CrossGamble.UI_UpdateSessionHistory()
                    CrossGamble.UI_UpdateBalance()
                end)
        end)
        row.delBtn:Show()

        for _, dl in ipairs(row.debtLines) do dl:Hide() end
        local lineY = UI.ROW_H + 2

        if #entry.debts == 0 then
            local dl = row.debtLines[1]
            if not dl then
                dl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                dl:SetWidth(UI.MAIN_W - 80)
                row.debtLines[1] = dl
            end
            dl:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -lineY)
            dl:SetText(ColorText(CrossGamble.COLOR.GREY, "No debts - all tied"))
            dl:Show()
            lineY = lineY + UI.ROW_H
        else
            for di, debt in ipairs(entry.debts) do
                local dl = row.debtLines[di]
                if not dl then
                    dl = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                    dl:SetWidth(UI.MAIN_W - 80)
                    row.debtLines[di] = dl
                end
                dl:SetPoint("TOPLEFT", row, "TOPLEFT", 14, -lineY)
                dl:SetText(
                    ColorText(CrossGamble.COLOR.RED,   CrossGamble.ShortName(debt.debtor))
                    .. " owes "
                    .. ColorText(CrossGamble.COLOR.GREEN, CrossGamble.ShortName(debt.creditor))
                    .. "  " .. ColorText(CrossGamble.COLOR.GOLD, debt.amount .. "g"))
                dl:Show()
                lineY = lineY + UI.ROW_H
            end
        end

        local rowH = lineY + 6
        row:SetHeight(rowH)
        row:SetPoint("TOPLEFT", smw.histContent, "TOPLEFT", 0, -y)
        row:Show()
        y = y + rowH + 4
    end
    smw.histContent:SetHeight(math.max(y, 10))
end

-- ───────────────────────────────────────────────
-- Tab 3 – Balance
-- ───────────────────────────────────────────────

local bw = {}

function CrossGamble.UI_BuildBalanceTab()
    local f = tabs[3]

    local hdr = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    hdr:SetPoint("TOPLEFT", 10, -8)
    hdr:SetText(ColorText(CrossGamble.COLOR.GOLD, "Personal Balance"))

    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    sub:SetPoint("TOPLEFT", 10, -30)
    sub:SetWidth(UI.MAIN_W - 110)
    sub:SetText(ColorText(CrossGamble.COLOR.GREY, "Your lifetime gold won/lost across all sessions"))

    local resetAllBtn = MakeButton(f, 90, 22, "Reset All", function()
        ShowConfirmPopup(
            "Reset Balance History",
            "Delete ALL session records?\nThis resets your balance to zero.",
            function()
                CrossGambleDB.sessionHistory = {}
                CrossGamble.UI_UpdateBalance()
                CrossGamble.UI_UpdateSessionHistory()
            end)
    end)
    resetAllBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -8)

    local totalBox = CreateFrame("Frame", nil, f)
    totalBox:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -52)
    totalBox:SetSize(UI.MAIN_W - 36, 44)
    local totalBg = totalBox:CreateTexture(nil, "BACKGROUND")
    totalBg:SetAllPoints()
    totalBg:SetColorTexture(0, 0, 0, 0.4)

    local totalLbl = totalBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    totalLbl:SetPoint("LEFT", totalBox, "LEFT", 10, 6)
    totalLbl:SetText(ColorText(CrossGamble.COLOR.GREY, "Total Balance:"))

    bw.totalVal = totalBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    bw.totalVal:SetPoint("LEFT", totalBox, "LEFT", 10, -12)
    bw.totalVal:SetText("—")

    bw.sessCount = totalBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    bw.sessCount:SetPoint("RIGHT", totalBox, "RIGHT", -10, 0)
    bw.sessCount:SetJustifyH("RIGHT")
    bw.sessCount:SetText("")

    MakeDivider(f, -102)

    local perHdr = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    perHdr:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -110)
    perHdr:SetText(ColorText(CrossGamble.COLOR.BLUE, "Balance vs. Other Players"))

    bw.scroll, bw.content = MakeScrollArea(f, UI.MAIN_W - 22, 0)
    bw.scroll:SetPoint("TOPLEFT",     f, "TOPLEFT",       6, -130)
    bw.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT",  -6,    6)
    bw.rows = {}
end

function CrossGamble.UI_UpdateBalance()
    if not bw.totalVal then return end
    local db = CrossGambleDB and CrossGambleDB.sessionHistory or {}

    local perPlayer, totalNet, sessionsPlayed = {}, 0, 0

    for _, sess in ipairs(db) do
        local iPlayed = false
        for _, debt in ipairs(sess.debts) do
            local debtorMine = CrossGamble.IsMyCharacter(debt.debtor)
            local creditorMine = CrossGamble.IsMyCharacter(debt.creditor)
            if debtorMine or creditorMine then
                iPlayed = true
                if not (debtorMine and creditorMine) then
                    local other, delta
                    if debtorMine then
                        other = debt.creditor; delta = -debt.amount
                    else
                        other = debt.debtor;  delta =  debt.amount
                    end
                    if not CrossGamble.IsMyCharacter(other) then
                        perPlayer[other] = (perPlayer[other] or 0) + delta
                    end
                    totalNet = totalNet + delta
                end
            end
        end
        if not iPlayed and sess.participants then
            for _, name in ipairs(sess.participants) do
                if CrossGamble.IsMyCharacter(name) then iPlayed = true; break end
            end
        end
        if iPlayed then sessionsPlayed = sessionsPlayed + 1 end
    end

    local totalStr
    if totalNet > 0 then
        totalStr = ColorText(CrossGamble.COLOR.GREEN, "+" .. totalNet .. "g")
    elseif totalNet < 0 then
        totalStr = ColorText(CrossGamble.COLOR.RED, totalNet .. "g")
    else
        totalStr = ColorText(CrossGamble.COLOR.GREY, "0g  (even)")
    end
    bw.totalVal:SetText(totalStr)
    bw.sessCount:SetText(ColorText(CrossGamble.COLOR.GREY,
        sessionsPlayed .. " session" .. (sessionsPlayed == 1 and "" or "s")))

    for _, r in ipairs(bw.rows) do r:Hide() end
    local sorted = {}
    for name, net in pairs(perPlayer) do
        table.insert(sorted, { name = name, net = net })
    end
    table.sort(sorted, function(a, b) return math.abs(a.net) > math.abs(b.net) end)

    if #sorted == 0 then
        local r = bw.rows[1]
        if not r then
            r = bw.content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            r:SetPoint("TOPLEFT", bw.content, "TOPLEFT", 4, 0)
            r:SetWidth(UI.MAIN_W - 60)
            bw.rows[1] = r
        end
        r:SetText(ColorText(CrossGamble.COLOR.GREY,
            "No data yet - complete a session to see your balance."))
        r:Show()
        bw.content:SetHeight(UI.ROW_H)
        return
    end

    local y = 0
    for idx, entry in ipairs(sorted) do
        local r = bw.rows[idx]
        if not r then
            r = bw.content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            r:SetWidth(UI.MAIN_W - 60)
            bw.rows[idx] = r
        end
        r:SetPoint("TOPLEFT", bw.content, "TOPLEFT", 4, -y)
        local nameStr = CrossGamble.ShortName(entry.name)
        local line
        if entry.net > 0 then
            line = nameStr .. "  " .. ColorText(CrossGamble.COLOR.GREEN, "+" .. entry.net .. "g")
        elseif entry.net < 0 then
            line = nameStr .. "  " .. ColorText(CrossGamble.COLOR.RED, entry.net .. "g")
        else
            line = nameStr .. "  " .. ColorText(CrossGamble.COLOR.GREY, "0g")
        end
        r:SetText(line)
        r:Show()
        y = y + UI.ROW_H + 4
    end
    bw.content:SetHeight(math.max(y, 10))
end

-- ───────────────────────────────────────────────
-- Invite popup
-- ───────────────────────────────────────────────

local invitePopup

function CrossGamble.UI_FormatEventsSummary()
    local s = CrossGamble.session
    local events = s.events or {}
    local lines = {}
    if events.double and events.double.enabled then
        local ch = tonumber(events.double.chance) or 0
        table.insert(lines, "- Double or Nothing (" .. string.format("%.2f", ch) .. "%)")
    end
    if #lines == 0 then
        return ColorText(CrossGamble.COLOR.GREY, "Events: None")
    end
    return ColorText(CrossGamble.COLOR.GREY, "Events:") .. "\n" .. table.concat(lines, "\n")
end

function CrossGamble.UI_FormatGamemode()
    local mode = CrossGamble.session.gameMode
    local label = (mode == CrossGamble.GAMEMODE.DEATHROLL) and "Deathroll" or "Roll difference"
    return ColorText(CrossGamble.COLOR.GREY, "Gamemode: ") .. ColorText(CrossGamble.COLOR.GOLD, label)
end

function CrossGamble.UI_ShowInvitePopup(leaderName, gold)
    CrossGamble.UI_Build()

    if not invitePopup then
        invitePopup = CreateFrame("Frame", "CrossGambleInvitePopup", UIParent,
                                  "BasicFrameTemplateWithInset")
        invitePopup:SetSize(320, 170)
        invitePopup:SetPoint("CENTER", 0, 100)
        invitePopup:SetMovable(true)
        invitePopup:EnableMouse(true)
        invitePopup:RegisterForDrag("LeftButton")
        invitePopup:SetScript("OnDragStart", invitePopup.StartMoving)
        invitePopup:SetScript("OnDragStop",  invitePopup.StopMovingOrSizing)
        invitePopup:SetClampedToScreen(true)
        invitePopup:SetFrameStrata("TOOLTIP")
        if invitePopup.TitleText then
            invitePopup.TitleText:SetText("CrossGamble Invitation")
        end

        invitePopup.msg = invitePopup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        invitePopup.msg:SetPoint("TOP", invitePopup, "TOP", 0, -36)
        invitePopup.msg:SetWidth(290)
        invitePopup.msg:SetJustifyH("CENTER")

        invitePopup.acceptBtn = MakeButton(invitePopup, 110, 30, "Accept", function()
            CrossGamble.SendAccept()
            invitePopup:Hide()
            local me = CrossGamble.session.participants[CrossGamble.PlayerName()]
            if me then me.accepted = true end
            CrossGamble.UI_Show()
        end)
        invitePopup.acceptBtn:SetPoint("BOTTOMLEFT", invitePopup, "BOTTOMLEFT", 20, 14)

        invitePopup.declineBtn = MakeButton(invitePopup, 110, 30, "Decline", function()
            CrossGamble.SendDecline()
            CrossGamble.ResetSession()
            invitePopup:Hide()
        end)
        invitePopup.declineBtn:SetPoint("BOTTOMRIGHT", invitePopup, "BOTTOMRIGHT", -20, 14)
    end

    invitePopup.msg:SetText(
        ColorText(CrossGamble.COLOR.GOLD, CrossGamble.ShortName(leaderName))
        .. " invites you to gamble!\n\nMax Roll per Round: "
        .. ColorText(CrossGamble.COLOR.GOLD, tostring(gold) .. "g")
        .. "\n" .. ColorText(CrossGamble.COLOR.GREY, "(Unlimited rounds - vote to end)")
        .. "\n" .. CrossGamble.UI_FormatGamemode()
        .. "\n\n" .. CrossGamble.UI_FormatEventsSummary())
    invitePopup:Show()
    PlaySound(850)
end

-- ───────────────────────────────────────────────
-- Misc UI helpers
-- ───────────────────────────────────────────────

function CrossGamble.UI_ShowWaitingScreen()
    CrossGamble.UI_Show()
    CrossGamble.UI_SelectTab(1)
    CrossGamble.UI_UpdateSetupTab()
end

function CrossGamble.UI_ShowSessionEnd()
    CrossGamble.UI_Build()
    mainFrame:Show()
    -- Refresh all panels first — session is now IDLE so Play tab shows setup panel
    CrossGamble.UI_RefreshMain()
    CrossGamble.UI_UpdateSessionHistory()
    CrossGamble.UI_UpdateBalance()
    CrossGamble.UI_SelectTab(2)
    CrossGamble.UI_ShowMessage("Session complete! See the Session History tab.")
end

function CrossGamble.UI_ShowMessage(msg)
    print(CrossGamble.COLOR.GOLD .. "[CrossGamble] " .. CrossGamble.COLOR.RESET .. msg)
end

function CrossGamble.UI_RefreshMain()
    local s = CrossGamble.session
    CrossGamble.UI_UpdateSetupTab()
    CrossGamble.UI_UpdateRollStatus()
    CrossGamble.UI_UpdateStandings()
    CrossGamble.UI_UpdatePreviousRounds()
    CrossGamble.UI_UpdateSessionHistory()
    CrossGamble.UI_UpdateBalance()
    CrossGamble.UI_UpdateVoteStatus()
    CrossGamble.UI_UpdatePayoutStatus()
    if s.state == CrossGamble.STATE.PAYOUT_CONFIRM then
        CrossGamble.UI_ShowPayoutConfirmation()
    end
end

-- ───────────────────────────────────────────────
-- Button callbacks
-- ───────────────────────────────────────────────

function CrossGamble.OnStartSessionClick()
    local s = CrossGamble.session
    if s.state ~= CrossGamble.STATE.IDLE then
        CrossGamble.UI_ShowMessage("A session is already running.")
        return
    end
    if GetNumGroupMembers() < 2 then
        CrossGamble.UI_ShowMessage("You need at least 1 other party member.")
        return
    end
    local gold = tonumber(pw.goldEB:GetText()) or 100
    gold = math.max(1, math.min(gold, 99999))
    CrossGamble.LeaderStartSession(gold)
    CrossGamble.UI_UpdateSetupTab()
end

function CrossGamble.OnCancelSessionClick()
    if CrossGamble.session.isLeader then
        CrossGamble.SendCancel("Leader cancelled.")
    end
    CrossGamble.ResetSession()
    CrossGamble.UI_RefreshMain()
end

-- Legacy stubs (referenced by old Logic paths, kept for safety)
function CrossGamble.UI_UpdateHistory() end
