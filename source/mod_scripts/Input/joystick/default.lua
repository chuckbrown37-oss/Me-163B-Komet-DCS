-- DCS's standard single-engine joystick set: pitch, roll, rudder, thrust and fire are assigned automatically.
local profile = external_profile('Config/Input/Aircrafts/base_joystick_binding.lua')
-- Commands of this cockpit, without a button or key until you set one: 3009 is STICK_VIEW, 3012 to 3014 are SIGHT_UP, SIGHT_DOWN and SIGHT_AXIS in Cockpit/Scripts/click_commands.lua, device 4 is CONTROLS in devices.lua.
join(profile.keyCommands, {
    { down = 3009, cockpit_device_id = 4, value_down = 1, name = _('Control stick: hide / show'), category = _('Me 163B cockpit') },
    { down = 3012, up = 3012, cockpit_device_id = 4, value_down = 1, value_up = 0, name = _('Gunsight brightness: brighter'), category = _('Me 163B cockpit') },
    { down = 3013, up = 3013, cockpit_device_id = 4, value_down = 1, value_up = 0, name = _('Gunsight brightness: dimmer'), category = _('Me 163B cockpit') },
})
join(profile.axisCommands, {
    { action = 3014, cockpit_device_id = 4, name = _('Gunsight brightness'), category = _('Me 163B cockpit') },
})
return profile
