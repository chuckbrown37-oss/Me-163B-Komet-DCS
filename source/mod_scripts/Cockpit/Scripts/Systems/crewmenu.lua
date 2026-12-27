-- F10 entries from the aircraft itself, so that they are there in every mission. Only works if DCS lets a cockpit script use the mission's own functions;
-- if not, nothing happens except lines in dcs.log ("ME163 CREW MENU"). As a client in multiplayer the mission belongs to the server: expect no entries there.
-- Used by groundcrew.lua: crew_menu.update(step, orders).
local FIRST, WORKS = 16311, 16310                         -- flags: 16311 request, 16312 disconnect, 16313 rearm and refuel; 16310 = the script has run
local REARM_WINDOW = 1560                                 -- iCommandMissionResourcesManagement, DCS's own key Left Alt + '
local SCRIPT = [[
if not ME163_AIR_MENU and not (ME163_CREW and ME163_CREW.running) then      -- our own missions bring the same entries
    ME163_AIR_MENU = { shown = {} }
    local M = ME163_AIR_MENU
    function M.order(n) env.info('ME163 CREW MENU order ' .. n); trigger.action.setUserFlag(tostring(16310 + n), true) end
    function M.show()
        local unit = world.getPlayer()
        local group = unit and unit:isExist() and unit:getTypeName() == 'Me-163B' and unit:getGroup()
        local id = group and group:getID() or nil
        if id == M.shown_for then return end
        for _, item in ipairs(M.shown) do missionCommands.removeItemForGroup(M.shown_for, item) end
        M.shown_for, M.shown = id, {}
        if not id then return end
        local names = { 'Request ground crew', 'Disconnect ground crew', 'Rearm and refuel' }
        for n, text in ipairs(names) do
            M.shown[#M.shown + 1] = missionCommands.addCommandForGroup(id, text, nil, M.order, n)
        end
        env.info('ME163 CREW MENU entries added by the aircraft: ' .. #M.shown)
    end
    timer.scheduleFunction(function(_, t)
        local ok, why = pcall(M.show)
        if not ok then env.warning('ME163 CREW MENU: ' .. tostring(why)) end
        return t + 5
    end, nil, timer.getTime() + 1)
end
trigger.action.setUserFlag('16310', true)
]]
crew_menu = {}
local time, stage, wait = 0, 'START', 0
local function note(text) if log and log.write then log.write('ME163 CREW MENU', log.INFO, text) end end
local function flag(n) local good, v = pcall(c_flag_is_true, n); return good and v == true end
local function clear(n) pcall(a_clear_flag, n) end

function crew_menu.update(step, orders)
    if stage == 'OFF' then return end
    time = time + step
    if stage == 'START' then
        if time < 5 then return end                       -- our own missions add their entries after one second
        note(string.format('from the cockpit: a_do_script %s, c_flag_is_true %s, a_clear_flag %s, a_set_flag %s', type(a_do_script), type(c_flag_is_true), type(a_clear_flag), type(a_set_flag)))
        if type(a_do_script) ~= 'function' then stage = 'OFF'; note('not possible: DCS gives this script no way into the mission'); return end
        local good, back = pcall(a_do_script, SCRIPT)
        note('script handed over: ' .. tostring(good) .. ', ' .. tostring(back))
        if not good or type(c_flag_is_true) ~= 'function' or type(a_clear_flag) ~= 'function' then stage = 'OFF'; note('entries cannot reach the cockpit'); return end
        stage, time = 'ASKED', 0
    elseif stage == 'ASKED' then
        if flag(WORKS) then stage = 'ON'; note('works: the entries reach the cockpit') elseif time > 5 then stage = 'OFF'; note('no answer from the mission') end
    else
        wait = wait - step
        if wait > 0 then return end
        wait = 0.2
        for n = 1, 3 do
            if flag(FIRST + n - 1) then
                clear(FIRST + n - 1); note('entry ' .. n .. ' chosen')
                if n == 1 then orders.on() elseif n == 2 then orders.off() else dispatch_action(nil, REARM_WINDOW) end
            end
        end
    end
end
