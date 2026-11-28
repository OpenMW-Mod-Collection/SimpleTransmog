---@omw-context menu
local I = require('openmw.interfaces')
local input = require('openmw.input')

local config = require('scripts.SimpleTransmog.config')

local l10n = config.l10nContext
local pageKey = config.l10nContext
local groupKey = config.settingsSectionKey
local actionKey = config.actionKey
local bindingKey = 'OpenUIBinding'

if not input.actions[actionKey] then
    input.registerAction({
        key = actionKey,
        type = input.ACTION_TYPE.Boolean,
        l10n = l10n,
        name = 'binding_open_ui_name',
        description = 'binding_open_ui_desc',
        defaultValue = false,
    })
end

I.Settings.registerPage({
    key = pageKey,
    l10n = l10n,
    name = 'page_name',
    description = 'page_desc',
})

I.Settings.registerGroup({
    key = groupKey,
    page = pageKey,
    l10n = l10n,
    name = 'settings_group_name',
    description = 'settings_group_desc',
    permanentStorage = true,
    order = 0,
    settings = {
        {
            key = bindingKey,
            renderer = 'inputBinding',
            name = 'binding_open_ui_name',
            description = 'binding_open_ui_desc',
            default = 'SimpleTransmog_OpenUIBinding',
            argument = {
                key = actionKey,
                type = 'action',
            },
        },
        {
            key = 'ConsumeAppearance',
            renderer = 'checkbox',
            name = 'setting_consume_appearance_name',
            description = 'setting_consume_appearance_desc',
            default = true,
        },
        {
            key = 'WeaponMatching',
            renderer = 'select',
            name = 'setting_weapon_matching_name',
            description = 'setting_weapon_matching_desc',
            default = 'same_type',
            argument = {
                l10n = l10n,
                items = {
                    { name = 'option_same_weapon_type', value = 'same_type' },
                    { name = 'option_any_weapon', value = 'any_weapon' },
                },
            },
        },
    },
})
