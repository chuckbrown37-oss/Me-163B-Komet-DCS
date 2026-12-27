-- Reads a finished mission back and runs menu -> flag -> trigger -> cockpit command. DIR, LIB, KIND.
local src = assert(io.open(LIB)):read('*a'); src = src:sub(1, src:find('\nlocal EAST = ', 1, true)); assert(loadstring(src .. '\nload_ = load'))()
local m, r = load_(DIR .. '/mission', 'mission'), load_(DIR .. '/l10n/DEFAULT/mapResource', 'mapResource'); local bad = 0
local function check(ok, t) print((ok and 'ok    ' or 'FAIL  ') .. t); if not ok then bad = bad + 1 end end
local T, flags, got, items, jobs, ran = 0, {}, {}, {}, {}, {}
local E = setmetatable({ mission = m, getValueResourceByKey = function(k) return r[k] end, c_time_after = function(s) return T >= s end, c_flag_is_true = function(f) return flags[f] == true end, a_clear_flag = function(f) flags[f] = nil end,
    a_cockpit_perform_clickable_action = function(...) got[#got + 1] = table.concat({ ... }, ',') end, a_do_script_file = function(f) ran[#ran + 1] = f
        if f == 'Me163CrewMenu.lua' then local g = assert(loadfile(DIR .. '/l10n/DEFAULT/' .. f)); setfenv(g, S); g() end end }, { __index = _G })
local unit = { isExist = function() return true end, getTypeName = function() return 'Me-163B' end, getGroup = function() return { getID = function() return 1 end } end }
S = setmetatable({ world = { getPlayer = function() return unit end }, trigger = { action = { setUserFlag = function(f, v) flags[f] = v end } }, env = { info = function() end, warning = function(t) check(false, t) end },
    missionCommands = { addCommandForGroup = function(g, t, _, f, n) items[#items + 1] = { t, f, n }; return t end, removeItemForGroup = function() end },
    timer = { getTime = function() return T end, scheduleFunction = function(f, _, t) jobs[#jobs + 1] = { f, t } end } }, { __index = _G })
for _, k in ipairs({ 'actions', 'conditions', 'func', 'funcStartup' }) do for i, x in pairs(m.trig[k]) do local g = assert(loadstring(x)); setfenv(g, E); m.trig[k][i] = g end end
for _, f in pairs(m.trig.funcStartup) do f() end
local function go(s) for _ = 1, s * 10 do T = T + .1; for i = 2, 5 do if m.trig.func[i] then m.trig.func[i]() end end; for _, j in ipairs(jobs) do if j[2] and T >= j[2] then j[2] = j[1](nil, T) end end end end
go(20); check(table.concat(ran, ' ') == (KIND == 'ai' and 'Me163AITest.lua' or 'Me163Intercept.lua') .. ' Me163CrewMenu.lua', 'scripts, once each: ' .. table.concat(ran, ' '))
check(#items == 3 and items[3][1] == 'Rearm and refuel' and items[1][1] == 'Request ground crew' and items[2][1] == 'Disconnect ground crew', 'three F10 entries, shown once'); check(#got == 0, 'no order without the menu')
items[1][2](items[1][3]); go(2); items[2][2](items[2][3]); go(2); items[1][2](items[1][3]); go(2); items[3][2](items[3][3]); go(2)
check(table.concat(got, ' ') == '4,3031,1, 4,3032,1, 4,3031,1, 4,3033,1,' and m.coalition.blue.country[1].plane.group[1].frequency == 40, 'request, disconnect, request again, rearm; radio on 40 MHz: ' .. table.concat(got, ' ')); check(next(flags) == nil, 'flags are off again')
print(bad == 0 and 'CREW MENU PASSED ' .. KIND or 'CREW MENU FAILED ' .. KIND); assert(bad == 0)
