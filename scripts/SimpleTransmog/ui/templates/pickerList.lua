---@diagnostic disable: missing-fields, assign-type-mismatch, undefined-field
---@omw-context player

-- SimpleTransmog adapter for the standalone itemList view.
-- Owns item eligibility, localized type labels, row data, enchanted icons,
-- and tooltips; the reusable list widget knows nothing about transmog rules.

local async = require("openmw.async")
local core = require("openmw.core")
local I = require("openmw.interfaces")
local player = require("openmw.self")
local storage = require("openmw.storage")
local types = require("openmw.types")
local ui = require("openmw.ui")
local util = require("openmw.util")

local enchantedIcon = require("scripts.SimpleTransmog.ui.templates.enchantedIcon")
local settingsCache = require("scripts.SimpleTransmog.utils.settingsCache")
local itemSafety = require("scripts.SimpleTransmog.utils.itemSafety")
local itemSlots = require("scripts.SimpleTransmog.utils.itemSlots")
local itemList = require("scripts.SimpleTransmog.ui.templates.itemList")
local transmog = require("scripts.SimpleTransmog.transmog")

local v2 = util.vector2
local l10n = core.l10n("SimpleTransmog")
local settings = settingsCache.new(storage.playerSection("SettingsSimpleTransmog"), async)

local LIST_SIZE = v2(620, 420)
local ROW_HEIGHT = 32
local SCROLL_WIDTH = 14
local FILTER_WIDTH = LIST_SIZE.x - 72
local HORIZONTAL_PADDING = v2(8, 0)
local VERTICAL_PADDING = v2(0, 8)
local HEADER_LIST_GAP = v2(0, 1)
local ROW_GAP = v2(0, 8)
local FILTER_BUTTON_GAP = v2(4, 0)

local ARMOR_SLOT_LABEL_KEYS = {
    [types.Armor.TYPE.Helmet] = "slot_helmet",
    [types.Armor.TYPE.Cuirass] = "slot_cuirass",
    [types.Armor.TYPE.LPauldron] = "slot_left_pauldron",
    [types.Armor.TYPE.RPauldron] = "slot_right_pauldron",
    [types.Armor.TYPE.Greaves] = "slot_greaves",
    [types.Armor.TYPE.Boots] = "slot_boots",
    [types.Armor.TYPE.LGauntlet] = "slot_left_gauntlet",
    [types.Armor.TYPE.RGauntlet] = "slot_right_gauntlet",
    [types.Armor.TYPE.Shield] = "slot_shield",
    [types.Armor.TYPE.LBracer] = "slot_left_bracer",
    [types.Armor.TYPE.RBracer] = "slot_right_bracer",
}

local CLOTHING_SLOT_LABEL_KEYS = {
    [types.Clothing.TYPE.Amulet] = "slot_amulet",
    [types.Clothing.TYPE.Belt] = "slot_belt",
    [types.Clothing.TYPE.LGlove] = "slot_left_glove",
    [types.Clothing.TYPE.Pants] = "slot_pants",
    [types.Clothing.TYPE.RGlove] = "slot_right_glove",
    [types.Clothing.TYPE.Ring] = "slot_ring",
    [types.Clothing.TYPE.Robe] = "slot_robe",
    [types.Clothing.TYPE.Shirt] = "slot_shirt",
    [types.Clothing.TYPE.Shoes] = "slot_shoes",
    [types.Clothing.TYPE.Skirt] = "slot_skirt",
}

local WEAPON_TYPE_LABEL_KEYS = {
    [types.Weapon.TYPE.ShortBladeOneHand] = "type_short_blade_one_hand",
    [types.Weapon.TYPE.LongBladeOneHand] = "type_long_blade_one_hand",
    [types.Weapon.TYPE.LongBladeTwoHand] = "type_long_blade_two_hand",
    [types.Weapon.TYPE.BluntOneHand] = "type_blunt_one_hand",
    [types.Weapon.TYPE.BluntTwoClose] = "type_blunt_two_close",
    [types.Weapon.TYPE.BluntTwoWide] = "type_blunt_two_wide",
    [types.Weapon.TYPE.SpearTwoWide] = "type_spear_two_wide",
    [types.Weapon.TYPE.AxeOneHand] = "type_axe_one_hand",
    [types.Weapon.TYPE.AxeTwoHand] = "type_axe_two_hand",
    [types.Weapon.TYPE.MarksmanBow] = "type_marksman_bow",
    [types.Weapon.TYPE.MarksmanCrossbow] = "type_marksman_crossbow",
    [types.Weapon.TYPE.MarksmanThrown] = "type_marksman_thrown",
    [types.Weapon.TYPE.Arrow] = "type_arrow",
    [types.Weapon.TYPE.Bolt] = "type_bolt",
}

local handlers

local function sameType(baseRecord, record)
    return record.type == baseRecord.type
end

local function sameArmorSlot(baseRecord, record)
    return itemSlots.sameSlot(types.Armor, baseRecord.type, record.type)
end

local function getHandlers()
    if handlers then return handlers end

    local tooltipTypes = I.UTKTooltips.TYPE
    handlers = {
        [types.Armor] = {
            tooltipType = tooltipTypes.Armor,
            matches = sameArmorSlot,
            typeText = function(record)
                return l10n(ARMOR_SLOT_LABEL_KEYS[record.type])
            end,
        },
        [types.Clothing] = {
            tooltipType = tooltipTypes.Clothing,
            matches = sameType,
            typeText = function(record)
                return l10n(CLOTHING_SLOT_LABEL_KEYS[record.type])
            end,
        },
        [types.Weapon] = {
            tooltipType = tooltipTypes.Weapon,
            matches = function(baseRecord, record)
                if settings.WeaponMatching then return true end
                return sameType(baseRecord, record)
            end,
            typeText = function(record)
                return l10n(WEAPON_TYPE_LABEL_KEYS[record.type])
            end,
        },
    }
    return handlers
end

local function getHandler(item)
    return item and getHandlers()[item.type] or nil
end

local function getRecord(item)
    return item.type.records[item.recordId]
end

local function matches(baseItem, candidate)
    if not baseItem or not baseItem:isValid() then return true end

    local baseHandler = getHandler(baseItem)
    local candidateHandler = getHandler(candidate)
    if not baseHandler or not candidateHandler or baseHandler ~= candidateHandler then
        return false
    end

    local baseRecord = getRecord(baseItem)
    local record = getRecord(candidate)
    if not baseRecord or not record then return false end

    return baseHandler.matches(baseRecord, record)
end

local function isEligible(mode, baseItem, candidate)
    -- Revert must stay available even for items the transmog filters would hide.
    if mode == "revert" then return transmog.isTransmogged(candidate) end
    if itemSafety.isExcluded(candidate, settings.SkipScriptedItems) then
        return false
    end
    return matches(baseItem, candidate)
end

local function getItemTooltip(item)
    if not item or not item:isValid() then return nil end

    local handler = getHandler(item)
    local tooltipType = handler and handler.tooltipType
    if not tooltipType then return nil end

    return {
        key = item.recordId,
        type = tooltipType,
        object = item,
        observer = player,
    }
end

local function buildRows(mode, baseItem, excludedItem)
    local rows = {}
    local items = types.Actor.inventory(player):getAll()
    local excludedId = excludedItem and excludedItem:isValid() and excludedItem.id or nil

    for i = 1, #items do
        local item = items[i]
        local excluded = excludedId and item.id == excludedId
        local handler = getHandler(item)
        if not excluded and handler and isEligible(mode, baseItem, item) then
            local record = getRecord(item)
            if record then
                local name = record.name or item.recordId
                if item.count and item.count > 1 then
                    name = name .. " (" .. item.count .. ")"
                end

                local enchanted = record.enchant ~= nil
                local enchantedText = enchanted and l10n("yes") or l10n("no")
                local typeText = handler.typeText(record)

                rows[#rows + 1] = {
                    id = item.id,
                    item = item,
                    icon = record.icon,
                    name = name,
                    enchanted = function() return enchantedText end,
                    enchantedValue = enchanted and 1 or 0,
                    filterText = name:lower(),
                    type = typeText,
                    typeText = typeText,
                    tooltip = {
                        key = item.recordId,
                        type = handler.tooltipType,
                        object = item,
                        observer = player,
                    },
                }
            end
        end
    end

    return rows
end

local function makeIconRenderer()
    local ColumnItem = require("scripts.UIToolkit.components.list_items.column_item")

    return function(data, cfg, height)
        local icon = ColumnItem.renderIcon(data, cfg, height)
        local iconImage = icon.content[1]
        iconImage.props.anchor = v2(0.5, 0.5)
        iconImage.props.relativePosition = v2(0.5, 0.5)

        local width = cfg.width or height
        local background = enchantedIcon.makeBackground(v2(width, height), data.enchantedValue == 1, v2(0.5, 0.5))

        return {
            name = "icon_cell",
            type = ui.TYPE.Widget,
            props = { size = v2(width, height) },
            content = ui.content { background, icon },
        }
    end
end

local pickerList = {}

---Creates the configured SimpleTransmog item list view.
---Opts: `mode` (`"transmog"` or `"revert"`), `baseItem` (nil accepts every item
---in transmog mode), `excludedItem`, `actions` (elements appended after the
---filter), `onItemClicked(item, row)`, and `onUpdate()`.
---Rows are built from the player's inventory at call time. The returned view
---is the `itemList.create` result; its `onItemClicked` wrapper passes `row.item`.
---@param opts table
---@return table view from itemList.create
function pickerList.create(opts)
    opts = opts or {}

    local ColumnItem = require("scripts.UIToolkit.components.list_items.column_item")
    local theme = I.UIToolkit.getTheme()
    local listContentWidth = LIST_SIZE.x - SCROLL_WIDTH - theme.Sizes.standardGap
        - 2 * (theme.Sizes.padding + theme.Sizes.border)

    local iconWidth = ROW_HEIGHT
    local typeWidth = 3.5 * ROW_HEIGHT
    local enchantedWidth = 3.5 * ROW_HEIGHT
    local nameWidth = listContentWidth - iconWidth - typeWidth - enchantedWidth
    local textArg = { textAlignH = ui.ALIGNMENT.Start }

    local columns = {
        {
            id = "icon",
            width = iconWidth,
            render = makeIconRenderer(),
            arg = { sz = iconWidth },
            header = false,
        },
        {
            id = "name",
            label = l10n("col_name"),
            width = nameWidth,
            auto = true,
            sortKey = "name",
            render = ColumnItem.renderText,
            arg = textArg,
            alignH = ui.ALIGNMENT.Start,
        },
        {
            id = "type",
            label = l10n("col_type"),
            width = typeWidth,
            sortKey = "typeText",
            render = ColumnItem.renderText,
            arg = textArg,
            alignH = ui.ALIGNMENT.Start,
        },
        {
            id = "enchanted",
            label = l10n("col_enchanted"),
            width = enchantedWidth,
            sortKey = "enchantedValue",
            render = ColumnItem.renderText,
            arg = textArg,
            alignH = ui.ALIGNMENT.Start,
        },
    }

    local rows = buildRows(opts.mode, opts.baseItem, opts.excludedItem)

    local view = itemList.create {
        name = "picker",
        size = LIST_SIZE,
        rowHeight = ROW_HEIGHT,
        scrollWidth = SCROLL_WIDTH,
        columns = columns,
        rows = rows,
        sortColumn = "name",
        sortAscending = true,
        filter = {
            placeholder = l10n("picker_filter_placeholder"),
            width = FILTER_WIDTH,
        },
        padding = {
            horizontal = HORIZONTAL_PADDING,
            vertical = VERTICAL_PADDING,
            headerList = HEADER_LIST_GAP,
            row = ROW_GAP,
            filter = FILTER_BUTTON_GAP,
        },
        actions = opts.actions,
        onItemClicked = function(row)
            if opts.onItemClicked then opts.onItemClicked(row.item, row) end
        end,
        onUpdate = opts.onUpdate,
    }

    return view
end

pickerList.getItemTooltip = getItemTooltip

return pickerList
