-- Turns mouse clicks into the same commands the keys and axes send to the flight model.
-- It keeps no lever positions of its own: the flight model answers and the levers follow, so mouse, keys and axes agree.
dofile(LockOn_Options.script_path .. 'click_commands.lua')
dofile(LockOn_Options.script_path .. 'Systems/hints.lua')
local STEP = 0.02
make_default_activity(STEP)

local dev = GetSelf()
local function clamp(x, a, b) return math.max(a, math.min(b, x)) end
local THROTTLE_AXIS, TRIM_UP, TRIM_DOWN, TRIM_RESET = 2004, 95, 96, 97
local PRESS = { [click.SKID_LEVER] = 68, [click.FLAP_LEVER] = 72, [click.CANOPY_LEVER] = 71, [click.ENGINE_START] = 309 }
local BUTTON = { [click.ENGINE_START] = get_param_handle('ME163C_BUTTON_START') }
local throttle = get_param_handle('ME163_THROTTLE')          -- read only
local engine, dolly = get_param_handle('ME163_ENGINE_STATE'), get_param_handle('ME163_DOLLY')
local german_text = get_param_handle('ME163C_GERMAN')
local function tell(english, deutsch, seconds, always)
    (always and hints.always or hints.show)(german_text:get() > 0.5 and deutsch or english, seconds or 3)
end
-- For our missions: a mission trigger reads this and raises flag 16320, so that their guidance is quiet too.
get_param_handle('ME163C_HINTS_OFF'):set(hints.on and 0 or 1)
-- Emergency valve of the dolly (a small cross handle): drops only the dolly, the skid stays down. The command is used by nothing else.
-- The flight model decides: on the ground it does nothing, and the handle turns back. Otherwise the valve stays open and its air bottle empties (gauges.lua).
local DROP_DOLLY, VALVE_WAIT, VALVE_SPEED = 10163, 0.5, 4        -- s until it is clear what happened; turns a second
local dolly_handle, dolly_valve = get_param_handle('ME163C_BUTTON_DOLLY'), get_param_handle('ME163C_DOLLY_VALVE')
dolly_handle:set(0); dolly_valve:set(0)
local dolly_held, dolly_wait, handle_at = false, 0, 0
-- Zero notch of the throttle, below idle: the manual stops the engine by pulling the lever back to zero. Only a click on the notch does it, and only
-- with the lever at idle. An axis, a key or the mouse wheel at idle never stop the engine. A second click brings the lever back to idle.
local notch = get_param_handle('ME163C_NOTCH')
local IDLE, STOP_ENGINE, last_engine = 0.02, 310, nil
notch:set(0)
-- Emergency handle of the canopy (the long red one): sealed with a thin wire. It must be held for two seconds, so that a stray click does nothing.
local THROW_CANOPY, HOLD_TIME, HANDLE_TIME = 10166, 2, 0.15
local canopy_handle, canopy_gone = get_param_handle('ME163C_CANOPY_HANDLE'), get_param_handle('ME163_CANOPY_AWAY')
canopy_handle:set(0)
local handle_held, handle_pulled, was_gone = nil, false, false
-- Flaps by hand: selector up (-1), hold (0) or down (1), then five pump strokes for the full travel. The normal flap lever and keys work as before.
local PUMP_DOWN, PUMP_UP, selector = 10164, 10165, 0
local flaps, flaps_gone = get_param_handle('ME163_FLAPS'), get_param_handle('ME163_FLAPS_GONE')
local strokes, pump_aim = 0, nil
-- Little switch of the skid and dolly lamps
local indicator = get_param_handle('ME163C_INDICATOR')
indicator:set(1)
-- Gunsight brightness: 'dimmer' is the knob, 0 = off, 1 = full. Mouse, keys and axis all move the same knob, and it stops at both ends.
-- gauges.lua turns the knob's place into light. It starts bright by day and soft by night.
local dimmer = get_param_handle('ME163C_DIMMER')
local SIGHT_DAY, SIGHT_NIGHT = 0.90, 0.65
local KEY_STEP, KEY_RATE, KNOB_SPEED = 0.05, 0.40, 3      -- one tap; held key, a second; how fast the knob turns to its new place
local hour = (get_absolute_model_time() / 3600) % 24
local sight = (hour < 6.5 or hour > 18) and SIGHT_NIGHT or SIGHT_DAY
local sight_key, sight_axis = 0, nil
dimmer:set(sight)
-- Lettering: the tick box under Options > Special > Me 163B. English unless it is ticked.
local ok, german = pcall(function() return get_plugin_option_value('Me-163B', 'germanCockpit', 'local') end)
german = ok and (german == true or german == 1)
get_param_handle('ME163C_GERMAN'):set(german and 1 or 0)
local stick_hidden = get_param_handle('ME163C_STICK_HIDDEN')      -- only the picture: the controls and the trigger never pass through here
stick_hidden:set(0)

-- Canopy lever: where click areas lie behind each other, DCS answers with all of them at once. So the canopy waits a moment:
-- if any other control is clicked in the same moment, that one wins and the canopy stays as it is. The knob's two areas count as one click.
local SAME_MOMENT = 0.08
local canopy_wait, other_click = 0, 0

-- Click areas of levers that travel far. DCS renews the place of an area only right after a click, before the lever has moved.
-- So it is asked again while the lever moves and for a moment after (throttle: once it stands still, not in the middle of a drag).
-- If DCS refuses, everything goes on working with the areas at their old places.
local FOLLOW = {
    { arg = 39, points = { 'PNT_CANOPY_LEVER', 'PNT_CANOPY_LEVER_ARM', 'PNT_CANOPY_EMERGENCY' } },
    { arg = 6,  points = { 'PNT_SKID_LEVER' } },
    { arg = 7,  points = { 'PNT_FLAP_LEVER' } },
    { arg = 4,  points = { 'PNT_THROTTLE' }, still = 0.2 },
}
local AFTER = 0.6                                         -- s
local follow_error, first_time = false, 3                 -- the first seconds: levers may start away from their rest
local function note(s) if log and log.write then log.write('ME163 CLICK', log.INFO, s) end end
local function lever_at(arg)
    local good, v = pcall(function() return get_cockpit_draw_argument_value(arg) end)
    return good and tonumber(v) or nil
end
local function follow_levers()
    first_time = math.max(0, first_time - STEP)
    for _, l in ipairs(FOLLOW) do
        local v = lever_at(l.arg)
        if v and (not l.was or math.abs(v - l.was) > 0.001) then l.was, l.left, l.quiet = v, AFTER, 0 end
        if first_time > 0 then l.left = AFTER end
        if (l.left or 0) > 0 then
            l.left, l.quiet = l.left - STEP, (l.quiet or 0) + STEP
            if l.quiet >= (l.still or 0) then
                for _, p in ipairs(l.points) do
                    local good, why = pcall(function() get_clickable_element_reference(p):update() end)
                    if not good and not follow_error then follow_error = true; note('areas do not follow the levers: ' .. tostring(why)) end
                end
            end
        end
    end
end
-- one line in dcs.log for each click on a lever; the throttle at most once in two seconds
local LEVER = { [click.CANOPY_LEVER] = { 'canopy', 39 }, [click.SKID_LEVER] = { 'gear', 6 }, [click.FLAP_LEVER] = { 'flaps', 7 }, [click.THROTTLE] = { 'throttle', 4 } }
local throttle_note = 0
local function note_click(command, value, result)
    local l = LEVER[command]
    if not l then return end
    if command == click.THROTTLE then if throttle_note > 0 then return end; throttle_note = 2 end
    note(string.format('%s lever, standing at %.2f, value %.2f: %s', l[1], lever_at(l[2]) or -1, value, result))
end

-- Ground crew: the order goes to groundcrew.lua as a number, and it answers with the same number. Without an answer the pilot is told so.
local CREW = { [click.CREW_CALL] = 1, [click.CREW_ON] = 2, [click.CREW_OFF] = 3 }
local CREW_WAIT = 1                                       -- s
local crew_order, crew_answer = get_param_handle('ME163C_CREW_ORDER'), get_param_handle('ME163C_CREW_ANSWER')
crew_order:set(0); crew_answer:set(0)
local crew_count, crew_wait = 0, 0
local function crew_note(s) if log and log.write then log.write('ME163 CREW', log.INFO, s) end end
local function call_crew(command, value)
    crew_note(string.format('controls: command %d received, value %.2f', command, value))
    if value < 0.5 then return end
    crew_count = crew_count + 1; crew_wait = CREW_WAIT
    crew_order:set(crew_count * 10 + CREW[command])
end
local function crew_watch()
    if crew_wait <= 0 then return end
    if crew_answer:get() == crew_order:get() then crew_wait = 0; return end
    crew_wait = crew_wait - STEP
    if crew_wait <= 1e-6 then
        crew_wait = 0; crew_note('controls: NO ANSWER from groundcrew.lua')
        tell('Ground crew: your call was received, but the crew script does not answer. Please report this.', 'Bodenmannschaft: Ruf angekommen, aber das Skript antwortet nicht. Bitte melden.', 8, true)
    end
end
-- What the canopy really does, for dcs.log: 0.5 s and 3 s after it has come to rest, the arguments of both models.
local canopy_at, canopy_was, canopy_rest = get_param_handle('ME163_CANOPY'), nil, nil
local function outside_at(arg) local good, v = pcall(function() return get_aircraft_draw_argument_value(arg) end); return good and tonumber(v) or -1 end
local function canopy_watch()
    local c = canopy_at:get()
    if c ~= canopy_was then canopy_was, canopy_rest = c, 0; return end
    if not canopy_rest then return end
    local before = canopy_rest; canopy_rest = before + STEP
    for _, t in ipairs({ 0.5, 3 }) do
        if before < t and canopy_rest >= t and log and log.write then
            log.write('ME163 CANOPY', log.INFO, string.format('at rest %.1f s: position %.3f, away %.2f, cockpit 38 = %.3f, 242 = %.3f, outside 38 = %.3f', t, c, canopy_gone:get(), lever_at(38) or -1, lever_at(242) or -1, outside_at(38)))
        end
    end
    if canopy_rest > 3.1 then canopy_rest = nil end
end

local wanted, wait, trim_left = nil, 0, 0

for _, c in pairs(click) do dev:listen_command(c) end
dev:listen_command(TRIM_RESET)

-- The flight model runs the trim for 0.06 s after each trim command, at 0.15 of full travel per second.
local RATE, RUN = 0.15, 0.06
local PER_CLICK = 0.2                                     -- one mouse wheel step (0.1) asks for 0.02 of trim
local trim_way = 0                                        -- direction now being sent, 0 = none
-- Trim buttons and keys go straight to the flight model. Here they are only heard: one log line per press, and a look whether the trim really moves.
-- If it stands still for 0.3 s while the button is held, the flight model did not get the order, and it is sent from here, at the same speed.
local TRIM_KEYS = { [93] = 'left wing down', [94] = 'right wing down', [95] = 'nose up', [96] = 'nose down', [98] = 'rudder', [99] = 'rudder', [215] = 'released' }
local pitch_trim = get_param_handle('ME163_PITCH_TRIM')
local trim_heard, held_way, held_time, held_from, helping = 0, 0, 0, 0, false
for c in pairs(TRIM_KEYS) do dev:listen_command(c) end
local function trim_note(text) if log and log.write then log.write('ME163 TRIM', log.INFO, text) end end
local function hear_trim(command)
    local way = command == TRIM_UP and 1 or command == TRIM_DOWN and -1 or 0
    if way ~= 0 and trim_way ~= 0 then return end                     -- sent by the wheel or by the help below
    if command ~= trim_heard then
        trim_note(string.format('button or key: %s (%d), pitch trim %.2f', TRIM_KEYS[command], command, pitch_trim:get()))
        if helping then trim_left, trim_way = 0, 0 end
        held_way, held_time, held_from, helping = way, 0, pitch_trim:get(), false
    end
    trim_heard = command
end
local function help_trim()
    if held_way == 0 then return end
    held_time = held_time + STEP
    if held_time > 14 then held_way, helping = 0, false; return end      -- longer than the full travel: the release was lost
    if not helping and held_time >= 0.3 - 1e-6 then
        if math.abs(pitch_trim:get() - held_from) > 0.005 or held_from * held_way > 0.99 then held_way = 0; return end      -- it moves by itself, or stands at its end
        helping = true; trim_note('the flight model did not get it: sent from the cockpit')
    end
    if helping then trim_left = 0.15 * held_way end
end

-- ---- what the new controls do
local function stop_notch()
    if notch:get() > 0.5 then notch:set(0); return note('throttle: out of the zero notch, back to idle') end
    if throttle:get() > IDLE then
        note('throttle: zero notch refused, lever not at idle')
        return tell('Throttle to idle first, then into the zero notch.', 'Erst Schubhebel in Leerlauf, dann auf Null.')
    end
    notch:set(1); dispatch_action(nil, STOP_ENGINE, 1); note('throttle: into the zero notch, engine stop')
end
local NAMES = { [-1] = { 'UP', 'EIN' }, [0] = { 'HOLD', 'RUHE' }, [1] = { 'DOWN', 'AUS' } }
local function select_flaps(place)
    selector = place
    tell('Flap selector: ' .. NAMES[place][1], 'Klappenwahl: ' .. NAMES[place][2])
end
local function pump()
    if selector == 0 then return tell('Flap selector is at HOLD: choose up or down first.', 'Klappenwahl steht auf Ruhe: erst Ein oder Aus wählen.') end
    if flaps_gone:get() > 0.5 then strokes = 2 return end          -- torn off: the lever still moves, nothing else does
    dispatch_action(nil, selector > 0 and PUMP_DOWN or PUMP_UP, 1)
    pump_aim = clamp((pump_aim or flaps:get()) + 0.2 * selector, 0, 1)
    strokes = 2
    tell(string.format('Flap pump: to %.0f degrees', 45 * pump_aim), string.format('Klappenpumpe: auf %.0f Grad', 45 * pump_aim))
end
local function new_controls(command, value)            -- true: it was one of them
    if command == click.CANOPY_EMERGENCY then
        if value > 0.5 then
            if not handle_held and not handle_pulled then handle_held = 0 end
        else
            if handle_held and not handle_pulled then tell('Canopy jettison: hold the handle for two seconds.', 'Notwurf Haube: Griff zwei Sekunden halten.') end
            handle_held = nil
        end
    elseif command == click.ENGINE_STOP then if value > 0.5 then stop_notch() end
    elseif command == click.INDICATOR then if value > 0.5 then indicator:set(indicator:get() > 0.5 and 0 or 1) end
    elseif command == click.FLAP_PUMP then if value > 0.5 then pump() end
    elseif command == click.FLAP_SELECT then if value > 0.5 then select_flaps(selector == 1 and -1 or selector + 1) end
    elseif command == click.FLAP_UP then if value > 0.5 then select_flaps(-1) end
    elseif command == click.FLAP_HOLD then if value > 0.5 then select_flaps(0) end
    elseif command == click.FLAP_DOWN then if value > 0.5 then select_flaps(1) end
    else return false end
    return true
end

function SetCommand(command, value)
    if command == TRIM_RESET then trim_left, trim_way = 0, 0; return end
    if TRIM_KEYS[command] then return hear_trim(command) end
    if command == click.CANOPY_LEVER then
        if value > 0.5 then
            if canopy_wait > 0 then note_click(command, value, 'same click, counted once')
            elseif other_click > 0 then note_click(command, value, 'gives way to another control in the same click')
            else canopy_wait = SAME_MOMENT; note_click(command, value, 'accepted') end
        end
        return
    end
    if command ~= click.SIGHT_UP and command ~= click.SIGHT_DOWN and command ~= click.SIGHT_AXIS and value ~= 0 then
        if canopy_wait > 0 then note('canopy click gives way to command ' .. command) end
        canopy_wait, other_click = 0, SAME_MOMENT
        if LEVER[command] then note_click(command, value, 'accepted') end
    end
    if command == click.DOLLY then
        dolly_held = value > 0.5
        if dolly_held then dolly_wait = VALVE_WAIT; dispatch_action(nil, DROP_DOLLY, 1) end
        return
    end
    if CREW[command] then return call_crew(command, value) end
    if command == click.CREW_REARM then
        crew_note('controls: rearming and refuelling window asked for')
        if value > 0.5 then dispatch_action(nil, 1560) end      -- iCommandMissionResourcesManagement
        return
    end
    if new_controls(command, value) then return end
    if BUTTON[command] then BUTTON[command]:set(value > 0.5 and 1 or 0) end
    if command == click.STICK_VIEW then
        if value > 0.5 then stick_hidden:set(stick_hidden:get() > 0.5 and 0 or 1) end
        return
    end
    if PRESS[command] then
        if value > 0.5 then
            dispatch_action(nil, PRESS[command], 1)
            if command == click.SKID_LEVER and log and log.write then log.write('ME163 LEVER', log.INFO, 'gear lever clicked in the cockpit') end
        end
        return
    end
    if command == click.SIGHT_UP or command == click.SIGHT_DOWN then
        local way = command == click.SIGHT_UP and 1 or -1
        if value > 0.5 then
            if sight_key ~= way then sight = clamp(sight + way * KEY_STEP, 0, 1) end
            sight_key = way
        elseif sight_key == way then sight_key = 0 end
        return
    end
    if command == click.SIGHT_AXIS then                       -- -1 to 1; a trembling axis does not take the knob from mouse and keys
        if not sight_axis or math.abs(value - sight_axis) > 0.01 then sight_axis = value; sight = clamp((value + 1) / 2, 0, 1) end
        return
    end
    value = value - math.floor(value + 0.5)                   -- a jump over the end of the placeholder is a small turn
    if command == click.THROTTLE then
        wanted = clamp((wanted or throttle:get()) + value, 0, 1)
        wait = 0.1                                            -- the flight model answers within a few frames
        dispatch_action(nil, THROTTLE_AXIS, 1 - 2 * wanted)   -- the axis runs from +1 (idle) to -1 (full)
    elseif command == click.TRIM_WHEEL then 
        if trim_left * value < 0 then trim_left, trim_way = 0, 0 end      -- turning back stops the old movement
        trim_left = clamp(trim_left + PER_CLICK * value, -0.15, 0.15)
    elseif command == click.SIGHT_DIMMER then sight = clamp(sight + value, 0, 1) end
end

function post_initialize() end

function update()
    other_click = math.max(0, other_click - STEP)
    throttle_note = math.max(0, throttle_note - STEP)
    follow_levers(); crew_watch(); canopy_watch()
    if canopy_wait > 0 then
        canopy_wait = canopy_wait - STEP
        if canopy_wait <= 1e-6 then canopy_wait = 0; dispatch_action(nil, PRESS[click.CANOPY_LEVER], 1) end
    end
    sight = clamp(sight + sight_key * KEY_RATE * STEP, 0, 1)
    local knob = dimmer:get()
    dimmer:set(knob + clamp(sight - knob, -KNOB_SPEED * STEP, KNOB_SPEED * STEP))
    -- dolly valve: once the dolly is gone after a turn of the handle, it stays open
    if dolly_wait > 0 then
        dolly_wait = dolly_wait - STEP
        if dolly_valve:get() < 0.5 and dolly:get() < 0.5 and dolly_wait < VALVE_WAIT - 0.1 then dolly_valve:set(1); note('dolly: emergency valve open, bottle empties') end
    end
    local aim = (dolly_held or dolly_wait > 0 or dolly_valve:get() > 0.5) and 1 or 0
    handle_at = handle_at + clamp(aim - handle_at, -VALVE_SPEED * STEP, VALVE_SPEED * STEP)
    dolly_handle:set(handle_at)
    -- zero notch: the lever stands in it with the engine off at the start and after every engine stop; a running engine or an opened throttle takes it out
    local e = math.floor(engine:get() + 0.5)
    if e ~= last_engine then notch:set(e == 0 and 1 or 0); last_engine = e end
    if throttle:get() > IDLE then notch:set(0) end
    -- canopy handle: gives a little while held, comes all the way after two seconds
    if handle_held then
        handle_held = handle_held + STEP
        if handle_held >= HOLD_TIME - 1e-6 and not handle_pulled then
            handle_pulled = true; dispatch_action(nil, THROW_CANOPY, 1); note('canopy: emergency handle pulled')
        end
    end
    if canopy_gone:get() > 0.5 then was_gone = true elseif was_gone then was_gone, handle_pulled, handle_held = false, false, nil end      -- repaired: a new canopy, a new wire
    local pull = handle_pulled and 1 or handle_held and 0.12 or 0
    canopy_handle:set(canopy_handle:get() + clamp(pull - canopy_handle:get(), -STEP / HANDLE_TIME, STEP / HANDLE_TIME))
    if strokes > 0 then strokes = strokes - STEP; if strokes <= 0 then pump_aim = nil end end
    wait = wait - STEP
    if wait <= 0 then wanted = nil end
    help_trim()
    -- Hold the trim command, like a key, until the waiting movement is used up. The first command costs its full run.
    local way = trim_left > 0 and 1 or -1
    local cost = RATE * (trim_way == way and STEP or RUN)
    if math.abs(trim_left) >= cost - 1e-6 then
        trim_left, trim_way = trim_left - way * cost, way          -- first, so that hear_trim knows the wheel's own order
        dispatch_action(nil, way > 0 and TRIM_UP or TRIM_DOWN, 1)
    else trim_left, trim_way = 0, 0 end
end

need_to_be_closed = false
