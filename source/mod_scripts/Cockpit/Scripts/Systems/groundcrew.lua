-- Cockpit/Scripts/Systems/groundcrew.lua
-- Ground crew with the sequence of the A-4E-C's start cart: ask for ground power on and it is there, ask for it off and it goes.
-- In the cockpit: a click on the helmet plug, or the J key, calls them and sends them away in turn (0.3.22). Every order leaves a line in dcs.log and a text on the screen.
-- F10 menu (through the mission): request ground crew, disconnect ground crew. DCS's own F8 ground electric power, on or off, and
-- two key bindings do the same.
-- On:  crew, trucks and battery cart appear, and about 6 s later the cable is in, the switch is thrown and the chief signals "clear".
-- Off: signal down, switch off, everybody is gone. They also go by themselves as soon as the aircraft rolls.
-- The fueler and his truck are gone the moment the start button is pressed. The start itself is never blocked or delayed.
-- Looks only: writes its own model arguments and ME163C_GROUND_POWER (1 = cable plugged in), and sends nothing to the flight model.
local STEP = 0.02
make_default_activity(STEP)
local dev = GetSelf()

-- ---- things to tune
local ROLLING   = 1.5            -- m/s over the ground: from here the aircraft is on its way. Not airspeed: a light wind on the parked aircraft is more than this

-- ---- orders: click on the helmet plug, F10 menu, DCS's F8 menu, or key bindings
local POWER_ON, POWER_OFF, CALL = 3101, 3102, 3103          -- CALL: on and off in turn
dev:listen_command(CALL)
dev:listen_command(POWER_ON)
dev:listen_command(POWER_OFF)
dev:listen_event('GroundPowerOn')
dev:listen_event('GroundPowerOff')

-- ---- model arguments
local SHOW = { ctruck = 854, ttruck = 855, fueler = 856, mechanic = 857, chief = 858, cable = 859 }
-- Clips: { from, to, seconds }. Loops start and end in the same pose, and a clip only starts when the running one has ended.
local ACTORS = {
    fueler   = { arg = 851, clips = { fuel = { 0, 1, 4 } } },
    mechanic = { arg = 852, clips = {
        idle = { 0, 0.4, 5 }, power_on = { 0.4, 0.5, 1 }, hold = { 0.5, 0.7, 2.4 }, point = { 0.7, 1, 3.5 }, power_off = { 0.5, 0.4, 1 } } },
    chief    = { arg = 853, clips = {
        idle = { 0, 0.4, 5 }, raise = { 0.4, 0.5, 1 }, circle = { 0.5, 0.7, 2.4 }, lower = { 0.7, 0.8, 1 }, point = { 0.8, 1, 3.5 } } },
}

-- ---- what they say: English, German (follows the cockpit lettering option)
local SAY = {
    coming   = { 'Ground crew: We are here. Hooking up the start cart.', 'Bodenmannschaft: Sind da. Anlasswagen wird angeschlossen.' },
    network  = { 'Chief: Your main switch is on. The manual wants it off while the start cart is connected.', 'Erster Wart: Ihr Netzausschalter ist ein. Laut Vorschrift gehört das Bordnetz aus, solange der Wagen dran ist.' },
    clear    = { 'Chief: Power is on. Clear to start.', 'Erster Wart: Strom liegt an. Frei zum Anlassen.' },
    powered  = { 'Chief: Power is on.', 'Erster Wart: Strom liegt an.' },
    gone     = { 'Chief: Power is off, everybody is clear.', 'Erster Wart: Strom ist ab, alle sind weg.' },
    already  = { 'Chief: We are already here.', 'Erster Wart: Wir sind schon da.' },
    leaving  = { 'Chief: We are just leaving. Ask again in a moment.', 'Erster Wart: Wir gehen gerade. Gleich noch einmal rufen.' },
    nobody   = { 'Nobody is at the aircraft.', 'Niemand ist an der Maschine.' },
    moving   = { 'Chief: Stop the aircraft first.', 'Erster Wart: Erst anhalten.' },
    no_dolly = { 'Chief: We only work on an aircraft that stands on its dolly.', 'Erster Wart: Nur wenn die Maschine auf dem Fahrwerk steht.' },
}

local german  = get_param_handle('ME163C_GERMAN')
local plugged = get_param_handle('ME163C_GROUND_POWER')
local network = get_param_handle('ME163C_BATT_SWITCH')      -- main switch, from electric.lua
local ENGINE, DOLLY, TSTOFF = get_param_handle('ME163_ENGINE_STATE'), get_param_handle('ME163_DOLLY'), get_param_handle('ME163_TSTOFF_KG')
local sensors = get_base_data()
local OFF = 0                                              -- EngineState in me163_core.h

local function say(key)
    local text = SAY[key][german:get() > 0.5 and 2 or 1]
    if print_message_to_user then print_message_to_user(text, 8) end
    if log and log.write then log.write('ME163 CREW', log.INFO, SAY[key][1]) end
end
local function show(name, on) set_aircraft_draw_argument_value(SHOW[name], on and 1 or 0) end
local function engine() return math.floor(ENGINE:get() + 0.5) end
local function note(text) if log and log.write then log.write('ME163 CREW', log.INFO, text) end end
local function speed()
    local x, y, z = sensors.getSelfVelocity()
    return math.sqrt(x * x + y * y + z * z)
end

-- ---- figures
local function play(name, clip, following)               -- starts at once
    local a = ACTORS[name]
    a.clip, a.time, a.queue = clip, 0, following or {}
    set_aircraft_draw_argument_value(a.arg, a.clips[clip][1])
end
local function animate()
    for _, a in pairs(ACTORS) do
        local c = a.clips[a.clip]
        a.time = a.time + STEP
        if a.time >= c[3] then
            a.time = a.time - c[3]
            if #a.queue > 0 then a.clip = table.remove(a.queue, 1); c = a.clips[a.clip] end      -- the last clip repeats
        end
        set_aircraft_draw_argument_value(a.arg, c[1] + (c[2] - c[1]) * a.time / c[3])
    end
end
local function doing(name, clip) return ACTORS[name].clip == clip end

-- ---- the sequence: AWAY, COMING (cable not in yet), READY (power on), LEAVING
local at, last_engine, warned = 'AWAY', nil, false

local function rest() play('fueler', 'fuel'); play('mechanic', 'idle'); play('chief', 'idle') end
local function hide_all()
    for name in pairs(SHOW) do show(name, false) end
    rest(); plugged:set(0); at = 'AWAY'
end
local function no_fuelling() show('fueler', false); show('ctruck', false) end

local function power_on()
    if at ~= 'AWAY' then return say(at == 'LEAVING' and 'leaving' or 'already') end
    if speed() > ROLLING then return say('moving') end
    if DOLLY:get() < 0.5 then return say('no_dolly') end
    at, warned = 'COMING', false; say('coming'); rest()
    for name in pairs(SHOW) do show(name, name ~= 'cable') end
    if engine() ~= OFF then no_fuelling() end
    ACTORS.mechanic.queue = { 'power_on', 'hold', 'point', 'hold' }
    ACTORS.chief.queue    = { 'raise', 'circle' }
end
local function power_off()
    if at == 'COMING' then hide_all(); say('gone')
    elseif at == 'READY' then
        at = 'LEAVING'; no_fuelling()
        ACTORS.mechanic.queue = doing('mechanic', 'hold') and { 'power_off', 'idle' } or { 'hold', 'power_off', 'idle' }
        ACTORS.chief.queue    = { 'lower', 'idle' }
    elseif at == 'LEAVING' then say('leaving') else say('nobody') end
end

function SetCommand(command, value)
    if value < 0.5 then return end
    note(string.format('order %d by click, menu or key, %s, %.1f m/s over the ground', command, at, speed()))
    if command == POWER_ON then power_on() elseif command == POWER_OFF then power_off()
    elseif command == CALL then if at == 'COMING' or at == 'READY' then power_off() else power_on() end end
end
function CockpitEvent(event)
    note('DCS event ' .. tostring(event))
    if event == 'GroundPowerOn' then power_on() elseif event == 'GroundPowerOff' then power_off() end
end
function post_initialize() hide_all() end

function update()
    if last_engine == nil and TSTOFF:get() <= 0 then return end            -- the flight model has not reported yet
    local e = engine()
    if at ~= 'AWAY' then
        animate()
        if speed() > ROLLING or DOLLY:get() < 0.5 then hide_all()          -- part of the aircraft model, so it must not ride along
        elseif at == 'COMING' then
            if doing('mechanic', 'power_on') then
                show('cable', true)
                if not warned and network:get() > 0.5 then warned = true; say('network') end      -- only words: nothing waits for it
            end
            if doing('mechanic', 'hold') and doing('chief', 'circle') then
                at = 'READY'; plugged:set(1); say(e == OFF and 'clear' or 'powered')
            end
        elseif at == 'LEAVING' and doing('mechanic', 'idle') and doing('chief', 'idle') then hide_all(); say('gone') end
        if at ~= 'AWAY' and e ~= OFF and last_engine == OFF then no_fuelling() end
    end
    last_engine = e
end

need_to_be_closed = false
