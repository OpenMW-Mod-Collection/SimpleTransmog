---@diagnostic disable: need-check-nil
---@omw-context global
local world = require('openmw.world')
local types = require('openmw.types')

local itemSafety = require('scripts.SimpleTransmog.utils.itemSafety')
local itemSlots = require('scripts.SimpleTransmog.utils.itemSlots')

local SUPPORTED_TYPES = {
    [types.Armor] = true,
    [types.Clothing] = true,
    [types.Weapon] = true,
}

local function fail(actor, eventName)
    if not actor or not actor:isValid() then return end
    actor:sendEvent(eventName or 'SimpleTransmog_Result', { ok = false })
end

local function isOwnedBy(item, actor)
    return item ~= nil and item:isValid() and item.parentContainer == actor
end

local function isMatchingType(baseRecord, appearanceRecord, baseType, weaponMatching)
    if baseType == types.Weapon and weaponMatching then
        return true
    end
    return itemSlots.sameSlot(baseType, baseRecord.type, appearanceRecord.type)
end

local function createDraft(baseType, baseRecord, appearanceRecord, name)
    if baseType == types.Weapon then
        return baseType.createRecordDraft {
            template = baseRecord,
            name = name,
            model = appearanceRecord.model,
            icon = appearanceRecord.icon,
        }
    end

    -- Armor/clothing body parts are stored separately from model. The appearance
    -- record must be the template so the generated item equips with its mesh.
    -- Lua nil would leave the template's enchant, so clear it with "". Generated
    -- items never carry an MWScript; the originals map is their identity source.
    local fields = {
        template = appearanceRecord,
        name = name,
        enchant = baseRecord.enchant,
        mwscript = baseRecord.mwscript,
        enchantCapacity = baseRecord.enchantCapacity,
        value = baseRecord.value,
        weight = baseRecord.weight,
        type = baseRecord.type,
    }
    if baseType == types.Armor then
        fields.health = baseRecord.health
        fields.baseArmor = baseRecord.baseArmor
    end
    return baseType.createRecordDraft(fields)
end

local function createTransmog(data)
    local actor = data.actor
    local base = data.base
    local appearance = data.appearance
    local name = data.name:gsub('^%s+', ''):gsub('%s+$', '')

    if not actor or not actor:isValid() then return end
    if name == '' then return fail(actor) end
    if not isOwnedBy(base, actor) or not isOwnedBy(appearance, actor) then return fail(actor) end
    if base.id == appearance.id then return fail(actor) end

    local baseType = base.type
    if not SUPPORTED_TYPES[baseType] or baseType ~= appearance.type then return fail(actor) end
    if itemSafety.isExcluded(base, data.skipScripted)
        or itemSafety.isExcluded(appearance, data.skipScripted) then
        return fail(actor)
    end

    local baseRecord = baseType.record(base)
    local appearanceRecord = appearance.type.record(appearance)
    if not baseRecord or not appearanceRecord then return fail(actor) end
    if not isMatchingType(baseRecord, appearanceRecord, baseType, data.weaponMatching) then return fail(actor) end

    local draft = createDraft(baseType, baseRecord, appearanceRecord, name)

    local record = world.createRecord(draft)
    local created = world.createObject(record.id, 1)

    local baseData = types.Item.itemData(base)
    local condition = baseData and baseData.condition
    local enchantmentCharge = baseData and baseData.enchantmentCharge
    local createdData = types.Item.itemData(created)
    if baseData then
        if type(baseData.condition) == 'number' then
            createdData.condition = baseData.condition
        end
        createdData.enchantmentCharge = baseData.enchantmentCharge
    end

    local consumeAppearance = data.consumeAppearance

    base:remove(1)
    if consumeAppearance then
        appearance:remove(1)
    end
    created:moveInto(types.Actor.inventory(actor))

    actor:sendEvent('SimpleTransmog_Result', {
        ok = true,
        item = created,
        recordId = record.id,
        baseRecordId = baseRecord.id,
        condition = condition,
        enchantmentCharge = enchantmentCharge,
    })
end

local function revertTransmog(data)
    local actor = data.actor
    local item = data.item

    if not actor or not actor:isValid() then return end
    if not item or not item:isValid() or not SUPPORTED_TYPES[item.type] then return fail(actor, 'SimpleTransmog_RevertResult') end
    if not isOwnedBy(item, actor) then return fail(actor, 'SimpleTransmog_RevertResult') end
    if data.recordId ~= item.recordId then return fail(actor, 'SimpleTransmog_RevertResult') end
    if not item.type.record(data.baseRecordId) then return fail(actor, 'SimpleTransmog_RevertResult') end

    local recordId = item.recordId
    local restored = world.createObject(data.baseRecordId, 1)
    local restoredData = types.Item.itemData(restored)
    if restoredData then
        restoredData.condition = data.condition
        restoredData.enchantmentCharge = data.enchantmentCharge
    end

    item:remove(1)
    restored:moveInto(types.Actor.inventory(actor))

    actor:sendEvent('SimpleTransmog_RevertResult', {
        ok = true,
        item = restored,
        recordId = recordId,
    })
end

return {
    eventHandlers = {
        SimpleTransmog_Create = createTransmog,
        SimpleTransmog_Revert = revertTransmog,
    },
}
