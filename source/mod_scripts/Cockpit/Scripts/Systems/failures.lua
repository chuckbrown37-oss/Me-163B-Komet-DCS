-- Tells the pilot in one line why something broke. The flight model decides (its limits are at the top of me163_failures.h);
-- this only reads ME163_NOTICE and ME163_NOTICE_COUNT, and writes the same line to dcs.log as "ME163 FAILURE".
dofile(LockOn_Options.script_path .. 'Systems/hints.lua')
local STEP = 0.1
make_default_activity(STEP)
local notice, count, wait = get_param_handle('ME163_NOTICE'), get_param_handle('ME163_NOTICE_COUNT'), get_param_handle('ME163_RELIGHT_WAIT')
-- same order as Failures::Cause
local TEXT = {
    'Too much g: the wings are bent.',
    'Too much g: a wing failed.',
    'Too fast: the airframe is being damaged. Slow down.',
    'Too fast: the aircraft broke up.',
    'Hard landing: the landing gear is damaged.',
    'Hard landing: the landing gear collapsed.',
    'The hull hit the ground hard.',
    'The impact broke the airframe.',
    'The propellant exploded.',
    'Throttle opened too fast: the engine is burning roughly.',
    'Throttle closed too fast: the engine is burning roughly.',
    'The engine cut out.',
    'The engine exploded.',
    [15] = 'Too fast with the flaps down: the flaps are bent.',
    [16] = 'Too fast with the flaps down: the flaps tore off.',
}
local RELIGHT, seen = 14, nil
local flaps, flap_kmh, flap_side = get_param_handle('ME163_FLAPS'), get_param_handle('ME163_FLAP_KMH'), get_param_handle('ME163_FLAP_SIDE')

TEXT[20] = 'Dolly dropped too low: it bounced back up and hit the aircraft.'
local TIP = { [20] = ' Drop it at 6 to 9 m (20 to 30 ft).' }

-- When the propellant explodes, our own missions add DCS's big explosion within a tenth of a second (they watch argument 245). In any other mission this does it a moment later,
-- if DCS lets a cockpit script into the mission and the aircraft is still there. Otherwise it only breaks up and burns.
local BLAST = [[
local unit = world.getPlayer()
if unit and unit:isExist() and unit:getTypeName() == 'Me-163B' then
    local p, power = unit:getPoint(), 100 + 300 * math.max(0, math.min(1, unit:getFuel() or 0))
    env.info(string.format('ME163 BLAST from the aircraft, power %.0f', power)); trigger.action.explosion(p, power)
end
]]
local blast_in
local function blast()
    if not blast_in then return end
    blast_in = blast_in - STEP
    if blast_in > 0 then return end
    blast_in = nil
    local good, why = false, 'no way into the mission'
    if type(a_do_script) == 'function' then good, why = pcall(a_do_script, BLAST) end
    if log and log.write then log.write('ME163 FAILURE', log.INFO, 'big explosion asked for: ' .. tostring(good) .. ', ' .. tostring(why)) end
end

function post_initialize() seen = count:get() end
function SetCommand() end
function update()
    blast()
    local n = count:get()
    if seen == nil or n < seen then seen = n end            -- a new flight starts the count again
    if n == seen then return end
    seen = n
    local code = math.floor(notice:get() + 0.5)
    local also = ''
    if code == 9 or code > 100 then blast_in = 0.25 end
    if code > 100 then code, also = code - 100, ' The propellant exploded.' end      -- the flight model adds 100 to the cause
    local text = code == RELIGHT and string.format('Engine too hot to restart. Wait %d seconds.', math.ceil(wait:get())) or TEXT[code]
    if not text then return end
    text = text .. also .. (TIP[code] or '')
    hints.show(text, 8)
    if log and log.write then
        log.write('ME163 FAILURE', log.INFO, text)
        if code == 15 or code == 16 then
            local side = flap_side:get()
            log.write('ME163 FLAPS', log.INFO, string.format('%s, %.0f km/h, %.0f%% down, %s', code == 15 and 'bent' or 'torn off', flap_kmh:get(), 100 * flaps:get(), side < 0 and 'left first' or side > 0 and 'right first' or 'both sides'))
        end
    end
end
need_to_be_closed = false
