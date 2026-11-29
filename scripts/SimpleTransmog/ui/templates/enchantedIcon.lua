---@omw-context player
local ui = require("openmw.ui")
local util = require("openmw.util")

local v2 = util.vector2
local texture = ui.texture {
    path = "textures/menu_icon_magic.dds",
    size = v2(40, 40),
    offset = v2(2, 2),
}

local M = {}

function M.makeBackground(size, visible, anchor)
    anchor = anchor or v2(0, 0)

    return {
        name = "enchanted_background",
        type = ui.TYPE.Image,
        props = {
            resource = texture,
            anchor = anchor,
            relativePosition = anchor,
            size = size,
            visible = visible == true,
            ignorePointerEvents = true,
        },
    }
end

return M
