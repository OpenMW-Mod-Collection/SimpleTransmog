---@omw-context menu
local I = require('openmw.interfaces')
local input = require('openmw.input')

    input.registerAction({
        key = 'SimpleTransmog_OpenUI',
        type = input.ACTION_TYPE.Boolean,
        l10n = 'SimpleTransmog',
        name = 'binding_open_ui_name',
        description = '',
        defaultValue = false,
    })

I.Settings.registerPage({
    key = 'SimpleTransmog',
    l10n = 'SimpleTransmog',
    name = 'page_name',
    description = 'page_desc',
})

I.Settings.registerGroup({
    key = 'SettingsSimpleTransmog',
    page = 'SimpleTransmog',
    l10n = 'SimpleTransmog',
    name = 'settings_group_name',
    permanentStorage = true,
    order = 0,
    settings = {
        {
            key = 'OpenUIBinding',
            renderer = 'inputBinding',
            name = 'setting_keybind_name',
            default = 'SimpleTransmog_OpenUIBinding',
            argument = {
                key = 'SimpleTransmog_OpenUI',
                type = 'action',
            },
        },
        {
            key = 'ConsumeAppearance',
            renderer = 'checkbox',
            name = 'setting_consume_appearance_name',
            default = true,
        },
        {
            key = 'WeaponMatching',
            renderer = 'checkbox',
            name = 'setting_weapon_matching_name',
            default = false,
        },
        {
            key = 'SkipScriptedItems',
            renderer = 'checkbox',
            name = 'setting_skip_scripted_name',
            default = true,
        },
    },
})
