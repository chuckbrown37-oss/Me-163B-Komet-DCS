-- DCS's standard single-engine key set. Main keys: G gear, F flaps, Space fire, LCtrl+C canopy,
-- W wheel brake, Num+ / Num- throttle, RShift+Home start, RShift+End stop.
local profile = external_profile('Config/Input/Aircrafts/base_keyboard_binding.lua')
-- Commands of this cockpit, without a button or key until you set one: 3009 is STICK_VIEW, 3012 to 3014 are SIGHT_UP, SIGHT_DOWN and SIGHT_AXIS in Cockpit/Scripts/click_commands.lua, device 4 is CONTROLS in devices.lua.
join(profile.keyCommands, {
    { down = 3009, cockpit_device_id = 4, value_down = 1, name = _('Control stick: hide / show'), category = _('Me 163B cockpit') },
    { down = 3012, up = 3012, cockpit_device_id = 4, value_down = 1, value_up = 0, name = _('Gunsight brightness: brighter'), category = _('Me 163B cockpit') },
    { down = 3013, up = 3013, cockpit_device_id = 4, value_down = 1, value_up = 0, name = _('Gunsight brightness: dimmer'), category = _('Me 163B cockpit') },
})
-- Ground crew, with keys that DCS's own set leaves free: device 8 is CREW in devices.lua, the orders are read in Cockpit/Scripts/Systems/groundcrew.lua.
join(profile.keyCommands, {
    { combos = { { key = 'G', reformers = { 'RCtrl' } } }, down = 3101, cockpit_device_id = 8, value_down = 1, name = _('Request ground crew'), category = _('Me 163B ground crew') },
    { combos = { { key = 'G', reformers = { 'RCtrl', 'RShift' } } }, down = 3102, cockpit_device_id = 8, value_down = 1, name = _('Disconnect ground crew'), category = _('Me 163B ground crew') },
})
return profile
