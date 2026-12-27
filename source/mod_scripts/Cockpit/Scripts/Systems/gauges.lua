-- Works out what the dials, lamps and levers show.
-- Reads the ME163_* values from Me163FM.dll (never writes them). If the DLL gives nothing, uses DCS's own data.
-- Results go out as ME163C_* and are linked to the model in mainpanel_init.lua.
local STEP = 0.02
make_default_activity(STEP)

local dev, sensors = GetSelf(), get_base_data()
-- Chamber pressure, from the 1944 manual: 3 kg/cm2 at 200 kg of thrust and 19 at 1,500 kg near the ground, straight between. The dial only: the thrust is not touched.
-- Full lever is 1,500 kg and idle 100 kg in the flight model; idle lies below the manual's first point and is read off the same line (about 1.8).
local P_LOW, P_FULL, KG_LOW, KG_FULL, KG_IDLE = 3, 19, 200, 1500, 100
local IDLE_CHAMBER = 0.07           -- me163_core.h: chamber = burn x (0.07 + 0.93 x level)
local function chamber_pressure(chamber)
    local level = math.max(0, (chamber - IDLE_CHAMBER) / (1 - IDLE_CHAMBER))
    local kg = KG_IDLE + (KG_FULL - KG_IDLE) * level
    local p = P_LOW + (P_FULL - P_LOW) * (kg - KG_LOW) / (KG_FULL - KG_LOW)
    return p * math.min(1, math.max(0, chamber) / IDLE_CHAMBER)          -- lighting up or dying away: down to nothing
end
local T_SHARE = 0.757               -- T-Stoff share of all propellant, as in the flight model

local fm, out = {}, {}
for _, n in ipairs({ 'TURBINE_RPM', 'CHAMBER_PRESSURE', 'TSTOFF_KG', 'CSTOFF_KG', 'DOLLY', 'SKID', 'ENGINE_STATE', 'THROTTLE',
                     'FLAPS', 'CANOPY', 'CANOPY_AWAY', 'STICK_PITCH', 'STICK_ROLL', 'RUDDER', 'PITCH_TRIM', 'TRIGGER' }) do fm[n] = get_param_handle('ME163_' .. n) end
for _, n in ipairs({ 'ALT_NEEDLE', 'ALT_KM', 'TURBINE', 'STEAM', 'ROLL', 'PITCH', 'BALL', 'PRESSURE', 'CSTOFF', 'TSTOFF', 'HOUR', 'MINUTE', 'SECOND', 'FEED', 'LAMP_LOW_PROP', 'PITOT_FLAG',
                     'LAMP_DOLLY_OFF', 'LAMP_DOLLY_ON', 'LAMP_SKID_UP', 'LAMP_SKID_DOWN', 'AIR_SKID', 'AIR_BOTTLE', 'STICK_PITCH', 'STICK_ROLL', 'THROTTLE', 'TRIM', 'SKID', 'FLAPS',
                     'PEDALS', 'CANOPY', 'CANOPY_AWAY', 'CANOPY_LEVER', 'LIGHT', 'SIGHT', 'TURN', 'PHOTO', 'OXYGEN', 'COMPASS', 'GUN_BUTTON' }) do out[n] = get_param_handle('ME163C_' .. n) end

local dimmer = get_param_handle('ME163C_DIMMER')          -- set in Systems/controls.lua
local notch, indicator, valve = get_param_handle('ME163C_NOTCH'), get_param_handle('ME163C_INDICATOR'), get_param_handle('ME163C_DOLLY_VALVE')      -- these too
local bus = get_param_handle('ME163C_BUS_V')              -- set in Systems/electric.lua
local LAMPS_FROM = 18                                     -- V: below this the lamps stay dark (guess)
local LOW_PROP = 200                                      -- kg of T-Stoff, the end of the red mark on its gauge. The real setting of the warning lamp is not known: guess
local pitot_flag = 0                                      -- small flag instrument of the heated pitot tube: 1 = white, current flows

-- Compressed air, from the 1944 manual (kg/cm2). Skid system, upper gauge: 130 before takeoff, about 65 once the skid is up, 0 once it is down again.
-- Emergency bottle of the dolly, lower gauge: 130, empty after the emergency release.
-- How often the skid can move is not limited: with the air gone the gauge stays at 0 and the lever still works (the manual gives no number; our choice).
local AIR_FULL, AIR_DIAL, BOTTLE_TIME = 130, 160, 1.2     -- s until the bottle is empty: guess
local air, bottle, air_from, skid_from, skid_was, skid_way = nil, AIR_FULL, 0, 0, nil, 0
-- Skid lever: 0 = up, 0.5 = middle, HOLD (Ruhe), 1 = down. It goes to its end while the skid moves and back to the middle afterwards.
local lever, lever_rest = 0.5, 0
local LEVER_SPEED, LEVER_BACK, LEVER_STAYS = 3, 1.2, 0.4  -- travel a second going out and coming back; s at the end of the stroke
local function skid_air(skid, dt)
    if not skid_was then                                  -- first look: on the dolly full, started in the air with the skid already up
        air = skid > 0.5 and AIR_FULL or AIR_FULL / 2
    elseif math.abs(skid - skid_was) > 1e-6 then
        local way = skid > skid_was and 1 or -1
        if way ~= skid_way then skid_way, skid_from, air_from = way, skid_was, air end
        lever_rest = LEVER_STAYS
        if way < 0 then air = air_from * (1 - 0.5 * (skid_from - skid))      -- going up: half of it is used
        else air = air_from * math.max(0, 1 - (skid - skid_from) / math.max(0.02, 1 - skid_from)) end      -- coming down: vented
    else lever_rest = lever_rest - dt; if lever_rest <= 0 then skid_way = 0 end end
    skid_was = skid
    local aim = skid_way == 0 and 0.5 or skid_way > 0 and 1 or 0
    local most = (skid_way == 0 and LEVER_BACK or LEVER_SPEED) * dt
    lever = lever + math.max(-most, math.min(most, aim - lever))
    if valve:get() > 0.5 then bottle = math.max(0, bottle - AIR_FULL / BOTTLE_TIME * dt) end      -- controls.lua opens the valve once the dolly is really gone
end
local LIGHTS = 300
dev:listen_command(LIGHTS)

local light_switch, live, steam, ball, time = nil, false, 0, 0, 0
local last_heading, turn = nil, 0
local card, card_speed = nil, 0      -- compass card in its liquid: follows the magnetic heading, a little late, and swings out once after a turn
local photo, photo_speed = 0, 0     -- taped photo on the panel: a light sheet on a soft spring, only for looks
local FULL_TURN = math.rad(12)      -- turn needle at its outer mark: 12 degrees a second
local button = 0                    -- button on the stick: only watches the trigger, firing never passes through here
local BUTTON_TIME = 0.05            -- seconds for its full travel
local function clamp(x, a, b) return math.max(a, math.min(b, x)) end
-- oxygen flow indicator: its lids part each time the pilot breathes in. Only for looks: there is no oxygen system behind it.
local BREATHS = 14.2                  -- a minute, at rest; up to 26 under high g
local breath, breath_rate, breath_size, strain, OXYGEN_FROM = 0, 1, 1, 0, 3
local function breathe(g)
    strain = strain + (clamp((g - OXYGEN_FROM) / 3, 0, 1) - strain) * STEP / (g > OXYGEN_FROM and 2 or 20)      -- faster within seconds, calm again slowly
    breath = breath + (BREATHS + 11 * strain) / 60 * breath_rate * STEP
    if breath >= 1 then                                                                 -- no two breaths alike
        breath = breath - 1; breath_rate, breath_size = 1 + 0.10 * math.sin(time * 1.7) + 0.05 * math.sin(time * 5.3), 0.92 + 0.08 * math.sin(time * 2.9)
    end
    if breath < 0.38 then return breath_size * math.sin(math.pi / 2 * breath / 0.38) ^ 2 end      -- in
    if breath < 0.86 then return breath_size * math.cos(math.pi / 2 * (breath - 0.38) / 0.48) ^ 2 end   -- out, a little slower
    return 0                                                                            -- short rest, lids closed
end
-- Gunsight: each part of the knob's turn changes the light by the same ratio, so the steps look even. 0 = off, just above it 3 %, 1 = full.
local FAINTEST = 0.03
local function sight_light(knob) return knob < 0.01 and 0 or FAINTEST ^ (1 - knob) end
local function dark() local h = (get_absolute_model_time() / 3600) % 24; return h < 6.5 or h > 18 end
local function lights() if light_switch == nil then return dark() end; return light_switch end

function SetCommand(command, value)
    if command == LIGHTS then light_switch = not lights() end
end

-- Every 30 s one line in dcs.log ("ME163 DIALS"): what the dials are told to show, to compare with what the pilot sees.
local next_line, failed = 2, false
local function report(v)
    if time < next_line or failed or not (log and log.write) then return end
    next_line = next_line + (next_line < 5 and 8 or 30)
    local ok, text = pcall(function()
        return string.format('t %.0f, data from %s, speed %.0f km/h, height %.0f m (altimeter: number at the mark %d, needle at %.2f), turbine %.2f, pressure %.2f, T-Stoff %.2f, steam %.2f, stick %.2f/%.2f, throttle %.2f',
            time, live and 'the flight model' or 'DCS', sensors.getIndicatedAirSpeed() * 3.6, sensors.getBarometricAltitude(), math.floor(out.ALT_KM:get() * 16 + 0.0001), out.ALT_KM:get() * 16 % 1, out.TURBINE:get(), out.PRESSURE:get(), out.TSTOFF:get(), steam,
            v.STICK_PITCH, v.STICK_ROLL, v.THROTTLE)
    end)
    failed = not ok
    log.write('ME163 DIALS', log.INFO, tostring(text))
end

local UNLOCK = 0.35                                    -- share of the canopy lever's swing that unlocks it
local function ease(x) x = clamp(x, 0, 1); return x * x * (3 - 2 * x) end

function post_initialize() update() end

function update()
    time = time + STEP
    local v = {}
    for n, h in pairs(fm) do v[n] = h:get() end
    if not live then live = v.TSTOFF_KG + v.CSTOFF_KG + v.TURBINE_RPM + v.DOLLY > 0 end
    if not live then
        local rpm, fuel = sensors.getEngineLeftRPM(), sensors.getTotalFuelWeight()
        v.TURBINE_RPM, v.CHAMBER_PRESSURE, v.THROTTLE = rpm, rpm / 100, sensors.getThrottleLeftPosition()
        v.ENGINE_STATE = rpm > 5 and 2 or 0
        v.TSTOFF_KG, v.CSTOFF_KG = fuel * T_SHARE, fuel * (1 - T_SHARE)
        v.FLAPS, v.CANOPY = sensors.getFlapsPos(), sensors.getCanopyPos()
        v.STICK_PITCH, v.STICK_ROLL, v.RUDDER = sensors.getStickPitchPosition() / 100, sensors.getStickRollPosition() / 100, sensors.getRudderPosition() / 100
    end
    local h = math.max(0, sensors.getBarometricAltitude())
    out.ALT_NEEDLE:set((h % 1000) / 1000)
    out.ALT_KM:set(clamp(h / 16000, 0, 1))
    out.TURBINE:set(clamp(v.TURBINE_RPM / 120, 0, 1))
    steam = steam + ((v.TURBINE_RPM > 20 and 0.48 or 0.024) - steam) * STEP / 2      -- estimate: about 480 C once the turbine runs
    out.STEAM:set(steam)
    local pressure = chamber_pressure(v.CHAMBER_PRESSURE)
    out.PRESSURE:set(clamp(pressure / 25, 0, 1))
    out.FEED:set(clamp(pressure / 6, 0, 1))          -- the same pressure on the low dial, 0 to 6; above that the needle rests on its stop
    out.TSTOFF:set(clamp(v.TSTOFF_KG / 1600, 0, 1))
    out.CSTOFF:set(clamp(v.CSTOFF_KG / 500, 0, 1))
    out.ROLL:set(clamp(sensors.getRoll() / math.pi, -1, 1))
    out.PITCH:set(clamp(math.deg(sensors.getPitch()) / 60, -1, 1))
    local side, down = -sensors.getLateralAcceleration(), sensors.getVerticalAcceleration()
    if down > 0.05 then ball = ball + (clamp(math.atan2(side, down) / math.rad(12), -1, 1) - ball) * STEP / 0.25 end
    out.BALL:set(ball)
    local heading = sensors.getMagneticHeading()      -- grows in a right turn; the needle follows its rate
    if last_heading then
        local step = (heading - last_heading + math.pi) % (2 * math.pi) - math.pi
        turn = turn + (clamp(step / STEP / FULL_TURN, -1, 1) - turn) * STEP / 0.3
    end
    last_heading = heading
    out.TURN:set(clamp(turn, -1, 1))
    if not card then card = heading end
    local off = (heading - card + math.pi) % (2 * math.pi) - math.pi
    card_speed = clamp(card_speed + (off * 4 - card_speed * 2.4) * STEP, -2, 2)
    card = (card + card_speed * STEP) % (2 * math.pi)
    out.COMPASS:set(card / (2 * math.pi))
    -- photo: pushed by g and forward acceleration, trembles with thrust and airspeed, held by the tape
    local shake = (0.13 * clamp(v.CHAMBER_PRESSURE, 0, 1) + 0.09 * clamp(sensors.getIndicatedAirSpeed() / 250, 0, 1)) * (math.sin(time * 61) + 0.6 * math.sin(time * 97 + 1))
    local aim = clamp(0.05 * clamp(v.CHAMBER_PRESSURE, 0, 1) + 0.10 * (1 - down) + 0.25 * math.max(0, 1 - down) + 0.35 * (sensors.getHorizontalAcceleration and sensors.getHorizontalAcceleration() or 0) / math.max(1, down), 0, 1)
    photo_speed = clamp(photo_speed + ((aim - photo) * 180 - photo_speed * 9 + shake * 260) * STEP, -8, 8)
    photo = photo + photo_speed * STEP
    if photo < 0 then photo, photo_speed = 0, math.abs(photo_speed) * 0.2 elseif photo > 1 then photo, photo_speed = 1, 0 end
    out.PHOTO:set(photo)
    out.OXYGEN:set(breathe(down))
    local t = get_absolute_model_time()
    out.HOUR:set((t % 43200) / 43200)
    out.MINUTE:set((t % 3600) / 3600)
    out.SECOND:set((t % 60) / 60)                    -- clockwork: needs no power

    local state = math.floor(v.ENGINE_STATE + 0.5)
    -- skid and dolly lamps: only with power and with their little switch on; the skid's own two only at the ends of its travel
    local power = bus:get() > LAMPS_FROM and indicator:get() > 0.5
    local function lamp(name, on) out[name]:set(power and on and 1 or 0) end
    lamp('LAMP_DOLLY_OFF', v.DOLLY < 0.5)
    lamp('LAMP_DOLLY_ON', v.DOLLY > 0.5)
    lamp('LAMP_SKID_UP', v.SKID < 0.005)
    lamp('LAMP_SKID_DOWN', v.SKID > 0.995)
    local volts = bus:get() > LAMPS_FROM
    out.LAMP_LOW_PROP:set(volts and v.TSTOFF_KG <= LOW_PROP and 1 or 0)
    -- pitot heat: until the breakers work, current flows whenever the network has power
    pitot_flag = pitot_flag + clamp((volts and 1 or 0) - pitot_flag, -STEP / 0.15, STEP / 0.15)
    out.PITOT_FLAG:set(pitot_flag)

    out.STICK_PITCH:set(clamp(v.STICK_PITCH, -1, 1))
    out.STICK_ROLL:set(clamp(v.STICK_ROLL, -1, 1))
    local pressed = v.TRIGGER > 0.5 and 1 or 0
    button = button + clamp(pressed - button, -STEP / BUTTON_TIME, STEP / BUTTON_TIME)
    out.GUN_BUTTON:set(button)
    out.PEDALS:set(clamp(v.RUDDER, -1, 1))
    out.THROTTLE:set(notch:get() > 0.5 and v.THROTTLE < 0.02 and 0 or 0.15 + 0.85 * clamp(v.THROTTLE, 0, 1))   -- 0 = in the zero notch, 0.15 = idle
    out.TRIM:set(clamp(v.PITCH_TRIM, -1, 1))      -- only the flight model knows the trim
    if live then skid_air(clamp(v.SKID, 0, 1), STEP) end
    out.SKID:set(lever)
    out.AIR_SKID:set(clamp((air or AIR_FULL) / AIR_DIAL, 0, 1)); out.AIR_BOTTLE:set(bottle / AIR_DIAL)
    out.FLAPS:set(clamp(v.FLAPS, 0, 1))
    out.CANOPY:set(clamp(v.CANOPY, 0, 1)); out.CANOPY_AWAY:set(clamp(v.CANOPY_AWAY, 0, 1))      -- away: thrown off, argument 242
    -- One linkage: lever and canopy both hang on the same canopy position. The first part of the swing unlocks,
    -- then the canopy starts to rise (argument 38 = 0.9 x position, still up to 0.15) and takes the lever along. Closing runs the same way back.
    local open = clamp(v.CANOPY, 0, 1)
    out.CANOPY_LEVER:set(UNLOCK * ease(open * 0.9 / 0.15) + (1 - UNLOCK) * ease((open * 0.9 - 0.15) / 0.77) / ease(0.75 / 0.77))
    -- dial glow: by day a trace helps the dials under the hood, and the L key makes it strong; by night it is soft, so that it does not dazzle
    if dark() then out.LIGHT:set(lights() and 0.30 or 0.03) else out.LIGHT:set(lights() and 0.90 or 0.18) end
    out.SIGHT:set(sight_light(clamp(dimmer:get(), 0, 1)))
    report(v)
end

need_to_be_closed = false
