---@diagnostic disable: missing-fields, assign-type-mismatch, undefined-field
---@omw-context player

local core = require("openmw.core")
local I = require("openmw.interfaces")

local pickerList = require("scripts.SimpleTransmog.ui.templates.pickerList")
local window = require("scripts.SimpleTransmog.ui.templates.window")

local l10n = core.l10n("SimpleTransmog")

local root
local listView
local onSelect
local onClose
local opened = false

local function finishClose(notifyMenu)
    if not opened then return end

    local callback = onClose
    local oldRoot = root

    onSelect = nil
    onClose = nil
    opened = false
    root = nil
    listView = nil

    if notifyMenu and callback then callback() end
    if oldRoot then oldRoot:destroy() end
end

local close = function()
    finishClose(true)
end

local function dismiss()
    finishClose(false)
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

local function createList(mode, baseItem, excludedItem)
    local cancelButton = createCancelButton()

    listView = pickerList.create {
        mode = mode,
        baseItem = baseItem,
        excludedItem = excludedItem,
        actions = cancelButton,
        onUpdate = function()
            if root then root:update() end
        end,
        onItemClicked = function(item)
            local callback = onSelect
            close()
            if callback and item then callback(item) end
        end,
    }
end

local function createRoot()
    return window.create {
        name = "SimpleTransmog_picker",
        title = l10n("picker_name"),
        template = I.MWUI.templates.padding,
        content = listView.content,
    }
end

local function open(mode, baseItem, excludedItem, callback, closeCallback)
    dismiss()

    onSelect = callback
    onClose = closeCallback

    createList(mode, baseItem, excludedItem)
    root = createRoot()
    opened = true
end

local function isOpen()
    return opened
end

local function isTextInputFocused()
    return listView ~= nil and listView.isTextInputFocused() == true
end

local function getItemTooltip(item)
    return pickerList.getItemTooltip(item)
end

return {
    open = open,
    close = close,
    dismiss = dismiss,
    isOpen = isOpen,
    isTextInputFocused = isTextInputFocused,
    getItemTooltip = getItemTooltip,
}
