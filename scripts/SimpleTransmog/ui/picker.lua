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
local enchantedIcon = require("scripts.SimpleTransmog.utils.enchantedIcon")
local settingsCache = require("scripts.SimpleTransmog.utils.settingsCache")
local ColumnItem = require("scripts.UIToolkit.components.list_items.column_item")

local v2 = util.vector2
local l10n = core.l10n(config.l10nContext)
local settings = settingsCache.new(storage.globalSection(config.settingsSectionKey), async)

local NORMAL_TEXT_COLOR = I.MWUI.templates.textNormal.props.textColor
local function gmstColor(name, fallback)
    local value = core.getGMST(name)
    return value and util.color.commaString(value) or fallback
end
local HOVER_TEXT_COLOR = gmstColor("FontColor_color_normal_over", NORMAL_TEXT_COLOR)
local PRESSED_TEXT_COLOR = gmstColor("FontColor_color_normal_pressed", HOVER_TEXT_COLOR)
local SELECTED_TEXT_COLOR = gmstColor("FontColor_color_link", NORMAL_TEXT_COLOR)
local SELECTED_HOVER_TEXT_COLOR = gmstColor("FontColor_color_link_over", HOVER_TEXT_COLOR)
local SELECTED_PRESSED_TEXT_COLOR = gmstColor("FontColor_color_link_pressed", PRESSED_TEXT_COLOR)
local SORT_ICON_COLOR = util.color.rgb(1, 0.8, 0.2)

local SORT_ASC_TEXTURE = ui.texture { path = "icons/UIToolkit/sort_asc.dds" }
local SORT_DESC_TEXTURE = ui.texture { path = "icons/UIToolkit/sort_desc.dds" }
local SORT_DEFAULT_TEXTURE = ui.texture { path = "icons/UIToolkit/sort_default.dds" }
local SORT_ICON_SIZE = 16
local SORT_ICON_GAP = 4

local LIST_SIZE = v2(620, 420)
local PICKER_ROW_HEIGHT = 32
local FILTER_WIDTH = LIST_SIZE.x - 72
local FILTER_BUTTON_GAP = v2(4, 0)
local ROW_GAP = v2(0, 8)
local HEADER_LIST_GAP = v2(0, 1)
local HORIZONTAL_PADDING = v2(8, 0)
local VERTICAL_PADDING = v2(0, 8)
local theme = I.UIToolkit.getTheme()
local FILTER_HEIGHT = (I.MWUI.templates.textNormal.props.textSize or theme.Sizes.textNormal)
    + 2 * (theme.Sizes.padding + theme.Sizes.border)
local HEADER_HEIGHT = (I.MWUI.templates.textNormal.props.textSize or theme.Sizes.textNormal)
    + 2 * theme.Sizes.padding
local BUTTON_HEIGHT = FILTER_HEIGHT

local SCROLL_WIDTH = 14
local LIST_CONTENT_WIDTH = LIST_SIZE.x - SCROLL_WIDTH - theme.Sizes.standardGap
    - 2 * (theme.Sizes.padding + theme.Sizes.border)

local COLUMN_ICON_WIDTH = PICKER_ROW_HEIGHT
local COLUMN_ENCHANTED_WIDTH = 3.5 * PICKER_ROW_HEIGHT
local COLUMN_TYPE_WIDTH = 3.5 * PICKER_ROW_HEIGHT
local COLUMN_NAME_WIDTH = LIST_CONTENT_WIDTH - COLUMN_ICON_WIDTH
    - COLUMN_ENCHANTED_WIDTH - COLUMN_TYPE_WIDTH

local HEADER_LABEL_KEYS = {
    name = "col_name",
    type = "col_type",
    enchanted = "col_enchanted",
}
local SORT_KEYS = {
    name = "name",
    type = "typeText",
    enchanted = "enchantedValue",
}
local sortColumn = "name"
local sortAscending = true
local headerTexts = {}
local headerIcons = {}
local headerHovered = {}
local headerPressed = {}
local filterValue = ""
local setSort

local CONTENT_SIZE = v2(
    LIST_SIZE.x + HORIZONTAL_PADDING.x * 2,
    LIST_SIZE.y + HEADER_HEIGHT + BUTTON_HEIGHT + HEADER_LIST_GAP.y + ROW_GAP.y + VERTICAL_PADDING.y * 2
)

local root
local list
local textInputFocused = false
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
    headerTexts = {}
    headerIcons = {}
    headerHovered = {}
    headerPressed = {}
    textInputFocused = false
    filterValue = ""
end

local function sortRows()
    if not allRows then return end

    local key = SORT_KEYS[sortColumn]
    table.sort(allRows, function(a, b)
        local left, right = a[key], b[key]
        if type(left) == "function" then left = left() end
        if type(right) == "function" then right = right() end
        if left == right then
            local nameA = a.filterText or tostring(a.name):lower()
            local nameB = b.filterText or tostring(b.name):lower()
            if nameA ~= nameB then return nameA < nameB end
            return tostring(a.id) < tostring(b.id)
        end
        if sortAscending then return left < right end
        return left > right
    end)
end

local function headerText(column)
    return l10n(HEADER_LABEL_KEYS[column])
end

local function headerColor(column)
    local selected = column == sortColumn
    if headerPressed[column] then
        return selected and SELECTED_PRESSED_TEXT_COLOR or PRESSED_TEXT_COLOR
    end
    if headerHovered[column] then
        return selected and SELECTED_HOVER_TEXT_COLOR or HOVER_TEXT_COLOR
    end
    return selected and SELECTED_TEXT_COLOR or NORMAL_TEXT_COLOR
end

local function sortIconResource(column)
    if column ~= sortColumn then return SORT_DEFAULT_TEXTURE end
    return sortAscending and SORT_ASC_TEXTURE or SORT_DESC_TEXTURE
end

local function paintHeader(column)
    local text = headerTexts[column]
    if not text then return end
    text.props.textColor = headerColor(column)
    if root then root:update() end
end

local function refreshHeaders()
    local changed = false
    for column, text in pairs(headerTexts) do
        local icon = headerIcons[column]
        local label = headerText(column)
        local color = headerColor(column)
        local resource = sortIconResource(column)
        local visible = column == sortColumn

        if text.props.text ~= label then
            text.props.text = label
            changed = true
        end
        if text.props.textColor ~= color then
            text.props.textColor = color
            changed = true
        end
        if icon then
            if icon.props.resource ~= resource then
                icon.props.resource = resource
                changed = true
            end
            if icon.props.visible ~= visible then
                icon.props.visible = visible
                changed = true
            end
            local iconWidth = visible and SORT_ICON_SIZE or 0
            local currentSize = icon.props.size
            if not currentSize or currentSize.x ~= iconWidth or currentSize.y ~= iconWidth then
                icon.props.size = v2(iconWidth, iconWidth)
                changed = true
            end
        end
    end
    if changed and root then root:update() end
end

local function applyFilter(value)
    if not list or not allRows then return end
    filterValue = value or ""

    local query = tostring(filterValue):lower():match("^%s*(.-)%s*$")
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

local function trackTextEditFocus(component)
    local layout = component and component.element and component.element.layout
    local editLayout = layout and layout.content and layout.content[1]
    local edit = editLayout and (editLayout.layout or editLayout)
    if not edit then return end

    local events = edit.events or {}
    local onFocusGain = events.focusGain
    local onFocusLoss = events.focusLoss

    events.focusGain = async:callback(function(...)
        textInputFocused = true
        if onFocusGain then onFocusGain(...) end
    end)
    events.focusLoss = async:callback(function(...)
        textInputFocused = false
        if onFocusLoss then onFocusLoss(...) end
    end)
    edit.events = events

    if editLayout.layout then editLayout:update() end
    component.element:update()
end

setSort = function(column)
    if not SORT_KEYS[column] then return end

    if sortColumn == column then
        sortAscending = not sortAscending
    else
        sortColumn = column
        sortAscending = true
    end

    sortRows()
    refreshHeaders()
    applyFilter(filterValue)
end

local function createFilter()
    filterEdit = I.UIToolkit.Components.textEdit {
        placeholder = l10n("picker_filter_placeholder"),
        width = FILTER_WIDTH,
        onValueChanged = applyFilter,
    }
    trackTextEditFocus(filterEdit)
    return filterEdit.element
end

local function createCancelButton()
    local button = I.UIToolkit.Components.textButton {
        name = "picker_cancel_button",
        text = l10n("button_cancel"),
        background = { opacity = 0 },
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

local function makeHeaderCell(name, column, x, width, textAlignH)
    local align = textAlignH or ui.ALIGNMENT.Start
    local visible = column == sortColumn
    local color = headerColor(column)

    local text = {
        name = name .. "_text",
        template = I.MWUI.templates.textNormal,
        props = {
            text = headerText(column),
            textColor = color,
            autoSize = true,
            textAlignV = ui.ALIGNMENT.Center,
            textAlignH = align,
            ignorePointerEvents = true,
        },
    }

    local gap = makeInterval(v2(SORT_ICON_GAP, 0))
    gap.props.ignorePointerEvents = true

    local icon = {
        name = name .. "_sort_icon",
        type = ui.TYPE.Image,
        props = {
            resource = sortIconResource(column),
            color = SORT_ICON_COLOR,
            size = visible and v2(SORT_ICON_SIZE, SORT_ICON_SIZE) or v2(0, 0),
            visible = visible,
            ignorePointerEvents = true,
        },
    }

    local items = align == ui.ALIGNMENT.End and { icon, gap, text } or { text, gap, icon }

    return {
        name = name,
        type = ui.TYPE.Widget,
        props = {
            position = v2(x, 0),
            size = v2(width, HEADER_HEIGHT),
        },
        userData = {
            textLayout = text,
            iconLayout = icon,
        },
        content = ui.content {
            {
                name = name .. "_group",
                type = ui.TYPE.Flex,
                props = {
                    horizontal = true,
                    autoSize = true,
                    align = align,
                    arrange = ui.ALIGNMENT.Center,
                    ignorePointerEvents = true,
                },
                content = ui.content(items),
            },
        },
        events = {
            focusGain = async:callback(function()
                headerHovered[column] = true
                paintHeader(column)
            end),
            focusLoss = async:callback(function()
                headerHovered[column] = nil
                headerPressed[column] = nil
                paintHeader(column)
            end),
            mousePress = async:callback(function(data)
                if not data or data.button ~= 1 then return end
                headerPressed[column] = true
                paintHeader(column)
            end),
            mouseRelease = async:callback(function(data)
                if not data or data.button ~= 1 then return end
                headerPressed[column] = nil
                paintHeader(column)
            end),
            mouseClick = async:callback(function()
                if setSort then setSort(column) end
            end),
        },
    }
end

local function buildHeaderRow()
    local nameX = COLUMN_ICON_WIDTH
    local typeX = nameX + COLUMN_NAME_WIDTH
    local enchantedX = typeX + COLUMN_TYPE_WIDTH

    return {
        name = "picker_header_row",
        type = ui.TYPE.Widget,
        props = {
            size = v2(LIST_CONTENT_WIDTH, HEADER_HEIGHT),
            position = v2(
                HORIZONTAL_PADDING.x + theme.Sizes.padding + theme.Sizes.border,
                VERTICAL_PADDING.y
            ),
        },
        content = ui.content {
            makeHeaderCell("picker_header_name", "name", nameX, COLUMN_NAME_WIDTH, ui.ALIGNMENT.Start),
            makeHeaderCell("picker_header_type", "type", typeX, COLUMN_TYPE_WIDTH, ui.ALIGNMENT.Start),
            makeHeaderCell("picker_header_enchanted", "enchanted", enchantedX, COLUMN_ENCHANTED_WIDTH, ui.ALIGNMENT.Start),
        },
    }
end

local function buildContent()
    return ui.content {
        {
            name = "picker_content",
            type = ui.TYPE.Widget,
            props = { size = CONTENT_SIZE },
            content = ui.content {
                buildHeaderRow(),
                {
                    name = "picker_list_holder",
                    type = ui.TYPE.Widget,
                    props = {
                        size = LIST_SIZE,
                        position = v2(
                            HORIZONTAL_PADDING.x,
                            VERTICAL_PADDING.y + HEADER_HEIGHT + HEADER_LIST_GAP.y
                        ),
                    },
                    content = ui.content { list.element },
                },
                {
                    name = "picker_action_row",
                    type = ui.TYPE.Flex,
                    props = {
                        horizontal = true,
                        autoSize = false,
                        size = v2(LIST_SIZE.x, BUTTON_HEIGHT),
                        position = v2(
                            HORIZONTAL_PADDING.x,
                            VERTICAL_PADDING.y + HEADER_HEIGHT + HEADER_LIST_GAP.y + LIST_SIZE.y + ROW_GAP.y
                        ),
                        align = ui.ALIGNMENT.End,
                        arrange = ui.ALIGNMENT.Center,
                    },
                    content = ui.content {
                        createFilter(),
                        makeInterval(FILTER_BUTTON_GAP),
                        createCancelButton(),
                    },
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

local HEADER_COLUMN_ORDER = { "name", "type", "enchanted" }

local function captureHeaderCells()
    if not root or not root.body then return end

    local pickerContent = root.body.content[1].content[1]
    local headerContent = pickerContent.content[1].content
    for i = 1, #HEADER_COLUMN_ORDER do
        local column = HEADER_COLUMN_ORDER[i]
        local cell = headerContent[i]
        headerTexts[column] = cell.userData.textLayout
        headerIcons[column] = cell.userData.iconLayout
    end
    refreshHeaders()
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

local TOOLTIP_TYPES = I.UTKTooltips.TYPE

local function sameType(baseRecord, record)
    return record.type == baseRecord.type
end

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

local ITEM_TYPE_HANDLERS = {
    [types.Armor] = {
        tooltipType = TOOLTIP_TYPES.Armor,
        matches = sameType,
        typeText = function(record)
            return l10n(ARMOR_SLOT_LABEL_KEYS[record.type])
        end,
    },
    [types.Clothing] = {
        tooltipType = TOOLTIP_TYPES.Clothing,
        matches = sameType,
        typeText = function(record)
            return l10n(CLOTHING_SLOT_LABEL_KEYS[record.type])
        end,
    },
    [types.Weapon] = {
        tooltipType = TOOLTIP_TYPES.Weapon,
        matches = function(baseRecord, record)
            if (settings.WeaponMatching or "same_type") == "any_weapon" then return true end
            return sameType(baseRecord, record)
        end,
        typeText = function(record)
            return l10n(WEAPON_TYPE_LABEL_KEYS[record.type])
        end,
    },
}

local function getHandler(item)
    return item and ITEM_TYPE_HANDLERS[item.type] or nil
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
        local handler = getHandler(item)
        if not excluded and handler and matches(baseItem, item) then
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

local function renderIconWithEnchantment(data, cfg, height)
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

local function createList(baseItem, excludedItem)

    local provider = ColumnItem:new()
    provider:init({
        { id = "icon", render = renderIconWithEnchantment, width = COLUMN_ICON_WIDTH, arg = { sz = COLUMN_ICON_WIDTH } },
        {
            id = "name",
            render = ColumnItem.renderText,
            arg = { textAlignH = ui.ALIGNMENT.Start },
        },
        {
            id = "type",
            render = ColumnItem.renderText,
            width = COLUMN_TYPE_WIDTH,
            arg = { textAlignH = ui.ALIGNMENT.Start },
        },
        {
            id = "enchanted",
            render = ColumnItem.renderText,
            width = COLUMN_ENCHANTED_WIDTH,
            arg = { textAlignH = ui.ALIGNMENT.Start },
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
    sortRows()
    list:setItems(allRows)
end

local function open(_mode, baseItem, excludedItem, callback, closeCallback)
    dismiss()

    onSelect = callback
    onClose = closeCallback

    createList(baseItem, excludedItem)
    root = createWindow(buildContent())
    captureHeaderCells()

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
    isTextInputFocused = function() return textInputFocused end,
    getItemTooltip = getItemTooltip,
}
