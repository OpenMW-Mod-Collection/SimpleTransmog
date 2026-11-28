---@omw-context global
local I = require('openmw.interfaces')

local config = require('scripts.SimpleTransmog.config')

local l10n = config.l10nContext
local pageKey = config.l10nContext
local groupKey = config.settingsSectionKey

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
