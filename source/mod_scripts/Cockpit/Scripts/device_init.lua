dofile(LockOn_Options.script_path .. 'devices.lua')

MainPanel      = { 'ccMainPanel', LockOn_Options.script_path .. 'mainpanel_init.lua' }
layoutGeometry = {}

-- Reflector sight. The cockpit model has its origin at the pilot's eye, so the glass is 0.405 m ahead.
indicators = {
    { 'ccIndicator', LockOn_Options.script_path .. 'Sight/init.lua', nil,
      { {}, { sx = 0.405, sy = 0, sz = 0, rx = 0, ry = 0, rz = 0 } } },
}

creators = {}
creators[devices.ELECTRIC] = { 'avSimpleElectricSystem', LockOn_Options.script_path .. 'Systems/electric.lua' }
creators[devices.AIRFRAME] = { 'avLuaDevice', LockOn_Options.script_path .. 'Systems/airframe.lua' }
creators[devices.GAUGES]   = { 'avLuaDevice', LockOn_Options.script_path .. 'Systems/gauges.lua' }
creators[devices.CONTROLS] = { 'avLuaDevice', LockOn_Options.script_path .. 'Systems/controls.lua' }
creators[devices.FAILURES] = { 'avLuaDevice', LockOn_Options.script_path .. 'Systems/failures.lua' }
creators[devices.WEAPONS]  = { 'avSimpleWeaponSystem', LockOn_Options.script_path .. 'Systems/weapons.lua' }
creators[devices.SOUND]    = { 'avLuaDevice', LockOn_Options.script_path .. 'Systems/sound.lua' }
creators[devices.CREW]     = { 'avLuaDevice', LockOn_Options.script_path .. 'Systems/groundcrew.lua' }
-- DCS's communication menu (backslash, with F8 ground crew and F10 other) is opened by the intercom device: without one the key does nothing.
creators[devices.INTERCOM] = { 'avIntercom', LockOn_Options.script_path .. 'Systems/intercom.lua', { devices.RADIO } }
creators[devices.RADIO]    = { 'avUHF_ARC_164', LockOn_Options.script_path .. 'Systems/radio.lua', { devices.INTERCOM, devices.ELECTRIC } }
