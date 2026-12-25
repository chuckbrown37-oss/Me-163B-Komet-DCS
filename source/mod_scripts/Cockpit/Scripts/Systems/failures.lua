-- Tells the pilot in one line why something broke. The flight model decides (its limits are at the top of me163_failures.h);
-- this only reads ME163_NOTICE and ME163_NOTICE_COUNT, and writes the same line to dcs.log as "ME163 FAILURE".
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
}
local RELIGHT, seen = 14, nil

function post_initialize() seen = count:get() end
function SetCommand() end
function update()
    local n = count:get()
    if seen == nil or n < seen then seen = n end            -- a new flight starts the count again
    if n == seen then return end
    seen = n
    local code = math.floor(notice:get() + 0.5)
    local also = ''
    if code > 100 then code, also = code - 100, ' The propellant exploded.' end      -- the flight model adds 100 to the cause
    local text = code == RELIGHT and string.format('Engine too hot to restart. Wait %d seconds.', math.ceil(wait:get())) or TEXT[code]
    if not text then return end
    text = text .. also
    if print_message_to_user then print_message_to_user(text, 8) end
    if log and log.write then log.write('ME163 FAILURE', log.INFO, text) end
end
need_to_be_closed = false
