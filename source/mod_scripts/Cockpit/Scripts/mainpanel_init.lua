-- Links the cockpit model's needles and levers to flight data.
shape_name       = 'Me-163B-Cockpit'
is_EDM           = true
new_model_format = true
livery           = 'default'

ambient_light             = { 255, 255, 255 }
ambient_color_day_texture = { 72, 100, 160 }
ambient_color_night_texture  = { 40, 60, 150 }
ambient_color_from_devices   = { 50, 50, 40 }
ambient_color_from_panels    = { 35, 25, 25 }
dusk_border               = 0.4
draw_pilot                = false
use_external_views        = false
external_model_canopy_arg = 38

local c = LoRegisterPanelControls()

local function gauge(arg, controller, input, output)
    local g = CreateGauge()
    g.arg_number, g.controller, g.input, g.output = arg, controller, input, output
    return g
end

-- Values worked out in Systems/gauges.lua. 'both' = the needle or lever can go either way from the middle.
local function follow(arg, name, both)
    local g = CreateGauge('parameter')
    g.arg_number, g.parameter_name = arg, 'ME163C_' .. name
    g.input  = both and { -1, 1 } or { 0, 1 }
    g.output = both and { -1, 1 } or { 0, 1 }
    return g
end

-- levers
StickPitch    = follow(2,  'STICK_PITCH', true)
StickRoll     = follow(3,  'STICK_ROLL', true)
Throttle      = follow(4,  'THROTTLE')
TrimWheel     = follow(5,  'TRIM', true)
SkidLever     = follow(6,  'SKID')           -- 0 = up, 0.5 = middle (hold), 1 = down
FlapLever     = follow(7,  'FLAPS')
Pedals        = follow(8,  'PEDALS', true)
CanopyLever   = follow(39, 'CANOPY_LEVER')
Canopy        = follow(38, 'CANOPY')
Canopy.output = { 0, 0.9 }                    -- open = 0.9, as the outside model
CanopyAway    = follow(242, 'CANOPY_AWAY')    -- emergency release only: 0 = on the aircraft, hidden from 0.5 on. The opening can never hide the canopy

-- dials
Airspeed      = gauge(201, c.base_gauge_IndicatedAirSpeed, { 0, 1000 / 3.6 },  { 0, 1 })    -- m/s, dial in km/h
Climb         = gauge(204, c.base_gauge_VerticalVelocity,  { -50, 150 },       { 0, 1 })    -- m/s
AltKm         = follow(208, 'ALT_KM')         -- 0 to 16 km: needle one turn = 1 km, whole km in the window
Turbine       = follow(205, 'TURBINE')        -- 0 to 120 %
Steam         = follow(209, 'STEAM')          -- 0 to 1000 C
SlipBall      = follow(212, 'BALL', true)     -- +1 = right
Compass       = follow(203, 'COMPASS')        -- magnetic heading, 0 to 1 = 0 to 360 degrees
TurnNeedle    = follow(217, 'TURN', true)     -- +1 = right turn
Pressure      = follow(213, 'PRESSURE')       -- 0 to 25 kg/cm2
TStoff        = follow(206, 'TSTOFF')         -- 0 to 1600 kg
AirSkid       = follow(214, 'AIR_SKID')       -- upper left gauge, 0 to 160 kg/cm2: air of the skid
AirBottle     = follow(215, 'AIR_BOTTLE')     -- lower left gauge, 0 to 160 kg/cm2: emergency bottle of the dolly

Feed          = follow(216, 'FEED')           -- the same pressure on the low dial, 0 to 6 kg/cm2
ClockHour     = follow(218, 'HOUR')           -- mission time, one turn = 12 hours
ClockMinute   = follow(219, 'MINUTE')
ClockSecond   = follow(220, 'SECOND')
LampLowProp   = follow(256, 'LAMP_LOW_PROP')  -- little T-Stoff left
PitotFlag     = follow(257, 'PITOT_FLAG')     -- pitot heat: 0 = black, 1 = white

-- skid and dolly lamps
LampDollyOff  = follow(245, 'LAMP_DOLLY_OFF')
LampDollyOn   = follow(246, 'LAMP_DOLLY_ON')
LampSkidUp    = follow(247, 'LAMP_SKID_UP')
LampSkidDown  = follow(248, 'LAMP_SKID_DOWN')

-- dial lighting
DialLight     = follow(230, 'LIGHT')

-- moved by the mouse (Systems/controls.lua)
SightDimmer   = follow(240, 'DIMMER')
ButtonStart   = follow(241, 'BUTTON_START')
ValveDolly    = follow(243, 'BUTTON_DOLLY')   -- emergency valve of the dolly: 0 = shut, 1 = turned
Indicator     = follow(249, 'INDICATOR')      -- switch of the skid and dolly lamps: 1 = on
Cutoff        = follow(255, 'CUTOFF')         -- main cut-off switch: 1 = in, network off
CanopyHandle  = follow(254, 'CANOPY_HANDLE')  -- emergency release: 0 = sealed, 1 = pulled
GermanWords   = follow(244, 'GERMAN')         -- 0 = English lettering, 1 = German
OxygenLids    = follow(252, 'OXYGEN')         -- oxygen flow indicator: 0 = lids closed, 1 = open
PhotoLift     = follow(251, 'PHOTO')          -- taped photo: 0 = at rest, 1 = blown up
StickHidden   = follow(250, 'STICK_HIDDEN')   -- 1 = control stick not drawn
StickButton   = follow(253, 'GUN_BUTTON')     -- button on top of the stick: 0 = out, 1 = pressed while the gun trigger is held

need_to_be_closed = true
