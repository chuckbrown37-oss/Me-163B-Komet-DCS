-- Cockpit/Scripts/Systems/groundcrew.lua
-- Ground crew with the sequence of the A-4E-C's start cart: ask for ground power on and it is there, ask for it off and it goes.
-- In the cockpit: a click on the helmet plug, or the J key, calls them and sends them away in turn. Since 0.3.25 plug and keys come through controls.lua,
-- as a number in ME163C_CREW_ORDER, answered in ME163C_CREW_ANSWER. Every step leaves a line in dcs.log, every order a text on the screen.
-- F10 menu (through the mission): request ground crew, disconnect ground crew. DCS's own F8 ground electric power, on or off, and
-- two key bindings do the same.
-- On:  trucks and men come up in 22 s (model argument 860), then the cable goes in, the switch is thrown and the chief signals "clear", about 28 s after the call.
--      Without the drive, all there at once: when propellant is coming in, and when the engine already runs.
-- Off: signal down, switch off, everybody is gone. They also go by themselves as soon as the aircraft rolls,
--      and, while they are still on their way, when the engine is started.
-- The fueler and his truck are gone the moment the start button is pressed. The start itself is never blocked or delayed.
-- Looks only: writes its own model arguments and ME163C_GROUND_POWER (1 = cable plugged in), and sends nothing to the flight model.
dofile(LockOn_Options.script_path .. 'Systems/crewmenu.lua')
dofile(LockOn_Options.script_path .. 'Systems/hints.lua')
local STEP = 0.02
make_default_activity(STEP)
local dev = GetSelf()

-- ---- things to tune
local DRIVE     = 22             -- seconds from the call until everybody stands at his post
local ROLLING   = 1.5            -- m/s over the ground: from here the aircraft is on its way. Not airspeed: a light wind on the parked aircraft is more than this

-- ---- orders: click on the helmet plug, F10 menu, DCS's F8 menu, or key bindings
local POWER_ON, POWER_OFF, CALL = 3101, 3102, 3103          -- CALL: on and off in turn
dev:listen_command(CALL)
dev:listen_command(POWER_ON)
dev:listen_command(POWER_OFF)
dev:listen_event('GroundPowerOn')
dev:listen_event('GroundPowerOff')
dev:listen_event('repair')

-- ---- model arguments
local SHOW = { ctruck = 854, ttruck = 855, fueler = 856, mechanic = 857, chief = 858, cable = 859 }
-- The way to the posts: 0 away, 1 there. The model draws its moving copies only between the two; the figures of SHOW stay hidden until then.
local WAY = 860
-- Clips: { from, to, seconds }. Loops start and end in the same pose, and a clip only starts when the running one has ended.
local ACTORS = {
    fueler   = { arg = 851, clips = { step_in = { -1, 0, 6 }, fuel = { 0, 1, 4 } } },      -- step_in: from two steps back to the filler
    mechanic = { arg = 852, clips = {
        idle = { 0, 0.4, 5 }, power_on = { 0.4, 0.5, 1 }, hold = { 0.5, 0.7, 2.4 }, point = { 0.7, 1, 3.5 }, power_off = { 0.5, 0.4, 1 } } },
    chief    = { arg = 853, clips = {
        idle = { 0, 0.4, 5 }, raise = { 0.4, 0.5, 1 }, circle = { 0.5, 0.7, 2.4 }, lower = { 0.7, 0.8, 1 }, point = { 0.8, 1, 3.5 } } },
}

-- ---- what they say: English, German (follows the cockpit lettering option)
local SAY = {
    on_way   = { 'Ground crew: We are on our way.', 'Bodenmannschaft: Wir sind unterwegs.' },
    fuelling = { 'Ground crew: Propellant is coming in.', 'Bodenmannschaft: Es wird getankt.' },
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
    hints.show(text, 8)
    if log and log.write then log.write('ME163 CREW', log.INFO, SAY[key][1]) end
end
local function engine() return math.floor(ENGINE:get() + 0.5) end
local function note(text) if log and log.write then log.write('ME163 CREW', log.INFO, text) end end
local shown = {}
local function show(name, on)
    local v = on and 1 or 0
    set_aircraft_draw_argument_value(SHOW[name], v)
    if shown[name] ~= v then shown[name] = v; note(string.format('%s: argument %d set to %d', name, SHOW[name], v)) end
end
local speed_failed = false
local function speed()
    local good, v = pcall(function() local x, y, z = sensors.getSelfVelocity(); return math.sqrt(x * x + y * y + z * z) end)
    if good and v == v then return v end
    if not speed_failed then speed_failed = true; note('ground speed not available: ' .. tostring(v)) end
    return 0                                               -- better a crew too many than none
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

-- ---- the sequence: AWAY, ARRIVING (on the way), COMING (cable not in yet), READY (power on), LEAVING
local at, last_engine, warned = 'AWAY', nil, false
local steps, way = 0, nil                                  -- steps of STEP seconds since the call; last value of the way
local function set_way(v)
    if v ~= way then way = v; set_aircraft_draw_argument_value(WAY, v) end
end

local function rest() play('fueler', 'fuel'); play('mechanic', 'idle'); play('chief', 'idle') end
local function hide_all()
    set_way(0)
    for name in pairs(SHOW) do show(name, false) end
    rest(); plugged:set(0); at = 'AWAY'
end
local function no_fuelling() show('fueler', false); show('ctruck', false) end

local function at_posts(why)                              -- everybody is there: poses first, then the figures, and the moving copies go in the same step
    at, warned, steps = 'COMING', false, 0; rest()
    if why == 'arrived' then play('fueler', 'step_in', { 'fuel' }) end
    for name in pairs(SHOW) do show(name, name ~= 'cable') end
    set_way(why == 'arrived' and 1 or 0)
    if engine() ~= OFF then no_fuelling() end
    ACTORS.mechanic.queue = { 'power_on', 'hold', 'point', 'hold' }
    ACTORS.chief.queue    = { 'raise', 'circle' }
    say(why == 'fuelling' and why or 'coming')
end
local function power_on(why)
    if at ~= 'AWAY' then return say(at == 'LEAVING' and 'leaving' or at == 'ARRIVING' and 'on_way' or 'already') end
    if speed() > ROLLING then return say('moving') end
    if DOLLY:get() < 0.5 then return say('no_dolly') end
    if why == 'fuelling' or engine() ~= OFF then return at_posts(why) end      -- DCS does not wait with the propellant, and nobody drives up to a running engine
    at, steps = 'ARRIVING', 0; set_way(0); say('on_way'); note(string.format('on the way: argument %d from 0 to 1 in %g s', WAY, DRIVE))
end
local function power_off()
    if at == 'COMING' or at == 'ARRIVING' then hide_all(); say('gone')
    elseif at == 'READY' then
        at = 'LEAVING'; no_fuelling()
        ACTORS.mechanic.queue = doing('mechanic', 'hold') and { 'power_off', 'idle' } or { 'hold', 'power_off', 'idle' }
        ACTORS.chief.queue    = { 'lower', 'idle' }
    elseif at == 'LEAVING' then say('leaving') else say('nobody') end
end

local function toggle() if at == 'ARRIVING' or at == 'COMING' or at == 'READY' then power_off() else power_on() end end
local function order(what, from)                          -- an error in here must be seen, not swallowed
    note(from)
    local good, why = pcall(function()
        note(string.format('crew %s, %.2f m/s over the ground, dolly %.1f, engine state %d', at, speed(), DOLLY:get(), engine()))
        what()
    end)
    if not good then
        note('ERROR ' .. tostring(why))
        hints.always('Ground crew: error in the script. Please report this.', 8)
    end
end
local ORDER = { toggle, power_on, power_off }
local asked, answer = get_param_handle('ME163C_CREW_ORDER'), get_param_handle('ME163C_CREW_ANSWER')
local function take_order()
    local n = asked:get()
    if n <= 0 or n == answer:get() then return end
    answer:set(n)
    local what = ORDER[math.floor(n % 10 + 0.5)]
    if what then order(what, string.format('order %d from the cockpit (plug or key)', n)) end
end

function SetCommand(command, value)
    note(string.format('device 8: command %s received, value %s', tostring(command), tostring(value)))
    if (tonumber(value) or 0) < 0.5 then return end
    local what = command == POWER_ON and power_on or command == POWER_OFF and power_off or command == CALL and toggle
    if what then order(what, 'order by the radio menu') end
end
function CockpitEvent(event)
    if event == 'repair' then note('repair: crew reset, was ' .. at); return hide_all() end
    local what = event == 'GroundPowerOn' and power_on or event == 'GroundPowerOff' and power_off
    if what then order(what, 'order by DCS event ' .. event) else note('DCS event ' .. tostring(event)) end
end
function post_initialize() hide_all(); note('device started') end
local running = false
-- Rearming and refuelling is DCS's own work. When propellant comes in, the crew and the fuel truck appear by themselves.
local fuel_was, fuel_still = nil, 0
local function watch_fuel()
    local kg = TSTOFF:get()
    local more = fuel_was and kg > fuel_was + 0.001
    fuel_was = kg
    if not more then fuel_still = fuel_still + STEP; return end
    local begins = fuel_still > 5                          -- once for every refuelling, not again if they are sent away in the middle
    fuel_still = 0
    if begins and at == 'ARRIVING' then return order(function() at_posts('fuelling') end, 'propellant is being added, no more driving') end
    if begins and at == 'AWAY' and engine() == OFF and DOLLY:get() > 0.5 and speed() < ROLLING then order(function() power_on('fuelling') end, 'propellant is being added') end
end
local MENU = { on = function() order(power_on, 'order by the F10 menu') end, off = function() order(power_off, 'order by the F10 menu') end }

function update()
    if not running then running = true; note('update running') end
    take_order(); crew_menu.update(STEP, MENU)
    if last_engine == nil and TSTOFF:get() <= 0 then return end            -- the flight model has not reported yet
    watch_fuel()
    local e = engine()
    if at == 'ARRIVING' then
        steps = steps + 1
        if speed() > ROLLING or DOLLY:get() < 0.5 then hide_all(); note('gone on the way: the aircraft moves')
        elseif e ~= OFF then hide_all(); note('gone on the way: engine start')
        elseif steps * STEP >= DRIVE - STEP / 2 then at_posts('arrived')
        else set_way(steps * STEP / DRIVE) end
    elseif at ~= 'AWAY' then
        animate()
        if way == 1 then steps = steps + 1; if steps * STEP > 1 then set_way(0) end end      -- after a second, so that other players have surely seen the 1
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
