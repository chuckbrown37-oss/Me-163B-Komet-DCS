-- Adds the ground crew's F10 menu to a finished mission. IN, OUT, LIB, KIND are set by build_missions_crew.py. KIND 'cold' also makes the engine-off mission.
local src = assert(io.open(LIB)):read('*a'); src = src:sub(1, src:find('\nlocal EAST = ', 1, true)); assert(loadstring(src .. '\nload_, save_ = load, save'))()
local m, r, d = load_(IN .. '/mission', 'mission'), load_(IN .. '/l10n/DEFAULT/mapResource', 'mapResource'), load_(IN .. '/l10n/DEFAULT/dictionary', 'dictionary')
local w = load_(IN .. '/warehouses', 'warehouses'); assert(#m.trigrules == 1 and w.airports[28])
local p = m.coalition.blue.country[1].plane.group[1].route.points[1]; print('start', KIND, p.type, p.action, 'Mozdok belongs to', w.airports[28].coalition)
-- same layout as DCS's own missions: ONCE (C-130J FARP Operations), SWITCHED CONDITION (AH-64D Dawn Invasion)
r.ResKey_Action_7 = 'Me163CrewMenu.lua'
m.trig.conditions[2] = 'return(c_time_after(1) )'; m.trig.flag[2] = true
m.trig.actions[2] = 'a_do_script_file(getValueResourceByKey("ResKey_Action_7")); mission.trig.func[2]=nil;'
m.trig.func[2] = 'if mission.trig.conditions[2]() then mission.trig.actions[2]() end'
m.trigrules[2] = { comment = 'Ground crew: F10 menu', eventlist = '', predicate = 'triggerOnce', rules = { { seconds = 1, predicate = 'c_time_after' } }, actions = { { file = 'ResKey_Action_7', predicate = 'a_do_script_file' } } }
for i, o in ipairs({ { '16301', 3101, 'request' }, { '16302', 3102, 'disconnect' } }) do
    local n, flag, c = i + 2, o[1], o[2]
    m.trig.conditions[n] = 'return(c_flag_is_true("' .. flag .. '") )'; m.trig.flag[n] = true
    m.trig.actions[n] = 'a_cockpit_perform_clickable_action(8, ' .. c .. ', 1, "");a_clear_flag("' .. flag .. '");'
    m.trig.func[n] = ('if mission.trig.conditions[N]() then if not mission.trig.flag[N] then mission.trig.actions[N](); mission.trig.flag[N] = true;end; else mission.trig.flag[N] = false; end;'):gsub('N', n)
    m.trigrules[n] = { comment = 'Ground crew: ' .. o[3], eventlist = '', predicate = 'triggerFront', rules = { { flag = flag, predicate = 'c_flag_is_true' } },
        actions = { { predicate = 'a_cockpit_perform_clickable_action', cockpit_device = 8, command = c, value = 1, COCKPIT_ADDITIONAL_PLUGIN = '' }, { flag = flag, predicate = 'a_clear_flag' } } }
end
if KIND == 'cold' then
    assert(p.action == 'From Runway'); p.type, p.action, p.airdromeId = 'TakeOffGround', 'From Ground Area', nil
    local u = m.coalition.blue.country[1].plane.group[1]; local x, y, h = -83337, 835396, math.rad(262.77)      -- east end of the runway, on its middle line, heading 265 on the compass
    p.x, p.y, u.x, u.y, u.units[1].x, u.units[1].y, u.units[1].heading, u.units[1].psi = x, y, x, y, x, y, h, -h
    w.airports[28].coalition = 'BLUE'                                                -- so that DCS's own ground crew menu (F8) belongs to the player's side
    local t = d.DictKey_descriptionText_1
    local function rep(a, b) local i, j = t:find(a, 1, true); assert(i and not t:find(a, j, true), a); t = t:sub(1, i - 1) .. b .. t:sub(j + 1) end
    rep('IN SHORT: take off', 'IN SHORT: radio menu (\\), F10 Other, "Request ground crew". Wait for "Clear to start". Start the engine: Right Shift + Home. Then "Disconnect ground crew", close the canopy and take off')
    rep('You are lined up on the runway, engine running, full propellant', 'You are lined up on the runway, engine off, canopy open, full propellant')
    d.DictKey_descriptionText_1, d.DictKey_sortie_5 = t, 'Me 163B: ground crew start, C-130 intercept'
end
save_(OUT .. '/mission', 'mission', m); save_(OUT .. '/mapResource', 'mapResource', r); save_(OUT .. '/dictionary', 'dictionary', d); save_(OUT .. '/warehouses', 'warehouses', w)
