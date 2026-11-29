---@diagnostic disable: undefined-field
---@omw-context player
local async = require("openmw.async")
local I = require("openmw.interfaces")
local input = require("openmw.input")

local config = require("scripts.SimpleTransmog.config")

local deps = require("scripts.SimpleTransmog.utils.dependencyChecker")
deps.checkAll("Simple Transmog", {
    {
        plugin = "UIToolkit.omwscripts",
        interface = I.UIToolkit,
        minVersion = 5,
        curVersion = I.UIToolkit.version,
    },
})

local menu = require("scripts.SimpleTransmog.ui.menu")
local picker = require("scripts.SimpleTransmog.ui.picker")

if not input.actions[config.actionKey] then
    input.registerAction({
        key = config.actionKey,
        type = input.ACTION_TYPE.Boolean,
        l10n = config.l10nContext,
        name = "binding_open_ui_name",
        description = "binding_open_ui_desc",
        defaultValue = false,
    })
end

local function isTyping()
    if picker.isOpen() then return picker.isTextInputFocused() == true end
    if menu.isOpen() then return menu.isTextInputFocused() == true end
    return false
end

local function canOpen()
    return I.UI.getMode() == nil
end

local function closeAll()
    if isTyping() then return end
    if picker.isOpen() then picker.dismiss() end
    if menu.isOpen() then menu.close() end
end

input.registerActionHandler(config.actionKey, async:callback(function(value)
    if not value then return end

    if picker.isOpen() or menu.isOpen() then
        closeAll()
    elseif not isTyping() and canOpen() then
        menu.open()
    end
end))

local RIGHT_MOUSE_BUTTON = 3

local function onMouseButtonRelease(button)
    if button == RIGHT_MOUSE_BUTTON then closeAll() end
end

local function onKeyPress(key)
    if key.code == input.KEY.Escape then closeAll() end
end

return {
    engineHandlers = {
        onMouseButtonRelease = onMouseButtonRelease,
        onKeyPress = onKeyPress,
    },
}
