---@diagnostic disable: missing-fields, assign-type-mismatch, undefined-field
---@omw-context player

local async = require("openmw.async")
local core = require("openmw.core")
local I = require("openmw.interfaces")
local storage = require("openmw.storage")
local ui = require("openmw.ui")

local itemSlot = require("scripts.SimpleTransmog.ui.templates.itemSlot")
local menuFrame = require("scripts.SimpleTransmog.ui.templates.menuFrame")
local menuStyle = require("scripts.SimpleTransmog.ui.templates.menuStyle")
local picker = require("scripts.SimpleTransmog.ui.picker")
local settingsCache = require("scripts.SimpleTransmog.utils.settingsCache")
local transmog = require("scripts.SimpleTransmog.transmog")
local widgets = require("scripts.SimpleTransmog.ui.templates.widgets")

local l10n = core.l10n("SimpleTransmog")
local settings = settingsCache.new(storage.playerSection("SettingsSimpleTransmog"), async)

local SWAP_TEXTURE = ui.texture { path = "textures/SimpleTransmog/back-forth.png" }
local SWAP_ICON_SIZE = menuStyle.ICON_SIZE

local root
local textInputFocused = false
local nameEdit
local baseSlot
local appearanceSlot

local state = {
    baseItem = nil,
    appearanceItem = nil,
    nameText = "",
    nameEdited = false,
}

local transmogMenu = {
    onSwitchToUntransmog = nil,
}

local function updateRoot()
    if root then root:update() end
end

local function makeButton(name, text, onClick)
    local button = I.UIToolkit.Components.textButton {
        name = name,
        text = text,
        background = { opacity = 0 },
        onClick = onClick,
    }
    return button.element
end

local function close()
    if not root then return end
    if picker.isOpen() then picker.dismiss() end
    root:destroy()
    I.UTKTooltips.setTooltip(nil)
    root = nil
    textInputFocused = false
    nameEdit = nil
    baseSlot = nil
    appearanceSlot = nil
    state.baseItem = nil
    state.appearanceItem = nil
    state.nameText = ""
    state.nameEdited = false
    I.UI.removeMode("Interface")
end

local function showTooltip(item)
    local tooltip = picker.getItemTooltip(item)
    if not tooltip then return end
    I.UTKTooltips.setTooltip(tooltip, {
        isAlive = function() return root ~= nil end,
    })
end

local function clearTooltip()
    I.UTKTooltips.setTooltip(nil)
end

local function getItemName(item)
    if not item or not item:isValid() then return "" end
    local record = item.type.records[item.recordId]
    if not record then return "" end
    return record.name or item.recordId
end

local function setNameText(text)
    state.nameText = text or ""
    if nameEdit then nameEdit:setValue(state.nameText) end
end

local function setSlotHighlight(mode)
    if baseSlot then baseSlot.setSelected(mode == "base") end
    if appearanceSlot then appearanceSlot.setSelected(mode == "appearance") end
    updateRoot()
end

local function setBaseItem(item)
    state.baseItem = item
    if baseSlot then baseSlot.setItem(item) end
end

local function setAppearanceItem(item)
    state.appearanceItem = item
    if appearanceSlot then appearanceSlot.setItem(item) end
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

    local name = (state.nameText:gsub("^%s+", ""):gsub("%s+$", ""))
    if name == "" then
        ui.showMessage(l10n("status_enter_name"))
        return
    end

    transmog.request(state.baseItem, state.appearanceItem, name)
end

local function makeNameField()
    nameEdit = I.UIToolkit.Components.textEdit({
        default = state.nameText,
        placeholder = l10n("new_item_name_placeholder"),
        width = menuStyle.NAME_INPUT_WIDTH,
        onValueChanged = function(value)
            state.nameEdited = true
            state.nameText = value or ""
        end,
    })
    widgets.trackTextEditFocus(nameEdit, function()
        textInputFocused = true
    end, function()
        textInputFocused = false
    end)

    return nameEdit.element
end

local function buildIconRow()
    baseSlot = itemSlot.create {
        name = "base_slot",
        label = l10n("label_base"),
        onClick = function()
            picker.open("transmog", state.appearanceItem, state.appearanceItem, setBaseItem, function()
                setSlotHighlight(nil)
            end)
            setSlotHighlight("base")
        end,
        getTooltipItem = function() return state.baseItem end,
        showTooltip = showTooltip,
        clearTooltip = clearTooltip,
        onUpdate = updateRoot,
    }
    appearanceSlot = itemSlot.create {
        name = "appearance_slot",
        label = l10n("label_appearance"),
        onClick = function()
            picker.open("transmog", state.baseItem, state.baseItem, setAppearanceItem, function()
                setSlotHighlight(nil)
            end)
            setSlotHighlight("appearance")
        end,
        getTooltipItem = function() return state.appearanceItem end,
        showTooltip = showTooltip,
        clearTooltip = clearTooltip,
        onUpdate = updateRoot,
    }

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
            baseSlot.element,
            widgets.interval(menuStyle.SLOT_GAP),
            {
                name = "swap_icon",
                type = ui.TYPE.Image,
                props = {
                    resource = SWAP_TEXTURE,
                    size = SWAP_ICON_SIZE,
                    color = menuStyle.NORMAL_TEXT_COLOR,
                },
            },
            widgets.interval(menuStyle.SLOT_GAP),
            appearanceSlot.element,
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
            widgets.interval(menuStyle.BUTTON_GAP),
            makeButton("create_button", l10n("button_create"), requestApply),
        },
    }
end

local function makeConsumeText(name, text, color)
    return {
        name = name,
        template = I.MWUI.templates.textNormal,
        props = {
            text = text,
            textColor = color or menuStyle.NORMAL_TEXT_COLOR,
            autoSize = true,
            textAlignV = ui.ALIGNMENT.Center,
        },
    }
end

local function buildConsumeRow()
    local consumes = settings.ConsumeAppearance
    return {
        name = "consume_row",
        type = ui.TYPE.Flex,
        props = {
            horizontal = true,
            autoSize = true,
            align = ui.ALIGNMENT.Center,
            arrange = ui.ALIGNMENT.Center,
        },
        content = ui.content {
            makeConsumeText("consume_prefix", l10n("consume_notice_prefix")),
            widgets.interval(menuStyle.WORD_GAP),
            makeConsumeText("consume_word", consumes and l10n("consume_notice_will") or l10n("consume_notice_wont"),
                consumes and menuStyle.WILL_CONSUME_COLOR or menuStyle.WONT_CONSUME_COLOR),
            widgets.interval(menuStyle.WORD_GAP),
            makeConsumeText("consume_suffix", l10n("consume_notice_suffix")),
        },
    }
end

local function switchToUntransmog()
    transmogMenu.onSwitchToUntransmog()
end

local function buildActionRow()
    return {
        name = "action_row",
        type = ui.TYPE.Flex,
        props = {
            horizontal = false,
            autoSize = true,
            align = ui.ALIGNMENT.Start,
            arrange = ui.ALIGNMENT.Center,
        },
        content = ui.content {
            buildInputRow(),
            widgets.interval(menuStyle.ACTION_ROW_GAP),
            {
                name = "bottom_button_row",
                type = ui.TYPE.Flex,
                props = {
                    horizontal = true,
                    autoSize = true,
                    align = ui.ALIGNMENT.Center,
                    arrange = ui.ALIGNMENT.Center,
                },
                content = ui.content {
                    makeButton("mode_untransmog_button", l10n("button_change_mode"), switchToUntransmog),
                    widgets.interval(menuStyle.BUTTON_GAP),
                    makeButton("cancel_button", l10n("button_cancel"), close),
                },
            },
        },
    }
end

local function buildContent()
    return ui.content {
        buildIconRow(),
        widgets.interval(menuStyle.ROW_GAP),
        buildConsumeRow(),
        widgets.interval(menuStyle.ACTION_ROW_GAP),
        buildActionRow(),
    }
end

local function createRoot()
    root = menuFrame.create {
        name = "SimpleTransmog_transmog_root",
        title = l10n("mode_transmog"),
        content = buildContent(),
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

transmogMenu.open = open
transmogMenu.close = close
transmogMenu.isOpen = isOpen
transmogMenu.isTextInputFocused = function() return textInputFocused end

return transmogMenu
