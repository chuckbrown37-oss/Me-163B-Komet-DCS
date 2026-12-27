-- Reads the finished mission back and flies its prompt script through made-up flights. DIR and DCS are set by build_testflight.py.
local bad = 0; local C130 = KIND == 'C-130'; local ONE, WORD, NUM = C130 and 'C-130' or 'B-17', C130 and 'transport' or 'bomber', C130 and 6 or 9
local function check(ok, what) if not ok then bad = bad + 1 end; print((ok and 'ok    ' or 'FAIL  ') .. what) end
local function load(path, name) local e = {}; local f = assert(loadfile(path)); setfenv(f, e); f(); return assert(e[name]) end
local m, d, r = load(DIR .. '/mission', 'mission'), load(DIR .. '/l10n/DEFAULT/dictionary', 'dictionary'), load(DIR .. '/l10n/DEFAULT/mapResource', 'mapResource')
check(m.version == 23 and m.theatre == 'Caucasus' and d[m.sortie] ~= '' and #d[m.descriptionText] > 500, 'mission, title and briefing read back')
local db = assert(io.open(DCS .. '/Scripts/Database/db_countries.lua')):read('*a'); local usa = db:match('country:get%("USA"%).-country:get%("') or db
check(usa:find('"' .. KIND .. '"', 1, true), 'the ' .. KIND .. ' belongs to the USA')
local function has(t, v) for _, x in pairs(t) do if x == v then return true end end end
check(has(m.coalitions.red, 2) and not has(m.coalitions.blue, 2) and has(m.coalitions.blue, 6), 'USA on red, Germany on blue')
do
    local n, list = 0, {}; for k in pairs(m.requiredModules) do n = n + 1; list[#list + 1] = k end; table.sort(list)
    check(m.requiredModules['Me-163B'] and (C130 and n == 1 or not C130 and n == 2 and m.requiredModules['WWII Armour and Technics']), 'modules the mission asks for: ' .. table.concat(list, ', '))
    local types = {}; for _, side in pairs(m.coalition) do for _, c in pairs(side.country or {}) do for _, kind in ipairs({ 'plane', 'helicopter', 'vehicle', 'ship', 'static' }) do for _, g in pairs(c[kind] and c[kind].group or {}) do for _, x in pairs(g.units) do types[#types + 1] = x.type end end end end end
    check(#types == 1 and types[1] == 'Me-163B', 'units placed in the mission file: ' .. table.concat(types, ', '))
    local s = assert(io.open(DIR .. '/l10n/DEFAULT/Me163Intercept.lua')):read('*a'); check(not C130 or not s:find('B%-17G') and not s:find('WWII'), 'nothing in the script asks for the WWII pack, if it must not')
end
local p = m.coalition.blue.country[1].plane.group[1]; local u = p.units[1]
check(u.type == 'Me-163B' and u.skill == 'Player' and u.payload.fuel == 2026 and u.payload.gun == 100 and p.route.points[1].action == 'From Ground Area' and p.route.points[1].type == 'TakeOffGround' and p.route.points[1].airdromeId == nil, 'player: Me 163B, engine off, on the Mozdok runway, 2,020 kg, guns full')
check(r[m.trigrules[1].actions[1].file] == 'Me163Intercept.lua' and assert(loadstring(m.trig.actions[1])) and assert(loadstring(m.trig.funcStartup[1])), 'the start trigger loads the script')
check(m.start_time == 61200 and m.weather.clouds.density == 0, '17:00, clear')
do  -- the briefing picture, and no studio logo any more
    local h = assert(io.open(DIR .. '/l10n/DEFAULT/' .. r[m.pictureFileNameB[1]], 'rb')); check(r[m.pictureFileNameB[1]] == 'Me163_briefing.jpg' and #h:read('*a') > 50000, 'briefing picture is in the mission'); h:close()
    local n = 0; for _, v in pairs(r) do if v:lower():find('logo') or v:find('PaleRider') then n = n + 1 end end
    check(n == 0 and #m.trigrules[1].actions == 1 and not m.trig.actions[1]:find('picture') and not io.open(DIR .. '/l10n/DEFAULT/PaleRider37_logo.png', 'rb'), 'no logo and no flash at the start')
end


local CL = assert(loadfile(HERE .. '/climbs.lua'))()
local function at_(t, tab, c) for i = 1, #tab - 1 do local a, b = tab[i], tab[i + 1]; if t <= b[1] then return a[c] + (b[c] - a[c]) * math.max(0, (t - a[1]) / (b[1] - a[1])) end end; return tab[#tab][c] end
local function lerp(t, pts) return at_(t, pts, 2) end
local H = math.rad(262.6)          -- to the west: every logged flight started that way
-- opts: cs climb file, k time factor (above 1 = slower), turn degrees off the runway, pack = false: no WWII pack, after(t since level, S), events(t, S, fire)
local function fly(o, seconds)
    local T, q, said, menu, marks, B, made, handler, res = 0, {}, {}, {}, 0, {}, 0, nil, {}
    local tab, k, hdg = CL[o.cs or 500], o.k or 1, H + math.rad(o.turn or 0)
    local S = { x = -83337, z = 835396, h = 0, v = 0, vs = 0, fuel = 1, dolly = 1, flaps = 1, rounds = 120, canopy = 0, skid = 1 }
    local T0 = tab[1][1]; local W = o.wait or 40
    local level
    local function ammo() return { { count = S.rounds, desc = {} } } end
    local pl = { isExist = function() return not S.gone end, getPoint = function() return { x = S.x, y = 155 + 1.1 + S.h, z = S.z } end, getVelocity = function() local c = math.sqrt(math.max(0, S.v ^ 2 - S.vs ^ 2)); return { x = c * math.cos(hdg), y = S.vs, z = c * math.sin(hdg) } end,
        getFuel = function() return S.fuel end, getDrawArgumentValue = function(_, a) return ({ [3] = S.skid, [5] = S.dolly, [9] = S.flaps, [38] = S.canopy, [245] = 0 })[a] or error('argument ' .. a) end, getAmmo = ammo, getName = function() return u.name end }
    local e = { math = math, string = string, ipairs = ipairs, pairs = pairs, type = type, pcall = pcall, tostring = tostring, table = table,
        timer = { getTime = function() return T end, scheduleFunction = function(f, a, t) assert(t >= T); q[#q + 1] = { f, a, t } end },
        land = { SurfaceType = { LAND = 1, ROAD = 4, RUNWAY = 5 }, getHeight = function(v) assert(v.x and v.y); return 155 end, getSurfaceType = function() return 1 end },
        atmosphere = { getWind = function() return { x = 0, y = 0, z = 0 } end }, env = { info = function(t) if o.log then print('        ' .. t) end end }, Object = { Category = { UNIT = 1, WEAPON = 2, STATIC = 3, BASE = 4, SCENERY = 5 } },
        world = { VolumeType = { SPHERE = 2 }, event = { S_EVENT_HIT = 2, S_EVENT_CRASH = 5, S_EVENT_DEAD = 8 }, addEventHandler = function(h) handler = h end, searchObjects = function() end },
        Group = { Category = { AIRPLANE = 0 } },
        coalition = { addGroup = function(c, cat, g)
            assert(c == 2 and cat == 0 and #g.units == 3 and #g.route.points == 2 and g.name and g.task); if o.pack == false then error('unknown type') end
            made = made + 1
            for _, n in ipairs(g.units) do assert(n.type == KIND and n.alt > 1000 and n.speed > 80 and not B[n.name], n.name); B[n.name] = { x = n.x, y = n.alt, z = n.y, v = n.speed, h = n.heading, born = T }; res.gap = math.sqrt((n.x - S.x) ^ 2 + (n.y - S.z) ^ 2) end
            return {} end },
        Unit = { getByName = function(x) if x == u.name then return T >= 2 and pl or nil end; local b = B[x]; return b and { isExist = function() return not b.dead end, destroy = function() b.dead = true end, getPoint = function() return { x = b.x, y = b.y, z = b.z } end } or nil end },
        missionCommands = { addCommand = function(name, path, f) assert(path == nil and f); menu[name] = f end },
        trigger = { smokeColor = { Green = 0, Red = 1, White = 2, Orange = 3, Blue = 4 }, action = { explosion = function() end, outText = function(t, s) assert(type(t) == 'string' and s > 0); said[#said + 1] = { T, t } end, smoke = function() end, effectSmokeBig = function() end, markToAll = function() marks = marks + 1 end } } }
    setmetatable(e, { __index = function(_, k) error('script uses something DCS does not give it: ' .. tostring(k)) end })
    local f = assert(loadfile(DIR .. '/l10n/DEFAULT/Me163Intercept.lua')); setfenv(f, e); f()
    while T < seconds do
        T = T + .1; if S.back then hdg = H + math.pi end; if S.back and S.x > -83480 then S.back = nil; hdg = H end
        if not level then
            local t = T0 + (T - W) / k
            S.fuel = 1 - T * .0045; if T < W then S.v = W < 1e5 and lerp(T, { { W - 12, 0 }, { W, 90 } }) or 0 end
            if T >= W and t < tab[1][1] + 1e9 then S.h = math.max(0, at_(t, tab, 2) - (tab[1][2] > 5 and 0 or 0)); S.v = at_(t, tab, 3) / 3.6; S.vs = at_(t, tab, 4) / k; S.fuel = at_(t, tab, 5) / 2026 * 1; if S.h > 60 then S.dolly = 0; S.skid = 0; S.flaps = 0 end end
            if made > 0 and not res.t then local b; for n, x in pairs(B) do if n:find('%-1$') then b = x end end
                if S.h + 155 >= b.y + 700 then local dx, dz = b.x - S.x, b.z - S.z; res = { t = T, gap = res.gap, ahead = dx * math.cos(hdg) + dz * math.sin(hdg), aside = -dx * math.sin(hdg) + dz * math.cos(hdg), alt = b.y, fuel = S.fuel * 2026, home = math.sqrt((S.x + 83488) ^ 2 + (S.z - 834206) ^ 2), time = t }; level = T; S.vs = 0 end end
        elseif o.after then o.after(T - level, S) end
        local c = math.sqrt(math.max(0, S.v ^ 2 - S.vs ^ 2)); S.x = S.x + c * math.cos(hdg) * .1; S.z = S.z + c * math.sin(hdg) * .1
        for _, b in pairs(B) do b.x = b.x + b.v * math.cos(b.h) * .1; b.z = b.z + b.v * math.sin(b.h) * .1 end
        if o.events then o.events(T, S, function(x) handler:onEvent(x) end, B, menu) end
        for i = #q, 1, -1 do if q[i][3] <= T then local x = table.remove(q, i); local again = x[1](x[2], x[3]); if again then q[#q + 1] = { x[1], x[2], again } end end end
    end
    local once, before = {}, nil
    for _, x in ipairs(said) do local id = x[2]:match('^(%d+)%.') or x[2]:find('^PROPELLANT LOW') and 'P' or x[2]:find('^TURN HOME') and 'T' or x[2]:find('dolly is still') and 'D' or x[2]:find('DOWN\n') and 'K' or x[2]:find('lost') and 'L' or x[2]:find('DID NOT APPEAR') and 'N' or x[2]:find('^Over 900') and 'F' or x[2]:find('^Mach') and 'M' or '?'; if id ~= before then once[#once + 1] = id end; before = id end
    return table.concat(once, ' '), said, menu, res, marks, made, B
end
local function text(l, id) for _, x in ipairs(l) do if x[2]:find('^' .. id .. '%. ') then return x[2] end end return '' end

print('  where the bombers are when the climb ends')
for _, c in ipairs({ { cs = 500 }, { cs = 450 }, { cs = 575 }, { cs = 650 }, { cs = 500, k = .85 }, { cs = 500, k = 1.15 }, { cs = 500, turn = 15 }, { cs = 500, turn = -40 } }) do
    local o, said, _, r = fly(c, 260); local ok = r.t and r.ahead > 3000 and r.ahead < (c.cs == 650 and 6000 or 5000) and                                  -- 650 km/h is faster than the briefing asks for
        r.aside > 300 and r.aside < 800
    check(ok, r.t and string.format('climb %s km/h, time x%.2f, %+d deg: %.1f km ahead, %.0f m right, at %d m, %.0f kg left, %.0f km out, placed %.1f km ahead, %.0f s after full throttle', c.cs, c.k or 1, c.turn or 0, r.ahead / 1000, r.aside, r.alt, r.fuel, r.home / 1000, r.gap / 1000, r.time) or 'no level-off: ' .. o)
end
-- a whole flight: attack, propellant gone, glide, landing
local function home(t, S)
    S.back = t > 90
    S.fuel = math.max(0, S.fuel - .1 * (t < 60 and .0041 or 0)); if t > 60 then S.fuel = lerp(t, { { 60, S.fuel }, { 90, 0 } }) end
    local h = { { 0, 6550 }, { 30, 5700 }, { 90, 6000 }, { 500, 900 }, { 580, 0 }, { 900, 0 } }; S.h = lerp(t, h); S.vs = (lerp(t + .1, h) - S.h) * 10
    S.v = lerp(t, { { 0, 200 }, { 90, 180 }, { 500, 90 }, { 580, 68 }, { 600, 0 }, { 900, 0 } }); if t > 480 then S.skid = 1 end; if S.v < 1 then S.v = 0 end
end
local o, said, menu, r, marks, made = fly({ after = home, events = function(T, S, fire) if T > 20 and T < 20.15 then S.rounds = 110 end end }, 900)
check(o:find('^1 2 3 4 5 6 7 .*P.*8 9 10$') and made == NUM / 3, 'whole flight, prompts in order: ' .. o)
local before; for _, x in ipairs(said) do local id = x[2]:match('^[^\n]+'); if id ~= before then print(string.format('        %4.0f s  %s', x[1], x[2]:gsub('\n', ' / '))) end; before = id end
check(text(said, 7):find("12 o'clock") and text(said, 7):find('below you'), 'at the attack the bombers are ahead and below'); check(marks == 4, marks .. ' map markers')
for _, k in ipairs({ 'Repeat last instruction', 'Where are the ' .. WORD .. 's?', 'Where is the field?', 'Where do I land?', 'Guns: rounds and hits', 'Ready for take-off' }) do menu[k]() end
o, said, menu, r, _, made = fly({ pack = false }, 200); check(o:find('N') and made == 0 and select(2, o:gsub('N', '')) == 1, 'no WWII pack: said once, the flight goes on: ' .. o)
o, said, menu, r, _, made = fly({ events = function(T, S) if T > 90 then S.gone = true end end }, 150); check(o:find('L$'), 'crash: ' .. o)
o, _, _, _, _, made = fly({ wait = 1e6 }, 200); check(o == '1 2' and made == 0, 'sits still: ' .. o)
do  -- two bombers shot down, each counted once
    local sent = {}; local me = { getName = function() return u.name end }; local function n_(n) return { getName = function() return n end } end
    o, said = fly({ after = home, events = function(T, S, fire) for t, x in pairs({ [200] = { id = 2, initiator = me, target = n_(ONE .. ' 1-2') }, [201] = { id = 8, initiator = n_(ONE .. ' 1-2') }, [202] = { id = 5, initiator = n_(ONE .. ' 1-2') }, [215] = { id = 5, initiator = n_(ONE .. ' 1-5') }, [216] = { id = 8 } }) do if T > t and not sent[t] then sent[t] = true; fire(x) end end end }, 900)
    do local n = 0; for _, x in ipairs(said) do if x[2]:find(WORD:upper() .. ' DOWN', 1, true) or x[2]:find(WORD:upper() .. 'S DOWN', 1, true) then n = n + 1 end; if WORD ~= 'bomber' and x[2]:find('BOMBER') then n = -99 end end; check(n > 0, 'kills are called by the right name: ' .. WORD) end
    check(text(said, 10):find('1 hits, 2 ' .. WORD .. 's down'), 'kills counted once each: ' .. text(said, 10):gsub('\n', ' / '))
end
do  -- new bombers from the radio menu
    local done, B2; o, said, menu, r, _, made, B2 = fly({ after = function(t, S) S.v = 200 end, events = function(T, S, f, B, menu) if T > 230 and not done then done = true; menu['Send new ' .. WORD .. 's']() end end }, 240)
    local alive, old = 0, 0; for n, b in pairs(B2) do if n:sub(1, #ONE + 2) == ONE .. ' 2' and not b.dead then alive = alive + 1 elseif n:sub(1, #ONE + 2) == ONE .. ' 1' and not b.dead then old = old + 1 end end
    check(made == NUM / 3 * 2 and alive == NUM and old == 0, 'radio menu sends new ' .. WORD .. 's: ' .. alive .. ' new, ' .. old .. ' old left')
end
do  -- throttle opened with the flaps up: idle 1.1 kg/s, then full 8.1 kg/s
    local function try(name, want, flaps, flow, after)
        local f, n, first = 1, 0, nil; local _, l = fly({ wait = 1e6, events = function(T, S) f = f - flow(T) / 2026 * .1; S.fuel = f; S.flaps = flaps(T); S.v = after and after(T) or 0 end }, 60)
        for _, x in ipairs(l) do if x[2]:find('^FLAPS UP: lower them before takeoff') then n = n + 1; first = first or x[1] end end
        check(n == want, name .. ': ' .. n .. ' warning(s)' .. (first and string.format(', first at %.1f s', first) or ''))
    end
    local up, dn = function() return 0 end, function() return 1 end; local full = function(T) return T > 30 and 8.1 or 1.1 end
    try('flaps up, full throttle at 30 s', 1, up, full, function(T) return math.max(0, T - 32) * 3.4 end); try('flaps down, full throttle', 0, dn, full); try('flaps up, idle only', 0, up, function() return 1.1 end)
    try('flaps up, a little throttle', 0, up, function() return 2.4 end); try('two tries, throttled back between them', 2, up, function(T) return (T > 20 and T < 30 or T > 45) and 8.1 or 1.1 end)
    local _, l = fly({ events = function(T, S) S.flaps = S.h > 3 and 0 or 1 end }, 120); local n = 0; for _, x in ipairs(l) do if x[2]:find('^FLAPS UP') then n = n + 1 end end; check(n == 0, 'flaps raised after take-off: no warning')
end
do  -- staying low: one reminder two minutes after take-off, none on the way to a landing or once the targets are there
    local function low(name, want, set)
        local n, first = 0, nil; local _, l = fly({ events = function(T, S) if S.h > 3 or T > 60 then S.vs = 0; S.fuel = math.max(S.fuel, .5); set(T, S) end end }, 260)
        for _, x in ipairs(l) do if x[2]:find('come when you climb past 4,000 m. Heading 265.', 1, true) then n = n + 1; first = first or x[1] end end
        check(n == want, name .. ': ' .. n .. ' reminder(s)' .. (first and string.format(', at %.0f s', first) or ''))
    end
    low('low circuit like flight 11, skid still down', 1, function(T, S) S.h = math.min(S.h, 480); S.v = 169; S.skid = 1; S.flaps = 0 end)
    low('landing with flaps down', 0, function(T, S) S.h = math.min(S.h, 480); S.v = 80; S.skid = 1; S.flaps = 1 end)
    low('slow approach, flaps up', 0, function(T, S) S.h = math.min(S.h, 200); S.v = 88; S.vs = -3; S.skid = 1; S.flaps = 0 end)
    low('normal climb', 0, function(T, S) S.vs = 45 end)
    low('levels off at 3,000 m like flight 15', 1, function(T, S) S.h = math.min(S.h, 2850); S.v = 169; S.vs = 0; S.skid = 0; S.flaps = 0 end)
end
local longest, lines = 0, 0; _, said = fly({ after = home }, 900); for _, x in ipairs(said) do local k = 0; for l in x[2]:gmatch('[^\n]+') do k = k + 1; longest = math.max(longest, #l) end; lines = math.max(lines, k) end; check(longest <= 64 and lines <= 7, 'short enough for VR: at most ' .. lines .. ' lines of ' .. longest .. ' letters')
do  -- the landing message and the skid
    local function land(name, want, set)
        local seen, prev = {}, nil
        local _, l, menu = fly({ after = function(t, S) home(t, S); set(t, S) end }, 900)
        for _, x in ipairs(l) do local a = x[2]:match('^9%. LANDING\n([^\n]+)'); if a and a ~= prev then seen[#seen + 1] = a; prev = a end end
        check(table.concat(seen, ' > ') == want, name .. ': ' .. table.concat(seen, ' > '))
    end
    local U, D, F = 'Skid is UP: press G once.', 'Skid is DOWN: leave it.', ' Flaps down: Left Shift + F.'
    land('dolly dropped with the button, skid never raised', D .. F, function(t, S) S.skid = 1; S.flaps = 0 end)
    land('dolly dropped with G, pilot does nothing', U .. F, function(t, S) S.skid = 0; S.flaps = 0 end)
    local t0; land('skid up, pilot presses G after 10 s: it takes 4 s to come down', U .. F .. ' > ' .. D .. F, function(t, S) S.flaps = 0; if S.h < 1200 and S.vs < 0 and t > 90 then t0 = t0 or t end; S.skid = t0 and math.max(0, math.min(1, (t - t0 - 10) / 4)) or 0 end)
    local t1; land('skid down, pilot presses G by mistake and once more', D .. F .. ' > ' .. U .. F .. ' > ' .. D .. F, function(t, S) S.flaps = 0; if S.h < 1200 and S.vs < 0 and t > 90 then t1 = t1 or t end; local u = t1 and t - t1 or 0; S.skid = u < 10 and 1 or u < 14 and 1 - (u - 10) / 4 or u < 20 and 0 or math.min(1, (u - 20) / 4) end)
    land('skid and flaps down', D, function(t, S) S.skid = 1; S.flaps = 1 end)
end
print(bad == 0 and 'ALL CHECKS PASSED' or bad .. ' FAILED')

local o, l = fly({ wait = 1e6, events = function(T, S) S.fuel = 1; S.canopy = 1 end }, 200); check(o == '1', 'engine off: only the crew message, however long: ' .. o); print(l[1][2])
o, l = fly({ wait = 1e6, events = function(T, S) S.fuel = T < 90 and 1 or 1 - (T - 90) * 1.1 / 2026; S.canopy = 1 end }, 200); check(o == '1 2' and l[#l][1] > 90 and l[#l][1] < 96, 'engine lit at 90 s: take-off step at ' .. l[#l][1]); print(l[#l][2])
print(bad == 0 and 'COLD ALL PASSED' or 'COLD ' .. bad .. ' FAILED'); assert(bad == 0)
