---@omw-context global | player
local types = require('openmw.types')

-- Gauntlets and bracers are worn in the same equipment slot, so transmog treats
-- them as interchangeable within a side. The side must still match: a left
-- gauntlet can become a left bracer, never a right one.
local ARMOR_SLOT_GROUP = {
    [types.Armor.TYPE.LGauntlet] = types.Armor.TYPE.LBracer,
    [types.Armor.TYPE.LBracer] = types.Armor.TYPE.LGauntlet,
    [types.Armor.TYPE.RGauntlet] = types.Armor.TYPE.RBracer,
    [types.Armor.TYPE.RBracer] = types.Armor.TYPE.RGauntlet,
}

local itemSlots = {}

---Checks whether two records of `itemClass` fill the same slot.
---`itemClass` is required because armor and clothing enums share numeric values.
---@param itemClass table openmw.types record class (Armor, Clothing, Weapon)
---@param baseType integer base record type
---@param recordType integer candidate record type
---@return boolean
function itemSlots.sameSlot(itemClass, baseType, recordType)
    if baseType == recordType then return true end
    if itemClass ~= types.Armor then return false end
    return ARMOR_SLOT_GROUP[baseType] == recordType
end

return itemSlots
