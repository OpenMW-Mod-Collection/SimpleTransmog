---@diagnostic disable: missing-fields, assign-type-mismatch, undefined-field, duplicate-set-field
---@omw-context player
local async = require("openmw.async")
local core = require("openmw.core")
local player = require("openmw.self")
local storage = require("openmw.storage")
local types = require("openmw.types")
local ui = require("openmw.ui")
local util = require("openmw.util")
local I = require("openmw.interfaces")

local config = require("scripts.SimpleTransmog.config")
local commonUI = require("scripts.SimpleTransmog.utils.commonUI")
local settingsCache = require("scripts.SimpleTransmog.utils.settingsCache")
local ColumnItem = require("scripts.UIToolkit.components.list_items.column_item")

local v2 = util.vector2
local l10n = core.l10n(config.l10nContext)
local settings = settingsCache.new(storage.globalSection(config.settingsSectionKey), async)

local LIST_SIZE = v2(420, 320)
local ICON_SIZE = config.iconSize
local PICKER_ROW_HEIGHT = 32
local FILTER_WIDTH = LIST_SIZE.x - 72
local FILTER_GAP = v2(6, 0)
local ROW_GAP = v2(0, 8)
local HORIZONTAL_PADDING = v2(8, 0)
local VERTICAL_PADDING = v2(0, 8)
local theme = I.UIToolkit.getTheme()
local FILTER_HEIGHT = (I.MWUI.templates.textNormal.props.textSize or theme.Sizes.textNormal)
    + 2 * (theme.Sizes.padding + theme.Sizes.border)
local BUTTON_HEIGHT = FILTER_HEIGHT
local CONTENT_SIZE = v2(
    LIST_SIZE.x + HORIZONTAL_PADDING.x * 2,
    LIST_SIZE.y + FILTER_HEIGHT + ROW_GAP.y + BUTTON_HEIGHT + ROW_GAP.y + VERTICAL_PADDING.y * 2
)

local root
local list
local filterEdit
local allRows
local onSelect
local onClose
local opened = false
local close

local function destroyPicker()
    if root then
        root:destroy()
        root = nil
    end
    list = nil
    filterEdit = nil
    allRows = nil
end

local function applyFilter(value)
    if not list or not allRows then return end

    local query = tostring(value or ""):lower():match("^%s*(.-)%s*$")
    if query == "" then
        list:setItems(allRows)
        return
    end

    local filtered = {}
    for i = 1, #allRows do
        local row = allRows[i]
        if row.filterText and row.filterText:find(query, 1, true) then
            filtered[#filtered + 1] = row
        end
    end
    list:setItems(filtered)
end

local function createFilter()
    filterEdit = I.UIToolkit.Components.textEdit {
        placeholder = l10n("picker_filter_placeholder"),
        width = FILTER_WIDTH,
        onValueChanged = applyFilter,
    }
    return filterEdit.element
end

local function createCancelButton()
    local button = I.UIToolkit.Components.textButton {
        name = "picker_cancel_button",
        text = l10n("button_cancel"),
        onClick = close,
    }
    return button.element
end

local function makeInterval(size)
    return {
        template = I.MWUI.templates.interval,
        props = { size = size },
    }
end

local function buildContent()
    return ui.content {
        {
            name = "picker_content",
            type = ui.TYPE.Widget,
            props = { size = CONTENT_SIZE },
            content = ui.content {
                {
                    name = "picker_filter_row",
                    type = ui.TYPE.Flex,
                    props = {
                        horizontal = true,
                        autoSize = true,
                        position = v2(HORIZONTAL_PADDING.x, VERTICAL_PADDING.y),
                        align = ui.ALIGNMENT.Start,
                        arrange = ui.ALIGNMENT.Center,
                    },
                    content = ui.content {
                        {
                            name = "picker_filter_label",
                            template = I.MWUI.templates.textNormal,
                            props = { text = l10n("label_filter") },
                        },
                        makeInterval(FILTER_GAP),
                        createFilter(),
                    },
                },
                {
                    name = "picker_list_holder",
                    type = ui.TYPE.Widget,
                    props = {
                        size = LIST_SIZE,
                        position = v2(
                            HORIZONTAL_PADDING.x,
                            VERTICAL_PADDING.y + FILTER_HEIGHT + ROW_GAP.y
                        ),
                    },
                    content = ui.content { list.element },
                },
                {
                    name = "picker_button_row",
                    type = ui.TYPE.Flex,
                    props = {
                        horizontal = true,
                        autoSize = false,
                        size = v2(LIST_SIZE.x, BUTTON_HEIGHT),
                        position = v2(
                            HORIZONTAL_PADDING.x,
                            VERTICAL_PADDING.y + FILTER_HEIGHT + ROW_GAP.y + LIST_SIZE.y + ROW_GAP.y
                        ),
                        align = ui.ALIGNMENT.End,
                        arrange = ui.ALIGNMENT.Center,
                    },
                    content = ui.content { createCancelButton() },
                },
            },
        },
    }
end

local function createWindow(content)
    local window = commonUI.createWindow {
        name = "SimpleTransmog_picker",
        title = l10n("picker_name"),
        template = I.MWUI.templates.padding,
        content = content,
    }

    function window:destroy()
        if not self.element then return end
        I.UIToolkit.destroy(self.element, true)
        self.element = nil
        self.body = nil
        self.title = nil
    end

    return window
end

local function finishClose(notifyMenu)
    if not opened then return end

    local callback = onClose
    onSelect = nil
    onClose = nil

    opened = false
    if notifyMenu and callback then callback() end
    destroyPicker()
end

close = function()
    finishClose(true)
end

local function dismiss()
    finishClose(false)
end

local TOOLTIP_TYPES = I.UTKTooltips and I.UTKTooltips.TYPE or {}

local function sameType(baseRecord, record)
    return record.type == baseRecord.type
end

local ITEM_TYPE_HANDLERS = {
    [types.Armor] = {
        tooltipType = TOOLTIP_TYPES.Armor,
        matches = sameType,
    },
    [types.Clothing] = {
        tooltipType = TOOLTIP_TYPES.Clothing,
        matches = sameType,
    },
    [types.Weapon] = {
        tooltipType = TOOLTIP_TYPES.Weapon,
        matches = function(baseRecord, record)
            if (settings.WeaponMatching or "same_type") == "any_weapon" then return true end
            return sameType(baseRecord, record)
        end,
    },
}

local function getHandler(item)
    return item and ITEM_TYPE_HANDLERS[item.type] or nil
end

local function isEligibleItem(item)
    return getHandler(item) ~= nil
end

local function getRecord(item)
    return item.type.records[item.recordId]
end

local function tooltipType(item)
    local handler = getHandler(item)
    return handler and handler.tooltipType or nil
end

local function getItemTooltip(item)
    if not item or not item:isValid() then return nil end

    local tipType = tooltipType(item)
    if not tipType then return nil end

    return {
        key = item.recordId,
        type = tipType,
        object = item,
        observer = player,
    }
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

local function buildRows(baseItem, excludedItem)
    local rows = {}
    local items = types.Actor.inventory(player):getAll()
    local excludedId = excludedItem and excludedItem:isValid() and excludedItem.id or nil

    for i = 1, #items do
        local item = items[i]
        local excluded = excludedId and item.id == excludedId
        if not excluded and isEligibleItem(item) and matches(baseItem, item) then
            local record = getRecord(item)
            if record then
                local name = record.name or item.recordId
                if item.count and item.count > 1 then
                    name = name .. " (" .. item.count .. ")"
                end

                local itemType = tostring(record.type)
                local enchanted = (record.enchant or "") ~= ""
                local enchantedText = enchanted and l10n("yes") or l10n("no")

                rows[#rows + 1] = {
                    id = item.id,
                    item = item,
                    icon = record.icon,
                    name = name,
                    itemType = itemType,
                    enchanted = function() return enchantedText end,
                    enchantedValue = enchanted and 1 or 0,
                    filterText = (name .. " " .. itemType .. " " .. enchantedText .. " "
                        .. (record.enchant or "") .. (enchanted and " enchanted" or "")):lower(),
                    weight = record.weight or 0,
                    value = record.value or 0,
                    tooltip = {
                        key = item.recordId,
                        type = tooltipType(item),
                        object = item,
                        observer = player,
                    },
                }
            end
        end
    end

    return rows
end

local function createList(baseItem, excludedItem)

    local provider = ColumnItem:new()
    provider:init({
        { id = "icon", render = ColumnItem.renderIcon, width = ICON_SIZE, arg = { sz = ICON_SIZE } },
        { id = "name", render = ColumnItem.renderText },
        {
            id = "enchanted",
            render = ColumnItem.renderText,
            width = 1.5 * PICKER_ROW_HEIGHT,
            arg = { textAlignH = ui.ALIGNMENT.Center },
        },
        {
            id = "weight",
            render = ColumnItem.renderText,
            width = 1.5 * PICKER_ROW_HEIGHT,
            arg = { textAlignH = ui.ALIGNMENT.End },
        },
        {
            id = "value",
            render = ColumnItem.renderText,
            width = 2 * PICKER_ROW_HEIGHT,
            arg = { textAlignH = ui.ALIGNMENT.End },
        },
    }, PICKER_ROW_HEIGHT)

    list = I.UIToolkit.Components.itemList {
        provider = provider,
        size = LIST_SIZE,
        onItemClicked = function(data)
            local item = data.item
            local callback = onSelect
            close()
            if callback and item then callback(item) end
        end,
    }
    allRows = buildRows(baseItem, excludedItem)
    list:setItems(allRows)

    return list.element
end

local function open(_mode, baseItem, excludedItem, callback, closeCallback)
    dismiss()

    onSelect = callback
    onClose = closeCallback
    list = createList(baseItem, excludedItem)

    root = createWindow(buildContent())

    opened = true
end

local function isOpen()
    return opened
end

return {
    open = open,
    close = close,
    dismiss = dismiss,
    isOpen = isOpen,
    getItemTooltip = getItemTooltip,
}
