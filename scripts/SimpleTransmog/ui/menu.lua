---@diagnostic disable: missing-fields, assign-type-mismatch, undefined-field
---@omw-context player
local async = require("openmw.async")
local core = require("openmw.core")
local ui = require("openmw.ui")
local util = require("openmw.util")
local I = require("openmw.interfaces")

local config = require("scripts.SimpleTransmog.config")
local enchantedIcon = require("scripts.SimpleTransmog.utils.enchantedIcon")
local menuWindow = require("scripts.SimpleTransmog.ui.menuWindow")
local picker = require("scripts.SimpleTransmog.ui.picker")

local v2 = util.vector2
local l10n = core.l10n(config.l10nContext)

local HORIZONTAL_PADDING = v2(8, 0)
local VERTICAL_PADDING = v2(0, 8)
local ICON_SIZE = v2(config.iconSize, config.iconSize)
local ICON_DRAW_SIZE = v2(38, 38)
local ICON_OFFSET = v2((ICON_SIZE.x - ICON_DRAW_SIZE.x) / 2, (ICON_SIZE.y - ICON_DRAW_SIZE.y) / 2)
local SLOT_WIDTH = config.iconSize * 2
local SLOT_LABEL_HEIGHT = I.MWUI.templates.textNormal.props.textSize or 16
local SLOT_GAP = v2(18, 0)
local BUTTON_GAP = v2(6, 0)
local SWAP_ICON_SIZE = ICON_SIZE
local SWAP_TEXTURE = ui.texture { path = "textures/SimpleTransmog/back-forth.png" }
local NORMAL_TEXT_COLOR = I.MWUI.templates.textNormal.props.textColor
local function gmstColor(name, fallback)
    local value = core.getGMST(name)
    return value and util.color.commaString(value) or fallback
end
local HOVER_TEXT_COLOR = gmstColor("FontColor_color_normal_over", NORMAL_TEXT_COLOR)
local PRESSED_TEXT_COLOR = gmstColor("FontColor_color_normal_pressed", HOVER_TEXT_COLOR)
local SELECTED_TEXT_COLOR = gmstColor("FontColor_color_link", NORMAL_TEXT_COLOR)
local INTERVAL = { template = I.MWUI.templates.interval }
local NAME_INPUT_WIDTH = 220
local ROW_GAP = v2(0, 24)
local ACTION_ROW_GAP = v2(0, 6)

local root
local textInputFocused = false
local nameEdit
local baseIcon
local baseEnchantedBg
local appearanceIcon
local appearanceEnchantedBg
local baseLabel
local appearanceLabel
local close

local state = {
    baseItem = nil,
    appearanceItem = nil,
    nameText = "",
    nameEdited = false,
}

local function makeInterval(size)
    return {
        template = I.MWUI.templates.interval,
        props = { size = size },
    }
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

local function makeItemSlot(name, labelKey, onIconClick, getTooltipItem)
    local icon = {
        type = ui.TYPE.Image,
        props = {
            resource = nil,
            position = ICON_OFFSET,
            size = ICON_DRAW_SIZE,
            visible = false,
        },
    }

    local enchantedBg = enchantedIcon.makeBackground(ICON_DRAW_SIZE, false)
    enchantedBg.props.position = ICON_OFFSET

    local boxFiller = {
        name = name .. "_size",
        type = ui.TYPE.Widget,
        props = { size = ICON_SIZE },
    }

    local hovered = false
    local pressed = false
    local selectedSlot = false

    local function labelColor()
        if selectedSlot then return SELECTED_TEXT_COLOR end
        if pressed then return PRESSED_TEXT_COLOR end
        if hovered then return HOVER_TEXT_COLOR end
        return NORMAL_TEXT_COLOR
    end

    local label = {
        name = name .. "_label",
        template = I.MWUI.templates.textNormal,
        props = {
            text = l10n(labelKey),
            size = v2(SLOT_WIDTH, SLOT_LABEL_HEIGHT),
            autoSize = false,
            textAlignH = ui.ALIGNMENT.Center,
            textAlignV = ui.ALIGNMENT.Center,
            textColor = labelColor(),
        },
    }

    label.userData = {
        setSelected = function(value)
            selectedSlot = value == true
            label.props.textColor = labelColor()
        end,
    }

    local function paintLabel()
        label.props.textColor = labelColor()
        if root then root:update() end
    end

    local iconBox = {
        name = name .. "_icon",
        template = I.MWUI.templates.box,
        content = ui.content {
            boxFiller,
            enchantedBg,
            icon,
        },
        events = {
            mousePress = async:callback(function(data)
                if data.button ~= 1 then return end
                pressed = true
                paintLabel()
                I.UTKTooltips.setTooltip(nil)
                onIconClick()
            end),
            mouseRelease = async:callback(function(data)
                if data.button ~= 1 then return end
                pressed = false
                paintLabel()
            end),
            focusGain = async:callback(function()
                hovered = true
                paintLabel()
                local item = getTooltipItem and getTooltipItem() or nil
                local tooltip = picker.getItemTooltip(item)
                if not tooltip then return end
                I.UTKTooltips.setTooltip(tooltip, {
                    isAlive = function() return root ~= nil end,
                })
            end),
            focusLoss = async:callback(function()
                hovered = false
                pressed = false
                paintLabel()
                I.UTKTooltips.setTooltip(nil)
            end),
            mouseMove = async:callback(function(e)
                I.UIToolkit.setCursorPos(e.position)
            end),
        },
    }

    return icon, enchantedBg, label, {
        name = name,
        type = ui.TYPE.Flex,
        props = {
            horizontal = false,
            autoSize = true,
            align = ui.ALIGNMENT.Start,
            arrange = ui.ALIGNMENT.Center,
        },
        content = ui.content {
            iconBox,
            INTERVAL,
            label,
        },
    }
end

local function makeSwapIcon()
    return {
        name = "swap_icon",
        type = ui.TYPE.Image,
        props = {
            resource = SWAP_TEXTURE,
            size = SWAP_ICON_SIZE,
            color = NORMAL_TEXT_COLOR,
        },
    }
end

local function getRecord(item)
    if not item or not item:isValid() then return nil end
    return item.type.records[item.recordId]
end

local function getItemName(item)
    local record = getRecord(item)
    if not record then return "" end
    return record.name or item.recordId
end

local function setNameText(text)
    state.nameText = text or ""
    if not nameEdit then return end
    nameEdit:setValue(state.nameText)
end

local textureCache = {}

local function getTexture(path)
    if not path or path == "" then return nil end
    if not textureCache[path] then
        textureCache[path] = ui.texture { path = path }
    end
    return textureCache[path]
end

local function setSlotItem(icon, enchantedBg, item)
    local record = item and item:isValid() and getRecord(item) or nil
    local resource = record and getTexture(record.icon) or nil

    if icon then
        icon.props.resource = resource
        icon.props.visible = resource ~= nil
    end
    if enchantedBg then
        enchantedBg.props.visible = record ~= nil and record.enchant ~= nil
    end
    if root then root:update() end
end

local function setSlotHighlight(mode)
    if baseLabel then baseLabel.userData.setSelected(mode == "base") end
    if appearanceLabel then appearanceLabel.userData.setSelected(mode == "appearance") end
    if root then root:update() end
end

local function setBaseItem(item)
    state.baseItem = item
    setSlotItem(baseIcon, baseEnchantedBg, item)
end

local function setAppearanceItem(item)
    state.appearanceItem = item
    setSlotItem(appearanceIcon, appearanceEnchantedBg, item)
    if not state.nameEdited then setNameText(getItemName(item)) end
end

local function requestApply()
    if not state.baseItem or not state.baseItem:isValid() then
        ui.showMessage(l10n("status_select_base"))
        return
    end
    if not state.appearanceItem or not state.appearanceItem:isValid() then
        ui.showMessage(l10n("status_select_appearance"))
        return
    end

    -- Transmog execution will be wired to the global script once the picker exists.
    ui.showMessage(l10n("status_error"))
end

local function makeNameField()
    nameEdit = I.UIToolkit.Components.textEdit({
        default = state.nameText,
        placeholder = l10n("new_item_name_placeholder"),
        width = NAME_INPUT_WIDTH,
        onValueChanged = function(value)
            state.nameEdited = true
            state.nameText = value or ""
        end,
    })
    trackTextEditFocus(nameEdit)

    return nameEdit.element
end

local function makeButton(name, labelKey, onClick)
    local button = I.UIToolkit.Components.textButton({
        name = name,
        text = l10n(labelKey),
        background = { opacity = 0 },
        onClick = onClick,
    })

    return button.element
end

local function buildIconRow()
    local baseSlotIcon, baseSlotEnchantedBg, baseSlotLabel, baseSlot = makeItemSlot("base_slot", "label_base", function()
        picker.open("base", state.appearanceItem, state.appearanceItem, setBaseItem, function()
            setSlotHighlight(nil)
        end)
        setSlotHighlight("base")
    end, function()
        return state.baseItem
    end)
    local appearanceSlotIcon, appearanceSlotEnchantedBg, appearanceSlotLabel, appearanceSlot = makeItemSlot("appearance_slot", "label_appearance", function()
        picker.open("appearance", state.baseItem, state.baseItem, setAppearanceItem, function()
            setSlotHighlight(nil)
        end)
        setSlotHighlight("appearance")
    end, function()
        return state.appearanceItem
    end)

    baseIcon = baseSlotIcon
    baseEnchantedBg = baseSlotEnchantedBg
    appearanceIcon = appearanceSlotIcon
    appearanceEnchantedBg = appearanceSlotEnchantedBg
    baseLabel = baseSlotLabel
    appearanceLabel = appearanceSlotLabel

    return {
        name = "icon_row",
        type = ui.TYPE.Flex,
        props = {
            horizontal = true,
            autoSize = true,
            align = ui.ALIGNMENT.Center,
            arrange = ui.ALIGNMENT.Center,
        },
        content = ui.content {
            baseSlot,
            makeInterval(SLOT_GAP),
            makeSwapIcon(),
            makeInterval(SLOT_GAP),
            appearanceSlot,
        },
    }
end

local function buildInputRow()
    return {
        name = "input_row",
        type = ui.TYPE.Flex,
        props = {
            horizontal = true,
            autoSize = true,
            align = ui.ALIGNMENT.Center,
            arrange = ui.ALIGNMENT.End,
        },
        content = ui.content {
            makeNameField(),
            makeInterval(BUTTON_GAP),
            makeButton("create_button", "button_create", requestApply),
        },
    }
end

local function buildActionRow()
    return {
        name = "action_row",
        type = ui.TYPE.Flex,
        props = {
            horizontal = false,
            autoSize = true,
            align = ui.ALIGNMENT.Start,
            arrange = ui.ALIGNMENT.End,
        },
        content = ui.content {
            buildInputRow(),
            makeInterval(ACTION_ROW_GAP),
            makeButton("cancel_button", "button_cancel", close),
        },
    }
end

local function buildContent()
    return ui.content {
        buildIconRow(),
        makeInterval(ROW_GAP),
        buildActionRow(),
    }
end

local function createRoot()
    root = menuWindow.create {
        template = I.MWUI.templates.padding,
        content = ui.content {
            {
                name = "content",
                type = ui.TYPE.Flex,
                props = {
                    horizontal = false,
                    autoSize = true,
                    align = ui.ALIGNMENT.Center,
                    arrange = ui.ALIGNMENT.Center,
                },
                content = ui.content {
                    makeInterval(VERTICAL_PADDING),
                    {
                        name = "content_row",
                        type = ui.TYPE.Flex,
                        props = {
                            horizontal = true,
                            autoSize = true,
                            align = ui.ALIGNMENT.Center,
                            arrange = ui.ALIGNMENT.Center,
                        },
                        content = ui.content {
                            makeInterval(HORIZONTAL_PADDING),
                            {
                                name = "content_column",
                                type = ui.TYPE.Flex,
                                props = {
                                    horizontal = false,
                                    autoSize = true,
                                    align = ui.ALIGNMENT.Center,
                                    arrange = ui.ALIGNMENT.Center,
                                },
                                content = buildContent(),
                            },
                            makeInterval(HORIZONTAL_PADDING),
                        },
                    },
                    makeInterval(VERTICAL_PADDING),
                },
            },
        },
    }
end

local function isOpen()
    return root ~= nil
end

local function open()
    if root then return end
    I.UI.addMode("Interface", { windows = {} })
    createRoot()
end

close = function()
    if not root then return end
    if picker.isOpen() then picker.dismiss() end
    root:destroy()
    I.UTKTooltips.setTooltip(nil)
    root = nil
    textInputFocused = false
    nameEdit = nil
    baseIcon = nil
    baseEnchantedBg = nil
    appearanceIcon = nil
    appearanceEnchantedBg = nil
    baseLabel = nil
    appearanceLabel = nil
    state.baseItem = nil
    state.appearanceItem = nil
    state.nameText = ""
    state.nameEdited = false
    I.UI.removeMode("Interface")
end

local function toggle()
    if root then close() else open() end
end

return {
    open = open,
    close = close,
    toggle = toggle,
    isOpen = isOpen,
    isTextInputFocused = function() return textInputFocused end,
    setBaseItem = setBaseItem,
    setAppearanceItem = setAppearanceItem,
}
