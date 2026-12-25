-- Turns mouse clicks into the same commands the keys and axes send to the flight model.
-- It keeps no lever positions of its own: the flight model answers and the levers follow, so mouse, keys and axes agree.
dofile(LockOn_Options.script_path .. 'click_commands.lua')
local STEP = 0.02
make_default_activity(STEP)

local dev = GetSelf()
local THROTTLE_AXIS, TRIM_UP, TRIM_DOWN, TRIM_RESET = 2004, 95, 96, 97
local PRESS = { [click.SKID_LEVER] = 68, [click.FLAP_LEVER] = 72, [click.CANOPY_LEVER] = 71, [click.ENGINE_START] = 309, [click.ENGINE_STOP] = 310 }
local BUTTON = { [click.ENGINE_START] = get_param_handle('ME163C_BUTTON_START'), [click.ENGINE_STOP] = get_param_handle('ME163C_BUTTON_STOP') }
local throttle = get_param_handle('ME163_THROTTLE')          -- read only
-- Dolly button: drops only the dolly, the skid stays down. The command is used by nothing else. The flight model decides:
-- it does nothing on the ground or once the dolly is gone. The cap goes in on a click, for at least 0.15 s so that it can be seen.
local DROP_DOLLY, IN_TIME = 10163, 0.15
local dolly_button = get_param_handle('ME163C_BUTTON_DOLLY')
dolly_button:set(0)
local dolly_held, dolly_in = false, 0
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
-- if any other control is clicked in the same moment, that one wins and the canopy stays as it is. Its own two areas count as one click.
local SAME_MOMENT = 0.08
local canopy_wait, other_click = 0, 0

-- Click areas of levers that travel far. DCS renews the place of an area only right after a click, before the lever has moved.
-- So it is asked again while the lever moves and for a moment after (throttle: once it stands still, not in the middle of a drag).
-- If DCS refuses, everything goes on working with the areas at their old places.
local FOLLOW = {
    { arg = 39, points = { 'PNT_CANOPY_LEVER', 'PNT_CANOPY_LEVER_ARM' } },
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

local wanted, wait, trim_left = nil, 0, 0
local function clamp(x, a, b) return math.max(a, math.min(b, x)) end

for _, c in pairs(click) do dev:listen_command(c) end
dev:listen_command(TRIM_RESET)

-- The flight model runs the trim for 0.06 s after each trim command, at 0.15 of full travel per second.
local RATE, RUN = 0.15, 0.06
local PER_CLICK = 0.2                                     -- one mouse wheel step (0.1) asks for 0.02 of trim
local trim_way = 0                                        -- direction now being sent, 0 = none

function SetCommand(command, value)
    if command == TRIM_RESET then trim_left, trim_way = 0, 0; return end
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
        if dolly_held then
            dolly_in = IN_TIME
            dispatch_action(nil, DROP_DOLLY, 1)
        end
        dolly_button:set((dolly_held or dolly_in > 0) and 1 or 0)
        return
    end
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
    follow_levers()
    if canopy_wait > 0 then
        canopy_wait = canopy_wait - STEP
        if canopy_wait <= 1e-6 then canopy_wait = 0; dispatch_action(nil, PRESS[click.CANOPY_LEVER], 1) end
    end
    sight = clamp(sight + sight_key * KEY_RATE * STEP, 0, 1)
    local knob = dimmer:get()
    dimmer:set(knob + clamp(sight - knob, -KNOB_SPEED * STEP, KNOB_SPEED * STEP))
    dolly_button:set((dolly_held or dolly_in > 0) and 1 or 0)
    dolly_in = math.max(0, dolly_in - STEP)
    wait = wait - STEP
    if wait <= 0 then wanted = nil end
    -- Hold the trim command, like a key, until the waiting movement is used up. The first command costs its full run.
    local way = trim_left > 0 and 1 or -1
    local cost = RATE * (trim_way == way and STEP or RUN)
    if math.abs(trim_left) >= cost - 1e-6 then
        dispatch_action(nil, way > 0 and TRIM_UP or TRIM_DOWN, 1)
        trim_left, trim_way = trim_left - way * cost, way
    else trim_left, trim_way = 0, 0 end
end

need_to_be_closed = false
