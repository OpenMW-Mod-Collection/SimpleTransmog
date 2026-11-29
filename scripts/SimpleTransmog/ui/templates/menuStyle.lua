---@diagnostic disable: undefined-field
---@omw-context player

-- Shared layout values and text colors for Simple Transmog's menu surfaces.

local core = require("openmw.core")
local I = require("openmw.interfaces")
local util = require("openmw.util")

local v2 = util.vector2
local style = {}

style.HORIZONTAL_PADDING = v2(8, 0)
style.VERTICAL_PADDING = v2(0, 8)
style.ICON_SIZE = v2(48, 48)
style.ICON_DRAW_SIZE = v2(38, 38)
style.ICON_OFFSET = v2(
    (style.ICON_SIZE.x - style.ICON_DRAW_SIZE.x) / 2,
    (style.ICON_SIZE.y - style.ICON_DRAW_SIZE.y) / 2
)
style.SLOT_WIDTH = 96
style.WIDE_LABEL_WIDTH = 160
style.SLOT_LABEL_HEIGHT = I.MWUI.templates.textNormal.props.textSize or 16
style.SLOT_GAP = v2(18, 0)
style.BUTTON_GAP = v2(6, 0)
style.NORMAL_TEXT_COLOR = I.MWUI.templates.textNormal.props.textColor
style.HOVER_TEXT_COLOR = util.color.commaString(core.getGMST("FontColor_color_normal_over"))
style.PRESSED_TEXT_COLOR = util.color.commaString(core.getGMST("FontColor_color_normal_pressed"))
style.SELECTED_TEXT_COLOR = util.color.commaString(core.getGMST("FontColor_color_link"))
style.INTERVAL = { template = I.MWUI.templates.interval }
style.NAME_INPUT_WIDTH = 220
style.ROW_GAP = v2(0, 24)
style.ACTION_ROW_GAP = v2(0, 6)
style.WORD_GAP = v2(4, 0)
style.WILL_CONSUME_COLOR = util.color.rgb(1, 0, 0)
style.WONT_CONSUME_COLOR = util.color.rgb(0, 1, 0)

return style
