-- CrossGamble_Logic.lua

-- ───────────────────────────────────────────────
-- Utility
-- ───────────────────────────────────────────────

function CrossGamble.PlayerName()
    local name, realm = UnitName("player")
    realm = realm and realm ~= "" and realm or GetRealmName()
    return name .. "-" .. realm
end

function CrossGamble.NormaliseName(nameRealm)
    if not nameRealm then return "" end
    if nameRealm:find("-") then return nameRealm end
    return nameRealm .. "-" .. GetRealmName()
end

function CrossGamble.ShortName(nameRealm)
    if not nameRealm then return "?" end
    return nameRealm:match("^([^-]+)") or nameRealm
end

function CrossGamble.EnsureAccountCharacter()
    CrossGambleDB = CrossGambleDB or {}
    CrossGambleDB.accountCharacters = CrossGambleDB.accountCharacters or {}
    local me = CrossGamble.PlayerName()
    if not CrossGambleDB.accountCharacters[me] then
        CrossGambleDB.accountCharacters[me] = true
    end
end

function CrossGamble.IsMyCharacter(name)
    return CrossGambleDB
        and CrossGambleDB.accountCharacters
        and CrossGambleDB.accountCharacters[name] == true
end

function CrossGamble.BuildEventPayload(events)
    local parts = {}
    if events and events.double then
        local e = events.double
        local en = e.enabled and "1" or "0"
        local ch = tonumber(e.chance) or 0
        table.insert(parts, "double:" .. en .. ":" .. string.format("%.2f", ch))
    end
    return table.concat(parts, ";")
end

function CrossGamble.SplitPayload(payload)
    local parts = {}
    if not payload or payload == "" then return parts end
    for part in payload:gmatch("[^|]+") do
        table.insert(parts, part)
    end
    return parts
end

function CrossGamble.ParseEventPayload(str)
    local events = { double = { enabled = false, chance = 10.00 } }
    if not str or str == "" then return events end
    for entry in str:gmatch("[^;]+") do
        local name, en, ch = entry:match("^(%w+):([01]):([%d%.]+)$")
        if name == "double" then
            events.double.enabled = (en == "1")
            events.double.chance = tonumber(ch) or events.double.chance
        end
    end
    return events
end

function CrossGamble.RemoveDebt(loser, winner, amount)
    if amount <= 0 then return end
    local nd = CrossGamble.session.netDebt
    if nd[loser] and nd[loser][winner] then
        nd[loser][winner] = math.max(0, nd[loser][winner] - amount)
    end
end

-- ───────────────────────────────────────────────
-- Session start
-- ───────────────────────────────────────────────

function CrossGamble.LeaderStartSession(gold)
    local s = CrossGamble.session
    CrossGamble.ResetSession()
    s.gameMode    = CrossGamble.pendingGameMode or s.gameMode
    s.state        = CrossGamble.STATE.WAITING
    s.isLeader     = true
    s.leaderName   = CrossGamble.PlayerName()
    s.goldPerRound = gold
    s.events       = CrossGamble.UI_GetEventConfig()

    CrossGamble.AddParticipant(CrossGamble.PlayerName())
    s.participants[CrossGamble.PlayerName()].accepted = true

    CrossGamble.SendInvite(gold)
    CrossGamble.SendVersionCheck()
    CrossGamble.SendAccept()  -- so members see leader in list
    CrossGamble.UI_ShowWaitingScreen()
end

-- ───────────────────────────────────────────────
-- Leader: kick off first round
-- ───────────────────────────────────────────────

function CrossGamble.LeaderInitiateRounds()
    local s = CrossGamble.session
    if s.state ~= CrossGamble.STATE.WAITING then return end

    local count = 0
    for _, p in pairs(s.participants) do
        if p.accepted then count = count + 1 end
    end
    if count < 2 then
        CrossGamble.UI_ShowMessage("Need at least 2 players (including you) to start.")
        return
    end

    s.state = CrossGamble.STATE.ACTIVE
    CrossGamble.SendStart()
    if s.gameMode == CrossGamble.GAMEMODE.DEATHROLL then
        CrossGamble.InitDeathroll()
        CrossGamble.UI_ShowRoundScreen(1)
    else
        CrossGamble.StartRound(1)
    end
end

-- ───────────────────────────────────────────────
-- Round management
-- ───────────────────────────────────────────────

function CrossGamble.StartRound(roundNum)
    local s = CrossGamble.session
    s.state        = CrossGamble.STATE.ACTIVE
    s.currentRound = roundNum
    s.votes        = {}

    for _, p in pairs(s.participants) do
        if p.accepted then
            p.rolled    = false
            p.rollValue = nil
        end
    end

    CrossGamble.SendNextRound(roundNum)
    CrossGamble.UI_ShowRoundScreen(roundNum)
end

function CrossGamble.AllRolled()
    for _, p in pairs(CrossGamble.session.participants) do
        if p.accepted and not p.rolled then return false end
    end
    return true
end

function CrossGamble.ResolveRound()
    local s = CrossGamble.session

    local highest, lowest = nil, nil
    local highVal, lowVal = -1, math.huge

    for name, p in pairs(s.participants) do
        if p.accepted then
            if p.rollValue > highVal then highVal = p.rollValue; highest = name end
            if p.rollValue < lowVal  then lowVal  = p.rollValue; lowest  = name end
        end
    end

    local debt = highVal - lowVal

    local rollParts = {}
    for name, p in pairs(s.participants) do
        if p.accepted then
            table.insert(rollParts, name .. ":" .. p.rollValue)
        end
    end
    local rollsStr = table.concat(rollParts, ",")

    -- Broadcast result; everyone (incl. leader) applies via OnReceiveRoundResult
    CrossGamble.SendRoundResult(s.currentRound, lowest, highest, debt, rollsStr)
end

function CrossGamble.ApplyRoundResult(roundNum, loser, winner, debt, rollsStr)
    local s = CrossGamble.session

    local rolls = {}
    if rollsStr and rollsStr ~= "" then
        for entry in rollsStr:gmatch("[^,]+") do
            local name, val = entry:match("^(.+):(%d+)$")
            if name and val then rolls[name] = tonumber(val) end
        end
    end

    table.insert(s.roundHistory, {
        round  = roundNum,
        rolls  = rolls,
        winner = winner,
        loser  = loser,
        debt   = debt,
    })

    if debt > 0 then CrossGamble.AddDebt(loser, winner, debt) end
    s.soundPending = { round = roundNum, loser = loser, winner = winner, debt = debt }

    -- Enter between-rounds phase — rolls locked, vote buttons appear
    s.state = CrossGamble.STATE.BETWEEN_ROUNDS
    s.votes = {}

    CrossGamble.UI_ShowLastRoundResult(s.roundHistory[#s.roundHistory])
    CrossGamble.UI_UpdateDebtSummary()
    CrossGamble.UI_ShowBetweenRounds()

    if s.isLeader then
        CrossGamble.TryTriggerEvent(roundNum, loser, winner, debt)
    end
end

function CrossGamble.InitDeathroll()
    local s = CrossGamble.session
    s.deathroll = {
        phase      = "ORDER",
        order      = {},
        orderRolls = {},
        rollLog    = {},
        currentIndex = 1,
        currentMax = nil,
        eliminated = {},
    }
    for _, p in pairs(s.participants) do
        if p.accepted then
            p.rolled = false
            p.rollValue = nil
        end
    end
end

function CrossGamble.ProcessDeathrollRoll(name, value)
    local s = CrossGamble.session
    if not s.deathroll then return end

    if s.deathroll.phase == "ORDER" then
        local p = s.participants[name]
        if not p or p.rolled then return end
        p.rolled = true
        p.rollValue = value
        s.deathroll.orderRolls[name] = value

        if CrossGamble.AllRolled() then
            local ordered = {}
            for n, v in pairs(s.deathroll.orderRolls) do
                table.insert(ordered, { name = n, val = v })
            end
            table.sort(ordered, function(a, b) return a.val > b.val end)
            s.deathroll.order = {}
            for _, entry in ipairs(ordered) do
                table.insert(s.deathroll.order, entry.name)
            end
            s.deathroll.phase = "ACTIVE"
            s.deathroll.currentIndex = 1
            s.deathroll.currentMax = s.goldPerRound * 10
            for _, p2 in pairs(s.participants) do
                if p2.accepted then
                    p2.rolled = false
                end
            end
        end
        CrossGamble.UI_UpdateRollStatus()
        CrossGamble.UI_UpdateDeathrollUI()
        return
    end

    if s.deathroll.phase ~= "ACTIVE" then return end
    local currentPlayer = s.deathroll.order[s.deathroll.currentIndex]
    if name ~= currentPlayer then return end

    local p = s.participants[name]
    if p then p.rollValue = value end
    table.insert(s.deathroll.rollLog, { name = name, val = value })

    if value == 1 then
        table.insert(s.deathroll.eliminated, name)
        table.remove(s.deathroll.order, s.deathroll.currentIndex)
        if #s.deathroll.order == 1 then
            local winner = s.deathroll.order[1]
            for loserName, pData in pairs(s.participants) do
                if pData.accepted and loserName ~= winner then
                    CrossGamble.AddDebt(loserName, winner, s.goldPerRound)
                    if loserName == CrossGamble.PlayerName() then
                        PlaySoundFile("Interface\\AddOns\\CrossGamble\\Assets\\faah.mp3", "Master")
                    end
                end
            end
            if winner == CrossGamble.PlayerName() then
                PlaySoundFile("Interface\\AddOns\\CrossGamble\\Assets\\chaching.mp3", "Master")
            end
            s.state = CrossGamble.STATE.BETWEEN_ROUNDS
            s.deathroll.phase = "DONE"
            CrossGamble.UI_UpdateStandings()
            if s.isLeader then
                CrossGamble.StartPayoutConfirmation()
            else
                CrossGamble.UI_ShowBetweenRounds()
            end
            return
        end
        s.deathroll.currentIndex = 1
        s.deathroll.currentMax = s.goldPerRound * 10
    else
        s.deathroll.currentMax = value
        s.deathroll.currentIndex = s.deathroll.currentIndex + 1
        if s.deathroll.currentIndex > #s.deathroll.order then
            s.deathroll.currentIndex = 1
        end
    end

    CrossGamble.UI_UpdateRollStatus()
    CrossGamble.UI_UpdateDeathrollUI()
end

function CrossGamble.TryTriggerEvent(roundNum, loser, winner, debt)
    local s = CrossGamble.session
    local e = s.events and s.events.double
    if not e or not e.enabled then
        CrossGamble.SendEventResult("NONE", roundNum, "NONE", "")
        return
    end
    if debt <= 0 then
        CrossGamble.SendEventResult("NONE", roundNum, "NONE", "")
        return
    end
    local chance = tonumber(e.chance) or 0
    if chance <= 0 then
        CrossGamble.SendEventResult("NONE", roundNum, "NONE", "")
        return
    end

    local roll = math.random(1, 10000)
    if roll <= math.floor(chance * 100 + 0.5) then
        CrossGamble.SendEventTrigger("DOUBLE", roundNum, loser, winner, debt)
    else
        CrossGamble.SendEventResult("NONE", roundNum, "NONE", "")
    end
end

-- ───────────────────────────────────────────────
-- Vote logic (any player can cast NEXT or END)
-- ───────────────────────────────────────────────

-- Called locally when this player clicks a vote button
function CrossGamble.CastVote(voteType)
    local s = CrossGamble.session
    if s.state ~= CrossGamble.STATE.BETWEEN_ROUNDS then return end
    -- Don't double-vote
    if s.votes[CrossGamble.PlayerName()] then return end
    CrossGamble.SendVote(voteType)
end

-- Called on ALL clients when any VOTE message arrives
function CrossGamble.OnReceiveVote(playerName, voteType)
    local s = CrossGamble.session
    if s.state ~= CrossGamble.STATE.BETWEEN_ROUNDS then return end

    s.votes[playerName] = voteType
    CrossGamble.UI_UpdateVoteStatus()

    -- If ANY player voted END → move to payout confirmation
    if voteType == "END" then
        -- Only leader actually fires the payout start broadcast to avoid duplicates
        if s.isLeader then
            CrossGamble.StartPayoutConfirmation()
        end
        return
    end

    -- Check if ALL accepted participants have voted NEXT
    if s.isLeader then
        for name, p in pairs(s.participants) do
            if p.accepted then
                local v = s.votes[name]
                if not v or v ~= "NEXT" then return end  -- still waiting
            end
        end
        -- Everyone voted NEXT → start the next round
        CrossGamble.StartRound(s.currentRound + 1)
    end
end

-- ───────────────────────────────────────────────
-- Roll detection
-- ───────────────────────────────────────────────

function CrossGamble.OnChatMessage(msg)
    local s = CrossGamble.session
    local rollerShort, value = msg:match("^(.+) rolls (%d+) %(1%-%d+%)%.?$")
    if not rollerShort or not value then return end

    value = tonumber(value)
    rollerShort = rollerShort:gsub("^%s+", ""):gsub("%s+$", "")

    -- Handle double-or-nothing rolls (only loser, only 1-2 range)
    if s.state == CrossGamble.STATE.BETWEEN_ROUNDS
        and s.event and s.event.pending and s.event.type == "DOUBLE"
        and s.event.loser == CrossGamble.PlayerName()
        and msg:find("%(1%-2%)") then

        if CrossGamble.ShortName(s.event.loser) == rollerShort and (value == 1 or value == 2) then
            local result = (value == 1) and "DOUBLE" or "ERASE"
            CrossGamble.SendEventResult("DOUBLE", s.event.round, result, value)
        end
        return
    end

    if s.state ~= CrossGamble.STATE.ACTIVE then return end

    for name, pData in pairs(s.participants) do
        if pData.accepted and CrossGamble.ShortName(name) == rollerShort then
            if name == CrossGamble.PlayerName() then
                if s.gameMode == CrossGamble.GAMEMODE.DEATHROLL then
                    CrossGamble.SendRollResult(value)
                elseif not pData.rolled then
                CrossGamble.SendRollResult(value)
                end
            end
            break
        end
    end
end

-- ───────────────────────────────────────────────
-- Incoming message handlers
-- ───────────────────────────────────────────────

function CrossGamble.OnReceiveInvite(sender, payload)
    if sender == CrossGamble.PlayerName() then return end
    if CrossGamble.session.state ~= CrossGamble.STATE.IDLE then return end

    local parts = CrossGamble.SplitPayload(payload)
    local gold = parts[1]
    local leaderName = parts[2]
    local leaderVersion = parts[3]
    local eventsStr = parts[4]
    local modeStr = parts[5]
    if not gold or not leaderName then return end

    local s = CrossGamble.session
    s.state        = CrossGamble.STATE.WAITING
    s.isLeader     = false
    s.leaderName   = leaderName
    s.goldPerRound = tonumber(gold)
    s.events       = CrossGamble.ParseEventPayload(eventsStr)
    s.gameMode     = modeStr == CrossGamble.GAMEMODE.DEATHROLL
        and CrossGamble.GAMEMODE.DEATHROLL
        or CrossGamble.GAMEMODE.ROLL_DIFF

    CrossGamble.AddParticipant(CrossGamble.PlayerName())
    CrossGamble.UI_ShowInvitePopup(leaderName, tonumber(gold))

    if leaderVersion and leaderVersion ~= "" and leaderVersion ~= CrossGamble.VERSION then
        CrossGamble.UI_ShowMessage("Version mismatch with leader (" .. leaderVersion .. "). Please update CrossGamble.")
    end
end

function CrossGamble.OnReceiveAccept(payload)
    local s = CrossGamble.session
    if s.state ~= CrossGamble.STATE.WAITING then return end
    local parts = CrossGamble.SplitPayload(payload)
    local senderName = parts[1]
    local senderVersion = parts[2]
    if not senderName or senderName == "" then return end
    CrossGamble.AddParticipant(senderName)
    s.participants[senderName].accepted = true
    if s.isLeader and senderVersion and senderVersion ~= "" and senderVersion ~= CrossGamble.VERSION then
        CrossGamble.SendVersionMismatch(senderName, CrossGamble.VERSION)
    end
    CrossGamble.UI_UpdateWaitingList()
end

function CrossGamble.OnReceiveEventTrigger(sender, payload)
    local eventType, roundNum, loser, winner, debt =
        payload:match("^([^|]+)|(%d+)|([^|]+)|([^|]+)|(%d+)$")
    if not eventType or not roundNum then return end

    local s = CrossGamble.session
    s.event = {
        type   = eventType,
        round  = tonumber(roundNum),
        loser  = loser,
        winner = winner,
        debt   = tonumber(debt) or 0,
        pending = true,
        result = nil,
    }

    CrossGamble.UI_ShowDoubleOrNothingPopup()
    CrossGamble.UI_UpdateVoteStatus()
end

function CrossGamble.OnReceiveEventResult(sender, payload)
    local eventType, roundNum, result, rollVal =
        payload:match("^([^|]+)|(%d+)|([^|]+)|?(.*)$")
    if eventType and rollVal == "" then rollVal = nil end
    if not eventType or not roundNum or not result then return end

    local s = CrossGamble.session
    if eventType == "NONE" or result == "NONE" then
        CrossGamble.PlayWinLossSounds(s.soundPending)
        s.soundPending = nil
        return
    end
    if not s.event or not s.event.pending then return end
    if s.event.type ~= eventType or s.event.round ~= tonumber(roundNum) then return end

    local hrIndex, hr
    for i, entry in ipairs(s.roundHistory) do
        if entry.round == s.event.round and entry.loser == s.event.loser and entry.winner == s.event.winner then
            hrIndex = i
            hr = entry
            break
        end
    end

    if result == "DOUBLE" then
        if hr and hr.debt > 0 then
            CrossGamble.AddDebt(hr.loser, hr.winner, hr.debt)
            hr.debt = hr.debt * 2
        end
    elseif result == "ERASE" then
        if hr and hr.debt > 0 then
            CrossGamble.RemoveDebt(hr.loser, hr.winner, hr.debt)
            hr.debt = 0
        end
        if hrIndex then
            table.remove(s.roundHistory, hrIndex)
        end
    end

    s.event.result = result
    s.event.pending = false
    s.event.waiting = true
    if hr then
        CrossGamble.PlayWinLossSounds({ loser = hr.loser, winner = hr.winner, debt = hr.debt })
    end
    s.soundPending = nil
    CrossGamble.UI_ShowDoubleOrNothingPopup()
    CrossGamble.UI_UpdateStandings()
    CrossGamble.UI_UpdatePreviousRounds()
    CrossGamble.UI_UpdateVoteStatus()
end

function CrossGamble.PlayWinLossSounds(info)
    if not info or not info.debt or info.debt <= 0 then return end
    if info.loser == CrossGamble.PlayerName() then
        PlaySoundFile("Interface\\AddOns\\CrossGamble\\Assets\\faah.mp3", "Master")
    elseif info.winner == CrossGamble.PlayerName() then
        PlaySoundFile("Interface\\AddOns\\CrossGamble\\Assets\\chaching.mp3", "Master")
    end
end

function CrossGamble.OnEventDisplayDone()
    local s = CrossGamble.session
    if not s.event then return end
    if s.event.waiting then
        s.event = nil
        CrossGamble.UI_UpdateVoteStatus()
    end
end

function CrossGamble.OnReceiveVersionCheck(sender, version)
    if not version or version == "" then return end
    if version ~= CrossGamble.VERSION then
        CrossGamble.UI_ShowMessage("Version mismatch with leader (" .. version .. "). Please update CrossGamble.")
    end
end

function CrossGamble.OnReceiveVersionMismatch(targetName, leaderVersion)
    if CrossGamble.PlayerName() ~= targetName then return end
    CrossGamble.UI_ShowMessage("Your CrossGamble version does not match leader (" .. leaderVersion .. "). Please update.")
end

function CrossGamble.OnReceiveDecline(senderName)
    CrossGamble.UI_ShowMessage(CrossGamble.ShortName(senderName) .. " declined the invitation.")
end

function CrossGamble.OnReceiveStart(sender, payload)
    local s = CrossGamble.session
    s.state = CrossGamble.STATE.ACTIVE
    s.participants = {}
    for name in payload:gmatch("[^,]+") do
        CrossGamble.AddParticipant(name)
        s.participants[name].accepted = true
    end
    if s.gameMode == CrossGamble.GAMEMODE.DEATHROLL then
        CrossGamble.InitDeathroll()
        CrossGamble.UI_ShowRoundScreen(1)
    end
end

function CrossGamble.OnReceiveNextRound(sender, payload)
    if sender == CrossGamble.PlayerName() then return end
    local roundNum = tonumber(payload)
    CrossGamble.session.currentRound = roundNum
    CrossGamble.session.state        = CrossGamble.STATE.ACTIVE
    CrossGamble.session.votes        = {}

    for _, p in pairs(CrossGamble.session.participants) do
        p.rolled    = false
        p.rollValue = nil
    end
    CrossGamble.UI_ShowRoundScreen(roundNum)
end

function CrossGamble.OnReceiveRoundResult(sender, payload)
    local roundNum, loser, winner, debt, rollsStr =
        payload:match("^(%d+)|([^|]+)|([^|]+)|(%d+)|(.*)$")
    if not roundNum then return end
    CrossGamble.ApplyRoundResult(tonumber(roundNum), loser, winner, tonumber(debt), rollsStr)
end

function CrossGamble.OnReceiveRollResult(payload)
    local name, value = payload:match("^(.+)|(%d+)$")
    if not name or not value then return end
    value = tonumber(value)

    local s = CrossGamble.session
    local p = s.participants[name]
    if not p or not p.accepted then return end

    if s.gameMode == CrossGamble.GAMEMODE.DEATHROLL then
        if s.deathroll and s.deathroll.phase == "ORDER" then
            if p.rolled then return end
        end
        p.rollValue = value
        CrossGamble.ProcessDeathrollRoll(name, value)
        return
    end

    if p.rolled then return end
    p.rolled    = true
    p.rollValue = value

    CrossGamble.UI_UpdateRollStatus()

    if s.isLeader and CrossGamble.AllRolled() then
        CrossGamble.ResolveRound()
    end
end

function CrossGamble.OnReceiveSessionEnd(sender)
    -- Archive before resetting (needs session data intact)
    CrossGamble.session.state = CrossGamble.STATE.FINISHED
    CrossGamble.ArchiveSession()
    -- Now reset to IDLE so Play tab shows the setup panel cleanly
    CrossGamble.ResetSession()
    CrossGamble.UI_ShowSessionEnd()
end

function CrossGamble.OnReceiveCancel(sender, reason)
    CrossGamble.ResetSession()
    CrossGamble.UI_ShowMessage("Session cancelled" .. (reason ~= "" and ": " .. reason or "."))
    CrossGamble.UI_RefreshMain()
end

-- â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
-- Payout confirmation
-- â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

function CrossGamble.GetPayoutTargets()
    local targets = {}
    local list = CrossGamble.GetNetDebtList()
    for _, entry in ipairs(list) do
        targets[entry.creditor] = (targets[entry.creditor] or 0) + entry.amount
    end
    return targets
end

function CrossGamble.AllPayoutConfirmed()
    local s = CrossGamble.session
    local list = CrossGamble.GetNetDebtList()
    for _, entry in ipairs(list) do
        local key = entry.debtor .. "|" .. entry.creditor .. "|" .. entry.amount
        if not s.payout.confirmations[key] then
            return false
        end
    end
    return true
end

function CrossGamble.StartPayoutConfirmation()
    local targets = CrossGamble.GetPayoutTargets()
    local hasTargets = false
    for _ in pairs(targets) do
        hasTargets = true
        break
    end
    if not hasTargets then
        CrossGamble.SendSessionEnd()
        return
    end
    CrossGamble.SendPayoutStart()
end

function CrossGamble.OnReceivePayoutStart(sender)
    local s = CrossGamble.session
    s.state = CrossGamble.STATE.PAYOUT_CONFIRM
    s.payout.confirmations = {}
    s.votes = {}

    local targets = CrossGamble.GetPayoutTargets()
    local hasTargets = false
    for _ in pairs(targets) do
        hasTargets = true
        break
    end
    if not hasTargets then
        if s.isLeader then CrossGamble.SendSessionEnd() end
        return
    end

    CrossGamble.UI_ShowPayoutConfirmation()
end

function CrossGamble.ConfirmPayout(debtor, creditor, amount)
    local s = CrossGamble.session
    if s.state ~= CrossGamble.STATE.PAYOUT_CONFIRM then return end
    local me = CrossGamble.PlayerName()
    if me ~= creditor then return end
    if not debtor or not creditor or not amount then return end
    local key = debtor .. "|" .. creditor .. "|" .. amount
    if s.payout.confirmations[key] then return end
    CrossGamble.SendPayoutConfirm(debtor, creditor, amount)
end

function CrossGamble.OnReceivePayoutConfirm(debtor, creditor, amount)
    local s = CrossGamble.session
    if s.state ~= CrossGamble.STATE.PAYOUT_CONFIRM then return end
    if not debtor or not creditor or not amount then return end
    local list = CrossGamble.GetNetDebtList()
    local found = false
    for _, entry in ipairs(list) do
        if entry.debtor == debtor and entry.creditor == creditor and entry.amount == amount then
            found = true
            break
        end
    end
    if not found then return end
    local key = debtor .. "|" .. creditor .. "|" .. amount
    s.payout.confirmations[key] = true
    CrossGamble.UI_UpdateStandings()
    CrossGamble.UI_UpdatePayoutStatus()
    if s.isLeader and CrossGamble.AllPayoutConfirmed() then
        CrossGamble.SendSessionEnd()
    end
end
