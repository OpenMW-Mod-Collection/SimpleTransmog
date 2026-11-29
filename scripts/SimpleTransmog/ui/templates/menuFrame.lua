---@diagnostic disable: missing-fields, undefined-field
---@omw-context player

-- Shared content-sized frame and padding wrapper for Simple Transmog menus.

local I = require("openmw.interfaces")
local ui = require("openmw.ui")

local menuStyle = require("scripts.SimpleTransmog.ui.templates.menuStyle")
local widgets = require("scripts.SimpleTransmog.ui.templates.widgets")
local window = require("scripts.SimpleTransmog.ui.templates.window")

local menuFrame = {}

function menuFrame.create(opts)
    return window.create {
        name = opts.name,
        title = opts.title,
        template = I.MWUI.templates.padding,
        content = ui.content {
            {
                name = "content",
                type = ui.TYPE.Flex,
                props = {
                    horizontal = false,
                    autoSize = true,
                    align = ui.ALIGNMENT.Center,
                    arrange = ui.ALIGNMENT.Center,
                },
                content = ui.content {
                    widgets.interval(menuStyle.VERTICAL_PADDING),
                    {
                        name = "content_row",
                        type = ui.TYPE.Flex,
                        props = {
                            horizontal = true,
                            autoSize = true,
                            align = ui.ALIGNMENT.Center,
                            arrange = ui.ALIGNMENT.Center,
                        },
                        content = ui.content {
                            widgets.interval(menuStyle.HORIZONTAL_PADDING),
                            {
                                name = "content_column",
                                type = ui.TYPE.Flex,
                                props = {
                                    horizontal = false,
                                    autoSize = true,
                                    align = ui.ALIGNMENT.Center,
                                    arrange = ui.ALIGNMENT.Center,
                                },
                                content = opts.content,
                            },
                            widgets.interval(menuStyle.HORIZONTAL_PADDING),
                        },
                    },
                    widgets.interval(menuStyle.VERTICAL_PADDING),
                },
            },
        },
    }
end

return menuFrame
