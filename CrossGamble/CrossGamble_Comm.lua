-- CrossGamble_Comm.lua

local PREFIX = CrossGamble.PREFIX

function CrossGamble.RegisterComm()
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end

local function SendParty(msgType, payload)
    local channel = IsInRaid() and "RAID" or "PARTY"
    C_ChatInfo.SendAddonMessage(PREFIX, msgType .. "|" .. (payload or ""), channel)
end

-- ── Leader → All ──────────────────────────────

function CrossGamble.SendInvite(gold)
    -- payload: gold|leaderName|version|events|mode
    local eventsStr = CrossGamble.BuildEventPayload(CrossGamble.session.events)
    local modeStr = CrossGamble.session.gameMode or CrossGamble.GAMEMODE.ROLL_DIFF
    SendParty(CrossGamble.MSG.INVITE,
        gold .. "|" .. CrossGamble.PlayerName() .. "|" .. CrossGamble.VERSION .. "|" .. eventsStr .. "|" .. modeStr)
end

function CrossGamble.SendStart()
    local names = {}
    for name in pairs(CrossGamble.session.participants) do
        table.insert(names, name)
    end
    SendParty(CrossGamble.MSG.START, table.concat(names, ","))
end

function CrossGamble.SendNextRound(roundNum)
    SendParty(CrossGamble.MSG.NEXT_ROUND, tostring(roundNum))
end

function CrossGamble.SendRoundResult(roundNum, loser, winner, debt, rollsStr)
    local payload = roundNum .. "|" .. loser .. "|" .. winner .. "|" .. debt .. "|" .. (rollsStr or "")
    SendParty(CrossGamble.MSG.ROUND_RESULT, payload)
end

function CrossGamble.SendSessionEnd()
    SendParty(CrossGamble.MSG.SESSION_END, "")
end

function CrossGamble.SendPayoutStart()
    SendParty(CrossGamble.MSG.PAYOUT_START, "")
end

function CrossGamble.SendVersionCheck()
    SendParty(CrossGamble.MSG.VERSION_CHECK, CrossGamble.VERSION)
end

function CrossGamble.SendVersionMismatch(targetName, leaderVersion)
    SendParty(CrossGamble.MSG.VERSION_MISMATCH, targetName .. "|" .. leaderVersion)
end

function CrossGamble.SendEventTrigger(eventType, roundNum, loser, winner, debt)
    local payload = eventType .. "|" .. roundNum .. "|" .. loser .. "|" .. winner .. "|" .. debt
    SendParty(CrossGamble.MSG.EVENT_TRIGGER, payload)
end

function CrossGamble.SendEventResult(eventType, roundNum, result, rollValue)
    local payload
    if rollValue and rollValue ~= "" then
        payload = eventType .. "|" .. roundNum .. "|" .. result .. "|" .. tostring(rollValue)
    else
        payload = eventType .. "|" .. roundNum .. "|" .. result
    end
    SendParty(CrossGamble.MSG.EVENT_RESULT, payload)
end

function CrossGamble.SendCancel(reason)
    SendParty(CrossGamble.MSG.CANCEL, reason or "")
end

-- ── Member → All ──────────────────────────────

function CrossGamble.SendAccept()
    SendParty(CrossGamble.MSG.ACCEPT, CrossGamble.PlayerName() .. "|" .. CrossGamble.VERSION)
end

function CrossGamble.SendDecline()
    SendParty(CrossGamble.MSG.DECLINE, CrossGamble.PlayerName())
end

function CrossGamble.SendRollResult(value)
    SendParty(CrossGamble.MSG.ROLL_RESULT, CrossGamble.PlayerName() .. "|" .. tostring(value))
end

-- voteType: "NEXT" or "END"
function CrossGamble.SendVote(voteType)
    SendParty(CrossGamble.MSG.VOTE, CrossGamble.PlayerName() .. "|" .. voteType)
end

function CrossGamble.SendPayoutConfirm(debtor, creditor, amount)
    SendParty(CrossGamble.MSG.PAYOUT_CONFIRM,
        debtor .. "|" .. creditor .. "|" .. tostring(amount))
end

-- ── Router ────────────────────────────────────

function CrossGamble.OnAddonMessage(prefix, message, channel, sender)
    if prefix ~= PREFIX then return end

    sender = CrossGamble.NormaliseName(sender)

    local sep = message:find("|")
    local msgType, payload
    if sep then
        msgType = message:sub(1, sep - 1)
        payload = message:sub(sep + 1)
    else
        msgType = message
        payload = ""
    end

    local isSelf = (sender == CrossGamble.PlayerName())

    if msgType == CrossGamble.MSG.INVITE then
        CrossGamble.OnReceiveInvite(sender, payload)

    elseif msgType == CrossGamble.MSG.START then
        CrossGamble.OnReceiveStart(sender, payload)

    elseif msgType == CrossGamble.MSG.NEXT_ROUND and not isSelf then
        CrossGamble.OnReceiveNextRound(sender, payload)

    elseif msgType == CrossGamble.MSG.ROUND_RESULT then
        CrossGamble.OnReceiveRoundResult(sender, payload)

    elseif msgType == CrossGamble.MSG.SESSION_END then
        CrossGamble.OnReceiveSessionEnd(sender)

    elseif msgType == CrossGamble.MSG.PAYOUT_START then
        CrossGamble.OnReceivePayoutStart(sender)

    elseif msgType == CrossGamble.MSG.VERSION_CHECK then
        CrossGamble.OnReceiveVersionCheck(sender, payload)

    elseif msgType == CrossGamble.MSG.VERSION_MISMATCH then
        local targetName, leaderVersion = payload:match("^(.+)|(.+)$")
        if targetName and leaderVersion then
            CrossGamble.OnReceiveVersionMismatch(targetName, leaderVersion)
        end

    elseif msgType == CrossGamble.MSG.EVENT_TRIGGER then
        CrossGamble.OnReceiveEventTrigger(sender, payload)

    elseif msgType == CrossGamble.MSG.EVENT_RESULT then
        CrossGamble.OnReceiveEventResult(sender, payload)

    elseif msgType == CrossGamble.MSG.CANCEL and not isSelf then
        CrossGamble.OnReceiveCancel(sender, payload)

    elseif msgType == CrossGamble.MSG.ACCEPT then
        CrossGamble.OnReceiveAccept(payload)

    elseif msgType == CrossGamble.MSG.DECLINE and not isSelf then
        CrossGamble.OnReceiveDecline(payload)

    elseif msgType == CrossGamble.MSG.ROLL_RESULT then
        -- No isSelf skip: sender must receive own echo (p.rolled guard prevents double-apply)
        CrossGamble.OnReceiveRollResult(payload)

    elseif msgType == CrossGamble.MSG.VOTE then
        -- All clients update vote display; leader tallies
        local playerName, voteType = payload:match("^(.+)|([A-Z]+)$")
        if playerName and voteType then
            CrossGamble.OnReceiveVote(playerName, voteType)
        end

    elseif msgType == CrossGamble.MSG.PAYOUT_CONFIRM then
        local debtor, creditor, amount = payload:match("^([^|]+)|([^|]+)|(%d+)$")
        if debtor and creditor and amount then
            CrossGamble.OnReceivePayoutConfirm(debtor, creditor, tonumber(amount))
        end
    end
end
