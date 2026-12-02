-- What's targeted now, read from the game: whether you have a target, a player
-- target's class, how it stands to you, whether its nameplate is on screen, and
-- whether the reticle sits on a nameplate (the game keeps it in the middle of the
-- screen; another addon may put it under the target's nameplate).
-- Only reads (UnitExists, UnitIsPlayer, UnitClass, UnitReaction,
-- C_NamePlate.GetNamePlateForUnit); the
-- target's nameplate isn't needed. A value the game hides from addons (a secret
-- value) counts as unknown.

local _, addon = ...

-- Whether the target's nameplate is on screen: the game shows one only for the
-- kinds of units your nameplate settings turn on (vendors, guards and minions are
-- off by default), and not for a target off screen.
function addon.TargetHasNameplate()
    local namePlates = _G.C_NamePlate
    if type(namePlates) ~= "table" or type(namePlates.GetNamePlateForUnit) ~= "function" then return false end
    local succeeded, nameplate = pcall(namePlates.GetNamePlateForUnit, "target")
    return succeeded and nameplate ~= nil
end

-- Whether the game's reticle is anchored to a nameplate now, rather than where
-- the game puts it (the middle of the screen). Read from the reticle itself, not
-- from whatever moved it. A nameplate is a restricted region: a frame anchored to
-- it can't be measured, so GetPoint failing means just that ("Can't measure
-- restricted regions"). Should GetPoint answer, its anchor is
-- checked against the target's nameplate and what's in it.
function addon.ReticleOnNameplate()
    local reticle = _G.GamepadReticle
    if type(reticle) ~= "table" or type(reticle.GetPoint) ~= "function" then return false end
    local succeeded, _, anchor = pcall(reticle.GetPoint, reticle, 1)
    if not succeeded then return true end
    -- An anchor the game hides from addons (a secret value) can't be compared: the same answer.
    if type(issecretvalue) == "function" and issecretvalue(anchor) then return true end
    local namePlates = _G.C_NamePlate
    if type(anchor) ~= "table" or type(namePlates) ~= "table" or type(namePlates.GetNamePlateForUnit) ~= "function" then
        return false
    end
    local found, nameplate = pcall(namePlates.GetNamePlateForUnit, "target")
    if not found or not nameplate then return false end
    for _ = 1, 10 do   -- the plate, its UnitFrame, its health bar or name: a few levels at most
        if anchor == nameplate then return true end
        if type(anchor.GetParent) ~= "function" then return false end
        anchor = anchor:GetParent()
        if type(anchor) ~= "table" then return false end
    end
    return false
end

-- A value the game hides from addons (a secret value) can't be compared or
-- read: nil, as if unknown. Range.lua and QuestIcons.lua use it too.
function addon.Readable(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return nil end
    return value
end
local readable = addon.Readable

-- The game's reaction (UnitReaction) as a word: 1 to 3 enemy, 4 neutral, 5 and up friendly.
local function reactionWord(reaction)
    reaction = tonumber(reaction)
    if not reaction then return nil end
    if reaction <= 3 then return "enemy" elseif reaction == 4 then return "neutral" end
    return "friendly"
end

-- { exists = true/false, isPlayer = true/false, classFile = "WARRIOR" or nil,
--   reaction = "enemy"/"neutral"/"friendly" or nil, hasNameplate = true/false,
--   reticleOnNameplate = true/false, faction = "Alliance"/"Horde" or nil,
--   otherFaction = true/false (its faction isn't yours: on PvE realms such a player
--   reads as neutral, not enemy, until flagged for PvP),
--   controlledByPlayer = true/false (a player's pet, guardian or totem, or a player) }
function addon.TargetInfo()
    local exists = type(UnitExists) == "function" and readable(UnitExists("target")) == true
    if not exists then return { exists = false, isPlayer = false } end

    local isPlayer = type(UnitIsPlayer) == "function" and readable(UnitIsPlayer("target")) == true
    local classFile
    if isPlayer and type(UnitClass) == "function" then
        local _, file = UnitClass("target")
        classFile = readable(file)
    end
    if type(classFile) ~= "string" then classFile = nil end

    local reaction
    if type(UnitReaction) == "function" then
        reaction = reactionWord(readable(UnitReaction("target", "player")))
    end

    local faction, playerFaction
    if type(UnitFactionGroup) == "function" then
        faction = readable((UnitFactionGroup("target")))
        playerFaction = readable((UnitFactionGroup("player")))
    end
    if type(faction) ~= "string" then faction = nil end
    if type(playerFaction) ~= "string" then playerFaction = nil end

    local controlledByPlayer = type(UnitPlayerControlled) == "function" and readable(UnitPlayerControlled("target")) == true
    return {
        exists = true,
        isPlayer = isPlayer,
        classFile = classFile,
        reaction = reaction,
        hasNameplate = addon.TargetHasNameplate(),
        reticleOnNameplate = addon.ReticleOnNameplate(),
        faction = faction,
        controlledByPlayer = controlledByPlayer,
        otherFaction = faction ~= nil and playerFaction ~= nil and faction ~= playerFaction,
    }
end

-- The setting for a target's kind (addon.TARGET_KINDS), or nil: a player of your
-- faction or the other; a friendly, neutral or enemy NPC. Players' pets,
-- guardians and totems have none: they keep the reticle.
function addon.TargetKindKey(target)
    if not target.exists then return nil end
    if target.isPlayer then return target.otherFaction and "otherFactionIcon" or "friendlyPlayerIcon" end
    if target.controlledByPlayer then return nil end
    if target.reaction == "enemy" then return "enemyNpcIcon" end
    if target.reaction == "neutral" then return "neutralNpcIcon" end
    if target.reaction == "friendly" then return "friendlyNpcIcon" end
    return nil
end
