---@diagnostic disable: missing-fields, undefined-field
---@omw-context player

-- Reusable clickable item icon/label slot for Simple Transmog's menus.

local async = require("openmw.async")
local I = require("openmw.interfaces")
local ui = require("openmw.ui")
local util = require("openmw.util")

local enchantedIcon = require("scripts.SimpleTransmog.ui.templates.enchantedIcon")
local style = require("scripts.SimpleTransmog.ui.templates.menuStyle")

local v2 = util.vector2
local textureCache = {}
local itemSlot = {}

local function getRecord(item)
    if not item or not item:isValid() then return nil end
    return item.type.records[item.recordId]
end

local function getTexture(path)
    if not path or path == "" then return nil end
    if not textureCache[path] then
        textureCache[path] = ui.texture { path = path }
    end
    return textureCache[path]
end

---Creates an item slot element.
---Opts: `name`, `label`, `width`, `onClick`, `getTooltipItem`, `showTooltip(item)`,
---`clearTooltip()`, and `onUpdate()`. `width` widens only the label.
---@param opts table
---@return table with `element`, `setItem(item)`, and `setSelected(value)`
function itemSlot.create(opts)
    opts = opts or {}

    local name = opts.name or "item_slot"
    local labelWidth = opts.width or style.SLOT_WIDTH
    local onClick = opts.onClick or function() end
    local getTooltipItem = opts.getTooltipItem
    local showTooltip = opts.showTooltip
    local clearTooltip = opts.clearTooltip
    local onUpdate = opts.onUpdate or function() end

    local icon = {
        type = ui.TYPE.Image,
        props = {
            resource = nil,
            position = style.ICON_OFFSET,
            size = style.ICON_DRAW_SIZE,
            visible = false,
        },
    }

    local enchantedBg = enchantedIcon.makeBackground(style.ICON_DRAW_SIZE, false)
    enchantedBg.props.position = style.ICON_OFFSET

    local boxFiller = {
        name = name .. "_size",
        type = ui.TYPE.Widget,
        props = { size = style.ICON_SIZE },
    }

    local hovered = false
    local pressed = false
    local selected = false

    local function labelColor()
        if selected then return style.SELECTED_TEXT_COLOR end
        if pressed then return style.PRESSED_TEXT_COLOR end
        if hovered then return style.HOVER_TEXT_COLOR end
        return style.NORMAL_TEXT_COLOR
    end

    local label = {
        name = name .. "_label",
        template = I.MWUI.templates.textNormal,
        props = {
            text = opts.label or "",
            size = v2(labelWidth, style.SLOT_LABEL_HEIGHT),
            autoSize = false,
            textAlignH = ui.ALIGNMENT.Center,
            textAlignV = ui.ALIGNMENT.Center,
            textColor = labelColor(),
        },
    }

    local function paintLabel()
        label.props.textColor = labelColor()
        onUpdate()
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
                if clearTooltip then clearTooltip() end
                onClick()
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
                if showTooltip and item then showTooltip(item) end
            end),
            focusLoss = async:callback(function()
                hovered = false
                pressed = false
                paintLabel()
                if clearTooltip then clearTooltip() end
            end),
            mouseMove = async:callback(function(e)
                I.UIToolkit.setCursorPos(e.position)
            end),
        },
    }

    local element = {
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
            style.INTERVAL,
            label,
        },
    }

    local slot = {
        element = element,
    }

    function slot.setItem(item)
        local record = getRecord(item)
        local resource = record and getTexture(record.icon) or nil

        icon.props.resource = resource
        icon.props.visible = resource ~= nil
        enchantedBg.props.visible = record ~= nil and record.enchant ~= nil
        onUpdate()
    end

    function slot.setSelected(value)
        selected = value == true
        paintLabel()
    end

    return slot
end

return itemSlot
