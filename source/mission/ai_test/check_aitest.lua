-- Reads the AI test mission back and plays its script through made-up flights. DIR, DCS.
local bad = 0
local function check(ok, t) if not ok then bad = bad + 1 end; print((ok and 'ok    ' or 'FAIL  ') .. t) end
local function load(p, n) local e = {}; local f = assert(loadfile(p)); setfenv(f, e); f(); return assert(e[n]) end
local m, d, r = load(DIR .. '/mission', 'mission'), load(DIR .. '/l10n/DEFAULT/dictionary', 'dictionary'), load(DIR .. '/l10n/DEFAULT/mapResource', 'mapResource')
check(m.version == 23 and #d[m.descriptionText] > 500 and r.ResKey_Action_6 == 'Me163AITest.lua' and #m.pictureFileNameB == 0, 'mission, briefing and script read back')
local ids, uids, by, n = {}, {}, {}, 0
for _, s in ipairs({ 'blue', 'red' }) do for _, c in ipairs(m.coalition[s].country) do for _, g in ipairs(c.plane.group) do local u = g.units[1]
    assert(not ids[g.groupId] and not uids[u.unitId] and not by[g.name], g.name); ids[g.groupId], uids[u.unitId], by[g.name] = s, true, g; n = n + 1
    assert(#g.units == 1 and g.x == u.x and g.route.points[1].x == u.x and g.route.points[1].y == u.y and u.heading >= 0 and u.heading < 2 * math.pi, g.name)
    for i, p in ipairs(g.route.points) do assert(p.x and p.y and p.alt and p.speed and p.type and p.action, g.name .. i); for k, t in ipairs(p.task.params.tasks) do assert(t.number == k and t.enabled) end end end end end
check(n == 6, 'six aircraft, no number used twice')
local A, B, C, P = by['AI air attack'], by['AI take-off'], by['AI landing'], by['Me 163B']
check(P.units[1].skill == 'Player' and P.units[1].type == 'Me-163B' and not P.lateActivation, 'the player keeps the normal aircraft')
for _, g in ipairs({ A, B, C }) do local z = g.route.points[#g.route.points]; check(g.units[1].type == 'Me-163B-AI' and g.lateActivation and g.units[1].payload.fuel <= 2026 and z.type == 'Land' and z.action == 'Landing' and z.airdromeId == 26, g.name .. ': AI type, waits, ends with a landing at Mineralnye Vody') end
for a, t in pairs({ [A] = 'AI target 1', [B] = 'AI target 2' }) do local e; for _, k in ipairs(a.route.points[1].task.params.tasks) do if k.id == 'EngageGroup' then e = k.params.groupId end end; local g = by[t]
    check(e == g.groupId and ids[e] == 'red' and g.units[1].type == 'C-130' and g.lateActivation, a.name .. ' is ordered to attack ' .. t) end
check(B.route.points[1].type == 'TakeOff' and B.route.points[1].airdromeId == 26 and load(DIR .. '/warehouses', 'warehouses').airports[26].coalition == 'BLUE', 'B starts on the runway of its own side')
local ux, uy = math.cos(math.rad(115.3)), math.sin(math.rad(115.3)); local function off(g) local x, y = g.x + 51260, g.y - 705734; return x * ux + y * uy, x * -uy + y * ux end
check(P.units[1].x == -83337 and P.units[1].y == 835396 and math.abs(P.units[1].heading - 4.5862016754655) < 1e-9, 'the player stands on the runway as in Ground Crew Start')
local a1, r1 = off(A); local a2, r2 = off(by['AI target 1']); check(math.abs(a2 - a1 - 3000) < 5 and math.abs(r1 - r2) < 5, 'A starts 3 km behind its target')

local function play(o, seconds)
    local T, q, said, logs, U, H, menu, on = 0, {}, {}, {}, {}, nil, {}, {}
    for name, g in pairs(by) do local u = { x = g.x, z = g.y, y = name == B.name and 156 or g.units[1].alt, v = 100, air = name ~= B.name, name = name, alive = true }; U[name] = u
        function u.isExist() return u.alive and (on[name] or name == P.name) end; function u.getName() return name end; function u.getPoint() return { x = u.x, y = u.y, z = u.z } end; function u.getVelocity() return { x = 0, y = 0, z = u.v } end
        function u.getFuel() return .5 end; function u.getDrawArgumentValue(_, a) assert(a); return 0 end; function u.inAir() return u.air end; function u.destroy() u.alive = false end end
    local ev = { S_EVENT_SHOT = 1, S_EVENT_HIT = 2, S_EVENT_TAKEOFF = 3, S_EVENT_LAND = 4, S_EVENT_CRASH = 5, S_EVENT_DEAD = 8, S_EVENT_SHOOTING_START = 23, S_EVENT_INVALID = 0 }
    local e = setmetatable({ math = math, string = string, ipairs = ipairs, pairs = pairs, pcall = pcall, tostring = tostring, table = table, select = select, land = { getHeight = function(p) assert(p.x and p.y); return 155 end },
        env = { info = function(t) logs[#logs + 1] = t end }, trigger = { action = { outText = function(t, s) assert(s > 0); said[#said + 1] = t end } }, world = { event = ev, getPlayer = function() return U[P.name] end, addEventHandler = function(h) H = h end },
        timer = { getTime = function() return T end, scheduleFunction = function(f, a, t) q[#q + 1] = { f, a, t } end }, missionCommands = { addCommand = function(n, p, f) menu[n] = f end },
        Group = { getByName = function(x) if not by[x] or x == o.missing then return nil end; return { isExist = function() return on[x] and U[x].alive end, getUnit = function() return U[x] end, activate = function() assert(not on[x], x .. ' twice'); on[x] = T end } end } },
        { __index = function(t, k) if k == 'ME163_AITEST' then return nil end; error('unknown to DCS: ' .. tostring(k)) end })
    local f = assert(loadfile(DIR .. '/l10n/DEFAULT/Me163AITest.lua')); setfenv(f, e); f()
    while T < seconds do T = T + .1; if o.go then o.go(T, U, function(id, who, target) H:onEvent({ id = ev['S_EVENT_' .. id], initiator = U[who], target = target and U[target] }) end) end
        for _, j in ipairs(q) do if j[3] and T >= j[3] then local n = j[1](j[2], T); j[3] = n end end end
    e.ME163_AITEST.result(); local l = table.concat(logs, '\n'); check(not l:find('error', 1, true), '  no script error' .. (l:match('[^\n]*error[^\n]*') or '')); return said[#said], l, on, U
end
local done = {}; local function once(k, c) if c and not done[k] then done[k] = true; return true end end
local s, l, on, U = play({ go = function(T, U, E)
    if once(1, T > 40) then E('SHOOTING_START', A.name, 'AI target 1') end; if once(2, T > 41) then E('HIT', A.name, 'AI target 1') end; if once(3, T > 45) then E('CRASH', 'AI target 1') end
    if once(4, T > 90) then U[B.name].air = true; U[B.name].y = 200; E('TAKEOFF', B.name) end; if once(5, T > 200) then E('LAND', C.name) end end }, 320)
check(math.abs(on[A.name] - 15) < 1 and math.abs(on[B.name] - 60) < 1 and math.abs(on[C.name] - 60) < 1 and on['AI target 1'] and on['AI target 2'], 'A after 15 s, B and C after 60 s, targets with them')
check(s:find('A: attack from the air: fired, hit, shot down', 1, true) and s:find('B: take-off and attack: took off', 1, true) and s:find('C: landing: landed', 1, true) and U[B.name].alive, 'good flight: ' .. s:gsub('\n', ' | '))
check(select(2, l:gsub('AITEST t %d+ A:', '')) > 40 and l:find('38=0.00', 1, true), 'a log line every 5 seconds')
s, l, on, U = play({}, 200); check(not U[B.name].alive and s:find('did not take off in 90 s, removed', 1, true), 'B stays on the ground: taken away, said so')
s = play({ missing = C.name }, 100); check(s:find('C: landing: group is missing', 1, true), 'a missing group is said, the others go on')
print(bad == 0 and 'AI TEST PASSED' or 'AI TEST FAILED'); assert(bad == 0)
