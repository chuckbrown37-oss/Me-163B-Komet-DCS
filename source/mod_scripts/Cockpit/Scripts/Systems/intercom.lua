-- Intercom: opens DCS's communication menu and uses the one radio. No switch in the cockpit, always on.
dofile(LockOn_Options.script_path .. 'devices.lua')
local dev = GetSelf()
GUI = {}

local function note(text) if log and log.write then log.write('ME163 RADIO', log.INFO, text) end end
function post_initialize()
    local good, why = pcall(function() dev:set_communicator(devices.RADIO); dev:make_setup_for_communicator() end)
    note(good and 'intercom ready' or 'intercom: ' .. tostring(why))
end

need_to_be_closed = false
