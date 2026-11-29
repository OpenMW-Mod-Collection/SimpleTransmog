---@diagnostic disable: missing-fields, assign-type-mismatch, undefined-field
---@omw-context player

local core = require("openmw.core")
local I = require("openmw.interfaces")
local ui = require("openmw.ui")

local itemSlot = require("scripts.SimpleTransmog.ui.templates.itemSlot")
local menuFrame = require("scripts.SimpleTransmog.ui.templates.menuFrame")
local menuStyle = require("scripts.SimpleTransmog.ui.templates.menuStyle")
local picker = require("scripts.SimpleTransmog.ui.picker")
local transmog = require("scripts.SimpleTransmog.transmog")
local widgets = require("scripts.SimpleTransmog.ui.templates.widgets")

local l10n = core.l10n("SimpleTransmog")

local root
local transmoggedSlot

local state = {
    item = nil,
}

local untransmogMenu = {
    onSwitchToTransmog = nil,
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
    transmoggedSlot = nil
    state.item = nil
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

local function setItem(item)
    state.item = item
    if transmoggedSlot then transmoggedSlot.setItem(item) end
end

local function requestRevert()
    transmog.revert(state.item)
end

local function buildIconRow()
    transmoggedSlot = itemSlot.create {
        name = "transmogged_slot",
        label = l10n("label_transmogged_item"),
        width = menuStyle.WIDE_LABEL_WIDTH,
        onClick = function()
            picker.open("revert", nil, nil, setItem, function()
                transmoggedSlot.setSelected(false)
            end)
            transmoggedSlot.setSelected(true)
        end,
        getTooltipItem = function() return state.item end,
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
            transmoggedSlot.element,
        },
    }
end

local function switchToTransmog()
    untransmogMenu.onSwitchToTransmog()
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
            {
                name = "revert_action_row",
                type = ui.TYPE.Flex,
                props = {
                    horizontal = true,
                    autoSize = true,
                    align = ui.ALIGNMENT.Center,
                    arrange = ui.ALIGNMENT.Center,
                },
                content = ui.content {
                    makeButton("revert_button", l10n("button_revert"), requestRevert),
                },
            },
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
                    makeButton("mode_transmog_button", l10n("button_change_mode"), switchToTransmog),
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
        buildActionRow(),
    }
end

local function createRoot()
    root = menuFrame.create {
        name = "SimpleTransmog_untransmog_root",
        title = l10n("mode_revert"),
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

untransmogMenu.open = open
untransmogMenu.close = close
untransmogMenu.isOpen = isOpen

return untransmogMenu
