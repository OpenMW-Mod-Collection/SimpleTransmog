---@diagnostic disable: missing-fields, undefined-field
---@omw-context player|menu

-- Small built-in UI helpers shared by SimpleTransmog's standalone UI modules.

local async = require("openmw.async")
local I = require("openmw.interfaces")

local widgets = {}

---@param size openmw.util.Vector2
---@return openmw.ui.Layout
function widgets.interval(size)
    return {
        template = I.MWUI.templates.interval,
        props = { size = size },
    }
end

---Wraps a UIToolkit textEdit component's focus events without replacing its own handlers.
---@param component table UIToolkit component with an `element` field
---@param onFocusGain? fun(...:any)
---@param onFocusLoss? fun(...:any)
function widgets.trackTextEditFocus(component, onFocusGain, onFocusLoss)
    local layout = component and component.element and component.element.layout
    local editLayout = layout and layout.content and layout.content[1]
    local edit = editLayout and (editLayout.layout or editLayout)
    if not edit then return end

    local events = edit.events or {}
    local oldFocusGain = events.focusGain
    local oldFocusLoss = events.focusLoss

    events.focusGain = async:callback(function(...)
        if onFocusGain then onFocusGain(...) end
        if oldFocusGain then oldFocusGain(...) end
    end)
    events.focusLoss = async:callback(function(...)
        if onFocusLoss then onFocusLoss(...) end
        if oldFocusLoss then oldFocusLoss(...) end
    end)
    edit.events = events

    if editLayout.layout then editLayout:update() end
    component.element:update()
end

return widgets
