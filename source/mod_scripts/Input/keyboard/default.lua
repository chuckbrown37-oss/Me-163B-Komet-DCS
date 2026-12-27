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
    { combos = { { key = 'J' } }, down = 3103, cockpit_device_id = 8, value_down = 1, name = _('Ground crew: call / send away'), category = _('Me 163B ground crew') },
})
-- Electric system, Right Ctrl + B is free in DCS's own set: device 1 is ELECTRIC in devices.lua, the orders are read in Cockpit/Scripts/Systems/electric.lua.
join(profile.keyCommands, {
    { combos = { { key = 'B', reformers = { 'RCtrl' } } }, down = 3017, cockpit_device_id = 1, value_down = 1, name = _('Battery switch: on / off'), category = _('Me 163B electrics') },
    { down = 3018, cockpit_device_id = 1, value_down = 1, name = _('Battery switch: on'), category = _('Me 163B electrics') },
    { down = 3019, cockpit_device_id = 1, value_down = 1, name = _('Battery switch: off'), category = _('Me 163B electrics') },
})
-- From the 1944 manual (0.3.21): the flaps by hand pump and selector, with keys that DCS's own set leaves free, the canopy's emergency handle, the lamps' switch. Read in Cockpit/Scripts/Systems/controls.lua.
join(profile.keyCommands, {
    { combos = { { key = 'F', reformers = { 'RCtrl' } } }, down = 3023, cockpit_device_id = 4, value_down = 1, name = _('Flap hand pump: one stroke'), category = _('Me 163B flaps by hand') },
    { combos = { { key = 'F', reformers = { 'RCtrl', 'RShift' } } }, down = 3024, cockpit_device_id = 4, value_down = 1, name = _('Flap selector: up, hold, down in turn'), category = _('Me 163B flaps by hand') },
    { down = 3025, cockpit_device_id = 4, value_down = 1, name = _('Flap selector: up'), category = _('Me 163B flaps by hand') },
    { down = 3026, cockpit_device_id = 4, value_down = 1, name = _('Flap selector: hold'), category = _('Me 163B flaps by hand') },
    { down = 3027, cockpit_device_id = 4, value_down = 1, name = _('Flap selector: down'), category = _('Me 163B flaps by hand') },
    { down = 3028, up = 3028, cockpit_device_id = 4, value_down = 1, value_up = 0, name = _('Canopy emergency release: hold for two seconds'), category = _('Me 163B cockpit') },
    { down = 3029, cockpit_device_id = 4, value_down = 1, name = _('Skid and dolly lamps: on / off'), category = _('Me 163B cockpit') },
})
return profile
