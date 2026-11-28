---@diagnostic disable: missing-fields, assign-type-mismatch, undefined-field
---@omw-context player

-- Minimal window frame shared by SimpleTransmog's menu and picker.
-- The root is a content-sized box: the frame and body borders wrap the
-- header/content instead of depending on a fixed root size.

local auxUi = require("openmw_aux.ui")
local core = require("openmw.core")
local I = require("openmw.interfaces")
local ui = require("openmw.ui")
local util = require("openmw.util")

local v2 = util.vector2
local commonUI = {}

local HEADER_HEIGHT = 20

local textureCache = {}
local function getTexture(path)
    if not textureCache[path] then
        textureCache[path] = ui.texture { path = path }
    end
    return textureCache[path]
end

local intervalCache = {}
local function intervalH(size)
    if not intervalCache[size] then
        intervalCache[size] = {
            props = { size = v2(size, 0) },
        }
    end
    return intervalCache[size]
end

local headerTexturePaths = {
    [1] = "textures/menu_head_block_top_left_corner.dds",
    [2] = "textures/menu_head_block_top.dds",
    [3] = "textures/menu_head_block_top_right_corner.dds",
    [4] = "textures/menu_head_block_left.dds",
    [5] = "textures/menu_head_block_middle.dds",
    [6] = "textures/menu_head_block_right.dds",
    [7] = "textures/menu_head_block_bottom_left_corner.dds",
    [8] = "textures/menu_head_block_bottom.dds",
    [9] = "textures/menu_head_block_bottom_right_corner.dds",
}

local function headerImage(index, tile, size)
    return {
        type = ui.TYPE.Image,
        props = {
            resource = getTexture(headerTexturePaths[index]),
            size = size or v2(0, 0),
            tileH = tile,
            tileV = false,
        },
        external = { grow = 1, stretch = 1 },
    }
end

local function headerSection()
    return {
        type = ui.TYPE.Flex,
        props = { horizontal = true },
        external = { grow = 1, stretch = 1 },
        content = ui.content {
            {
                type = ui.TYPE.Flex,
                props = { autoSize = false, size = v2(2, HEADER_HEIGHT) },
                content = ui.content {
                    headerImage(1, false, v2(2, 2)),
                    headerImage(4, false, v2(2, 16)),
                    headerImage(7, false, v2(2, 2)),
                },
            },
            {
                type = ui.TYPE.Flex,
                props = { autoSize = false, size = v2(0, HEADER_HEIGHT) },
                external = { grow = 1, stretch = 1 },
                content = ui.content {
                    headerImage(2, true, v2(0, 2)),
                    headerImage(5, true, v2(0, 16)),
                    headerImage(8, true, v2(0, 2)),
                },
            },
            {
                type = ui.TYPE.Flex,
                props = { autoSize = false, size = v2(2, HEADER_HEIGHT) },
                content = ui.content {
                    headerImage(3, false, v2(2, 2)),
                    headerImage(6, false, v2(2, 16)),
                    headerImage(9, false, v2(2, 2)),
                },
            },
        },
    }
end

local function asContent(value)
    if not value then
        return ui.content {}
    end
    if value.add then
        return value
    end
    return ui.content { value }
end

local function makeFrameTemplate()
    local template = auxUi.deepLayoutCopy(I.MWUI.templates.boxTransparentThick)
    template.content[1].props.color = util.color.commaString(core.getGMST("fontcolor_color_background"))
    return template
end

function commonUI.createWindow(opts)
    opts = opts or {}

    local name = opts.name or "CommonWindow"
    local contentTemplate = opts.template

    local function makeBodyContent(content)
        local bodyContent = asContent(content)
        if not contentTemplate then
            return bodyContent
        end
        return ui.content {
            {
                template = contentTemplate,
                content = bodyContent,
            },
        }
    end

    local windowLayout = {
        name = name,
        layer = opts.layer or "Windows",
        template = makeFrameTemplate(),
        props = {
            anchor = v2(0.5, 0.5),
            relativePosition = v2(0.5, 0.5),
            position = v2(0, 0),
        },
        content = ui.content {
            {
                name = name .. "_foreground",
                type = ui.TYPE.Flex,
                props = { horizontal = false },
                content = ui.content {
                    {
                        name = name .. "_header",
                        type = ui.TYPE.Flex,
                        props = {
                            horizontal = true,
                            arrange = ui.ALIGNMENT.Center,
                        },
                        external = { grow = 1, stretch = 1 },
                        content = ui.content {
                            headerSection(),
                            intervalH(8),
                            {
                                name = name .. "_title",
                                template = I.MWUI.templates.textNormal,
                                props = { text = tostring(opts.title or "") },
                            },
                            intervalH(8),
                            headerSection(),
                        },
                    },
                    {
                        name = name .. "_body",
                        template = I.MWUI.templates.boxThick,
                        content = makeBodyContent(opts.content),
                    },
                },
            },
        },
        events = {},
    }

    local element = ui.create(windowLayout)
    local foreground = element.layout.content[1]
    local header = foreground.content[1]
    local body = foreground.content[2]

    local window = {
        element = element,
        body = body,
        title = header.content[3],
    }

    function window:setTitle(text)
        self.title.props.text = tostring(text)
        I.UIToolkit.update(self.element)
    end

    function window:setContent(content)
        self.body.content = makeBodyContent(content)
        I.UIToolkit.update(self.element)
    end

    function window:update()
        if self.element then I.UIToolkit.update(self.element) end
    end

    function window:destroy()
        if not self.element then return end
        I.UIToolkit.destroy(self.element, true)
        self.element = nil
        self.body = nil
        self.title = nil
    end

    return window
end

return commonUI
