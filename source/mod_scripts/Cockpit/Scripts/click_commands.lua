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
    CREW_CALL    = 3030,      -- ground crew: call them or send them away in turn (helmet plug, J key). These three also in both Input lists
    CREW_ON      = 3031,
    CREW_OFF     = 3032,
    CREW_REARM   = 3033,      -- opens DCS's rearming and refuelling window: only from the missions' F10 menu
}
-- Ground crew: plug and keys go to controls.lua (CREW_ above), which hands the order on to Systems/groundcrew.lua.
-- groundcrew.lua (device 8) also listens to 3101, 3102 (radio menu of the missions until 0.3.24) and 3103 itself.
-- Electric system: read in Systems/electric.lua (device 1). The main cut-off switch on the panel and the keys send the same command.
power_commands = {
    BATTERY     = 3017,      -- on / off in turn
    BATTERY_ON  = 3018,
    BATTERY_OFF = 3019,
}
