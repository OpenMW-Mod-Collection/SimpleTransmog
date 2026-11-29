---@diagnostic disable: undefined-field
---@omw-context player
local async = require("openmw.async")
local I = require("openmw.interfaces")
local input = require("openmw.input")

local deps = require("scripts.SimpleTransmog.utils.dependencyChecker")
deps.checkAll("Simple Transmog", {
    {
        plugin = "UIToolkit.omwscripts",
        interface = I.UIToolkit,
        minVersion = 5,
        curVersion = I.UIToolkit.version,
    },
})

local transmog = require("scripts.SimpleTransmog.transmog")
local picker = require("scripts.SimpleTransmog.ui.picker")
local transmogMenu = require("scripts.SimpleTransmog.ui.transmogMenu")
local untransmogMenu = require("scripts.SimpleTransmog.ui.untransmogMenu")

transmog.onSuccess = transmogMenu.close
transmog.onRevertSuccess = untransmogMenu.close

local function switchMenu(from, to)
    if picker.isOpen() then picker.dismiss() end
    from.close()
    to.open()
end

transmogMenu.onSwitchToUntransmog = function()
    switchMenu(transmogMenu, untransmogMenu)
end

untransmogMenu.onSwitchToTransmog = function()
    switchMenu(untransmogMenu, transmogMenu)
end

local function isAnyMenuOpen()
    return transmogMenu.isOpen() or untransmogMenu.isOpen()
end

local function isTyping()
    if picker.isOpen() then return picker.isTextInputFocused() == true end
    if transmogMenu.isOpen() then return transmogMenu.isTextInputFocused() == true end
    return false
end

local function canOpen()
    return I.UI.getMode() == nil
end

local function closeAll()
    if isTyping() then return end
    if picker.isOpen() then picker.dismiss() end
    if transmogMenu.isOpen() then transmogMenu.close() end
    if untransmogMenu.isOpen() then untransmogMenu.close() end
end

input.registerActionHandler("SimpleTransmog_OpenUI", async:callback(function(value)
    if not value then return end

    if picker.isOpen() or isAnyMenuOpen() then
        closeAll()
    elseif not isTyping() and canOpen() then
        transmogMenu.open()
    end
end))

local RMB = 3

local function onMouseButtonRelease(button)
    if button == RMB then closeAll() end
end

local function onKeyPress(key)
    if key.code == input.KEY.Escape then closeAll() end
end

return {
    eventHandlers = transmog.eventHandlers,
    engineHandlers = {
        onMouseButtonRelease = onMouseButtonRelease,
        onKeyPress = onKeyPress,
    },
}
