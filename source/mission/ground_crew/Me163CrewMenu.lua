-- Puts the Komet's ground crew into the F10 radio menu (single player). Run once with DO SCRIPT FILE, one second into the mission.
-- Each entry only raises a flag. Three mission triggers pass the flags on to the cockpit, because a mission script cannot reach it.
ME163_CREW = ME163_CREW or {}
local M = ME163_CREW
M.FIRST_FLAG = 16301
M.ITEMS = {
    'Request ground crew',            -- flag 16301, cockpit command 3031
    'Disconnect ground crew',         -- flag 16302, cockpit command 3032
    'Rearm and refuel',               -- flag 16303, cockpit command 3033
}
function M.order(n) env.info('ME163 CREW menu order ' .. n); trigger.action.setUserFlag(tostring(M.FIRST_FLAG + n - 1), true) end
function M.show()
    local unit = world.getPlayer()
    local group = unit and unit:isExist() and unit:getTypeName() == 'Me-163B' and unit:getGroup()
    local id = group and group:getID() or nil
    if id == M.shown_for then return end
    for _, item in ipairs(M.shown or {}) do missionCommands.removeItemForGroup(M.shown_for, item) end
    M.shown_for, M.shown = id, {}
    if not id then return end
    env.info('ME163 CREW menu entries added for group ' .. id)
    for n, text in ipairs(M.ITEMS) do M.shown[n] = missionCommands.addCommandForGroup(id, text, nil, M.order, n) end
end
if not M.running then
    M.running = true
    timer.scheduleFunction(function(_, t)
        local ok, why = pcall(M.show)
        if not ok then env.warning('ME163 CREW menu: ' .. tostring(why)) end
        return t + 5                                -- looks again: the player may change aircraft
    end, nil, timer.getTime() + 1)
end
