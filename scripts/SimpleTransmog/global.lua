---@diagnostic disable: need-check-nil
---@omw-context global
local world = require('openmw.world')
local types = require('openmw.types')
local async = require('openmw.async')
local storage = require('openmw.storage')

local config = require('scripts.SimpleTransmog.config')
local settingsCache = require('scripts.SimpleTransmog.utils.settingsCache')

local section = storage.globalSection(config.settingsSectionKey)
local settings = settingsCache.new(section, async)
