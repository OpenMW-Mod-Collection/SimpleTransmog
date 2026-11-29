---@omw-context global | player
local itemSafety = {}

local BLACKLISTED_RECORD_IDS = {
    ["bound_battle_axe"] = true,
    ["bound_dagger"] = true,
    ["bound_longbow"] = true,
    ["bound_longsword"] = true,
    ["bound_mace"] = true,
    ["bound_spear"] = true,
    ["bound_boots"] = true,
    ["bound_cuirass"] = true,
    ["bound_gauntlet_left"] = true,
    ["bound_gauntlet_right"] = true,
    ["bound_helm"] = true,
    ["bound_shield"] = true,
}

function itemSafety.isExcluded(item, skipScripted)
    local record = item.type.records[item.recordId]
    return (skipScripted and record.mwscript ~= nil)
        or BLACKLISTED_RECORD_IDS[item.recordId]
end

return itemSafety
