---@diagnostic disable: duplicate-set-field, undefined-field
---@omw-context player
local core = require("openmw.core")
local I = require("openmw.interfaces")

local config = require("scripts.SimpleTransmog.config")
local commonUI = require("scripts.SimpleTransmog.utils.commonUI")

local l10n = core.l10n(config.l10nContext)

local function create(opts)
    opts = opts or {}

    local window = commonUI.createWindow {
        name = "SimpleTransmog_root",
        title = l10n("page_name"),
        template = opts.template,
        content = opts.content,
    }

    function window:destroy()
        if not self.element then return end
        I.UIToolkit.destroy(self.element, true)
        self.element = nil
        self.body = nil
        self.title = nil
    end

    return window
end

return {
    create = create,
}
