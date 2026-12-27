-- Numbers sent by mouse clicks (clickabledata.lua) and handled in Systems/controls.lua.
click = {
    THROTTLE     = 3001,
    TRIM_WHEEL   = 3002,
    SKID_LEVER   = 3003,
    FLAP_LEVER   = 3004,
    CANOPY_LEVER = 3005,
    SIGHT_DIMMER = 3006,
    ENGINE_START = 3007,
    ENGINE_STOP  = 3008,
    DOLLY        = 3010,
    SIGHT_UP     = 3012,      -- these three also in Input/joystick and Input/keyboard
    SIGHT_DOWN   = 3013,
    SIGHT_AXIS   = 3014,
    STICK_VIEW   = 3009,      -- also in Input/joystick and Input/keyboard
    FLAP_PUMP    = 3023,      -- these five also in Input/joystick and Input/keyboard. 3015 to 3022 stay free: old breaker commands
    FLAP_SELECT  = 3024,      -- up, hold, down in turn
    FLAP_UP      = 3025,
    FLAP_HOLD    = 3026,
    FLAP_DOWN    = 3027,
    CANOPY_EMERGENCY = 3028,  -- also in both Input lists; works only when held
    INDICATOR    = 3029,      -- switch of the skid and dolly lamps
}
-- Ground crew: read in Systems/groundcrew.lua (device 8). 3101 and 3102 come from the keys and the radio menu.
crew_commands = {
    CALL = 3103,             -- call them, or send them away: the helmet plug and the J key
}
-- Electric system: read in Systems/electric.lua (device 1). The main cut-off switch on the panel and the keys send the same command.
power_commands = {
    BATTERY     = 3017,      -- on / off in turn
    BATTERY_ON  = 3018,
    BATTERY_OFF = 3019,
}
