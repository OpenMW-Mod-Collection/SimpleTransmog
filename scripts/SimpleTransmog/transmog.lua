---@diagnostic disable: need-check-nil
---@omw-context player
local ambient = require("openmw.ambient")
local async = require("openmw.async")
local core = require("openmw.core")
local player = require("openmw.self")
local storage = require("openmw.storage")
local types = require("openmw.types")
local ui = require("openmw.ui")

local itemSafety = require("scripts.SimpleTransmog.utils.itemSafety")
local settingsCache = require("scripts.SimpleTransmog.utils.settingsCache")

local l10n = core.l10n("SimpleTransmog")
local section = storage.playerSection("SimpleTransmog")
local settings = settingsCache.new(storage.playerSection("SettingsSimpleTransmog"), async)
local ORIGINALS_KEY = "originals"

local SUPPORTED_TYPES = {
    [types.Armor] = true,
    [types.Clothing] = true,
    [types.Weapon] = true,
}

local pending

local transmog = {
    onSuccess = nil,
    onRevertSuccess = nil,
}

local function trimmed(value)
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function isUsableItem(item)
    return item ~= nil and item:isValid() and SUPPORTED_TYPES[item.type] == true
end

local function getOriginals()
    local originals = section:getCopy(ORIGINALS_KEY)
    if originals == nil then return {} end
    return originals
end

local function saveOriginal(id, entry)
    local originals = getOriginals()
    originals[id] = entry
    section:set(ORIGINALS_KEY, originals)
end

local function clearOriginal(id)
    local originals = getOriginals()
    originals[id] = nil
    section:set(ORIGINALS_KEY, originals)
end

local function getOriginal(item)
    if not isUsableItem(item) then return nil end
    return getOriginals()[item.recordId]
end

local function isTransmogged(item)
    return getOriginal(item) ~= nil
end

local function request(baseItem, appearanceItem, name)
    if pending then return false end
    if not isUsableItem(baseItem) or not isUsableItem(appearanceItem) then
        ui.showMessage(l10n("status_error"))
        return false
    end
    if baseItem.id == appearanceItem.id then
        ui.showMessage(l10n("status_error"))
        return false
    end
    if itemSafety.isExcluded(baseItem, settings.SkipScriptedItems)
        or itemSafety.isExcluded(appearanceItem, settings.SkipScriptedItems) then
        ui.showMessage(l10n("status_unsafe_item"))
        return false
    end

    name = trimmed(name)
    if name == "" then
        ui.showMessage(l10n("status_enter_name"))
        return false
    end

    pending = "create"
    core.sendGlobalEvent("SimpleTransmog_Create", {
        actor = player,
        base = baseItem,
        appearance = appearanceItem,
        name = name,
        consumeAppearance = settings.ConsumeAppearance,
        weaponMatching = settings.WeaponMatching,
        skipScripted = settings.SkipScriptedItems,
    })
    return true
end

local function onResult(data)
    if pending ~= "create" then return end
    pending = nil

    if not data.ok then
        ui.showMessage(l10n("status_error"))
        return
    end

    local item = data.item
    if not item or not item:isValid() then
        ui.showMessage(l10n("status_error"))
        return
    end

    local recordId = data.recordId
    saveOriginal(recordId, {
        baseRecordId = data.baseRecordId,
        condition = data.condition,
        enchantmentCharge = data.enchantmentCharge,
    })

    ambient.playSound("enchant success")
    ui.showMessage(l10n("status_applied"))
    transmog.onSuccess()
end

local function revert(item)
    if pending then return false end

    local original = getOriginal(item)
    if not original then
        ui.showMessage(l10n("status_select_transmogged"))
        return false
    end

    pending = "revert"
    core.sendGlobalEvent("SimpleTransmog_Revert", {
        actor = player,
        item = item,
        recordId = item.recordId,
        baseRecordId = original.baseRecordId,
        condition = original.condition,
        enchantmentCharge = original.enchantmentCharge,
    })
    return true
end

local function onRevertResult(data)
    if pending ~= "revert" then return end
    pending = nil

    if not data.ok then
        ui.showMessage(l10n("status_error"))
        return
    end

    local item = data.item
    if not item or not item:isValid() then
        ui.showMessage(l10n("status_error"))
        return
    end

    clearOriginal(data.recordId)
    ambient.playSound("enchant success")
    ui.showMessage(l10n("status_reverted"))
    transmog.onRevertSuccess()
end

transmog.request = request
transmog.revert = revert
transmog.isTransmogged = isTransmogged
transmog.eventHandlers = {
    SimpleTransmog_Result = onResult,
    SimpleTransmog_RevertResult = onRevertResult,
}

return transmog
