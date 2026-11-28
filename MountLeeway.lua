-- Mount Leeway
-- Makes the mount cast bar appear slightly longer than it actually takes,
-- so your muscle memory can begin moving before the bar completes without canceling your mount.

local ADDON_NAME = ...

local DEFAULTS = {
    enabled = true,
    leeway = 0.35,      -- extra seconds added to the visual cast bar (e.g. 0.35s)
    customSpells = {},  -- user-added custom mount spell IDs or names
}

local db
local isMountCasting = false

---------------------------------------------------------------------------
-- Mount detection
---------------------------------------------------------------------------

local mountSpellIDs = {}

-- Known class mounts
local CLASS_MOUNTS = {
    [13819] = true, -- Paladin: Summon Warhorse
    [23214] = true, -- Paladin: Summon Charger
    [34767] = true, -- Blood Elf Paladin: Thalassian Warhorse
    [34769] = true, -- Blood Elf Paladin: Thalassian Charger
    [5784]  = true, -- Warlock: Summon Felsteed
    [23161] = true, -- Warlock: Summon Dreadsteed
}

local MOUNT_KEYWORDS = {
    "mount", "steed", "horse", "charger", "felsteed", "dreadsteed",
    "warhorse", "kodo", "raptor", "ram", "wolf", "nightsaber", "mistsaber",
    "mechanostrider", "tiger", "strider", "gryphon", "wyvern", "hippogryph",
    "drake", "broom", "reindeer", "carpet", "turtle", "yeti", "panther",
}

local function cacheMountJournal()
    if C_MountJournal and C_MountJournal.GetMountIDs then
        local ok, mountIDs = pcall(C_MountJournal.GetMountIDs)
        if ok and type(mountIDs) == "table" then
            for _, id in ipairs(mountIDs) do
                local okInfo, _, spellID = pcall(C_MountJournal.GetMountInfoByID, id)
                if okInfo and type(spellID) == "number" then
                    mountSpellIDs[spellID] = true
                end
            end
        end
    end
end

local function isMount(spellID, name)
    if not spellID and not name then return false end

    if spellID then
        if db.customSpells[spellID] or db.customSpells[tostring(spellID)] then return true end
        if mountSpellIDs[spellID] then return true end
        if CLASS_MOUNTS[spellID] then return true end

        if C_MountJournal and C_MountJournal.GetMountFromSpell then
            local ok, mountID = pcall(C_MountJournal.GetMountFromSpell, spellID)
            if ok and mountID then
                mountSpellIDs[spellID] = true
                return true
            end
        end

        local desc
        if C_Spell and C_Spell.GetSpellDescription then
            desc = C_Spell.GetSpellDescription(spellID)
        elseif GetSpellDescription then
            desc = GetSpellDescription(spellID)
        end
        if desc and type(desc) == "string" then
            local lowerDesc = desc:lower()
            if lowerDesc:find("rideable") or lowerDesc:find("increases speed by")
                or lowerDesc:find("increases movement speed") or lowerDesc:find("summons and dismisses") then
                mountSpellIDs[spellID] = true
                return true
            end
        end
    end

    if name and type(name) == "string" then
        if db.customSpells[name] or db.customSpells[name:lower()] then return true end
        local lower = name:lower()
        for _, kw in ipairs(MOUNT_KEYWORDS) do
            if lower:find(kw) then
                if spellID then mountSpellIDs[spellID] = true end
                return true
            end
        end
    end

    return false
end

---------------------------------------------------------------------------
-- Castbar adjustments
---------------------------------------------------------------------------

local function getPlayerCastBar()
    return PlayerCastingBarFrame or CastingBarFrame
end

local function hookCastBar()
    local bar = getPlayerCastBar()
    if not bar or bar.mountLeewayHooked then return end
    bar.mountLeewayHooked = true

    -- If a timer FontString exists (e.g. from BetterBlizzFrames), keep it in sync with the extended bar
    bar:HookScript("OnUpdate", function(self)
        if isMountCasting and db.enabled and self.Timer and self.Timer:IsShown() and self.maxValue and self.value then
            local remaining = math.max(0, self.maxValue - self.value)
            self.Timer:SetFormattedText("%.1f", remaining)
        end
    end)
end

local function onCastStart(unit)
    if unit ~= "player" or not db.enabled then return end
    local name, text, texture, startTimeMs, endTimeMs, isTradeSkill, castID, notInterruptible, spellID = UnitCastingInfo("player")
    if not name then return end

    if isMount(spellID, name) then
        isMountCasting = true
        local bar = getPlayerCastBar()
        if bar and bar.maxValue and bar.maxValue > 0 then
            local newMax = bar.maxValue + db.leeway
            bar.maxValue = newMax
            bar:SetMinMaxValues(0, newMax)
        end
    else
        isMountCasting = false
    end
end

local function onCastDelayed(unit)
    if unit ~= "player" or not isMountCasting or not db.enabled then return end
    local name, text, texture, startTimeMs, endTimeMs = UnitCastingInfo("player")
    if not name or not startTimeMs or not endTimeMs then return end

    local bar = getPlayerCastBar()
    if bar then
        local realDuration = (endTimeMs - startTimeMs) / 1000
        local newMax = realDuration + db.leeway
        bar.maxValue = newMax
        bar:SetMinMaxValues(0, newMax)
    end
end

local function onCastEnd(unit)
    if unit == "player" then
        isMountCasting = false
    end
end

---------------------------------------------------------------------------
-- Test simulation
---------------------------------------------------------------------------

local function testCastBar()
    local bar = getPlayerCastBar()
    if not bar then
        print("|cff00ccffMount Leeway|r: Player casting bar frame not found.")
        return
    end

    local testDuration = 3.0 -- standard mount cast
    local fakeMax = testDuration + db.leeway

    bar.value = 0
    bar.maxValue = fakeMax
    bar:SetMinMaxValues(0, fakeMax)
    bar:SetValue(0)
    if bar.Text then bar.Text:SetText("Summon Warhorse (Test)") end
    if bar.Spark then bar.Spark:Show() end
    if bar.SetStatusBarColor and bar.startColor then
        pcall(function() bar:SetStatusBarColor(bar.startColor:GetRGB()) end)
    end
    bar.casting = 1
    bar.fadeOut = nil
    bar:SetAlpha(1)
    bar:Show()
    isMountCasting = true

    print(string.format("|cff00ccffMount Leeway|r: Testing 3.0s cast with +%.2fs leeway (display: %.2fs). The cast completes at 3.0s before the bar fills!", db.leeway, fakeMax))

    C_Timer.After(testDuration, function()
        if bar.casting and isMountCasting then
            isMountCasting = false
            bar:SetValue(fakeMax)
            if bar.Flash then bar.Flash:Show() end
            if bar.FinishSpell then
                pcall(bar.FinishSpell, bar)
            else
                pcall(UIFrameFadeOut, bar, 0.3, 1, 0)
                C_Timer.After(0.3, function() bar:Hide() end)
            end
        end
    end)
end

---------------------------------------------------------------------------
-- Initialization & Events
---------------------------------------------------------------------------

local function loadSettings()
    MountLeewayDB = MountLeewayDB or {}
    db = MountLeewayDB
    for k, v in pairs(DEFAULTS) do
        if db[k] == nil then db[k] = v end
    end
    db.customSpells = db.customSpells or {}
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("UNIT_SPELLCAST_START")
eventFrame:RegisterEvent("UNIT_SPELLCAST_DELAYED")
eventFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
eventFrame:RegisterEvent("UNIT_SPELLCAST_STOP")
eventFrame:RegisterEvent("UNIT_SPELLCAST_FAILED")
eventFrame:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")

eventFrame:SetScript("OnEvent", function(self, event, arg1, ...)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        loadSettings()
        cacheMountJournal()
        hookCastBar()
    elseif event == "PLAYER_LOGIN" then
        cacheMountJournal()
        hookCastBar()
    elseif not db then
        return
    elseif event == "UNIT_SPELLCAST_START" then
        onCastStart(arg1)
    elseif event == "UNIT_SPELLCAST_DELAYED" then
        onCastDelayed(arg1)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" or event == "UNIT_SPELLCAST_STOP"
        or event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
        onCastEnd(arg1)
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function printHelp()
    print("|cff00ccffMount Leeway|r: Makes mount cast bar appear longer so you can move before it finishes without canceling.")
    print("  Status: " .. (db.enabled and "|cff66ff66Enabled|r" or "|cffff6666Disabled|r") .. string.format(" (Leeway: |cffffff00+%.2fs|r)", db.leeway))
    print("  |cff00ccff/mlw <seconds>|r - set leeway offset (e.g. /mlw 0.35, /mlw 0.5)")
    print("  |cff00ccff/mlw toggle|r - toggle on / off")
    print("  |cff00ccff/mlw test|r - simulate a mount cast to test the visual timing")
    print("  |cff00ccff/mlw add <id or name>|r - manually whitelist a mount spell")
    print("  |cff00ccff/mlw list|r - list custom added mount spells")
end

SLASH_MOUNTLEEWAY1 = "/mountleeway"
SLASH_MOUNTLEEWAY2 = "/mlw"

SlashCmdList.MOUNTLEEWAY = function(msg)
    if not db then return end
    local cmd, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
    cmd = cmd:lower()

    local num = tonumber(cmd) or tonumber(rest)
    if num and num > 0 and num <= 2.0 then
        db.leeway = num
        print(string.format("|cff00ccffMount Leeway|r: Leeway set to |cffffff00+%.2fs|r", db.leeway))
        return
    end

    if cmd == "toggle" then
        db.enabled = not db.enabled
        print("|cff00ccffMount Leeway|r: " .. (db.enabled and "|cff66ff66Enabled|r" or "|cffff6666Disabled|r"))
    elseif cmd == "test" then
        testCastBar()
    elseif cmd == "add" and rest ~= "" then
        local id = tonumber(rest)
        if id then
            db.customSpells[id] = true
            print(string.format("|cff00ccffMount Leeway|r: Added spell ID %d to mount list.", id))
        else
            db.customSpells[rest:lower()] = true
            print(string.format("|cff00ccffMount Leeway|r: Added '%s' to mount list.", rest))
        end
    elseif cmd == "list" then
        print("|cff00ccffMount Leeway|r: Custom mount spells:")
        local count = 0
        for k in pairs(db.customSpells) do
            print("  - " .. tostring(k))
            count = count + 1
        end
        if count == 0 then print("  (none added)") end
    else
        printHelp()
    end
end
