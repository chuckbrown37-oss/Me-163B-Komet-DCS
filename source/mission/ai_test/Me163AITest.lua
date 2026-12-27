-- Test of the computer-flown Me 163B: one attacks in the air, one takes off and attacks, one lands. Everything is written to dcs.log as "ME163 AITEST".
-- Uses only DCS's normal mission scripting functions. The groups lie ready in the mission (late activation).
ME163_AITEST = ME163_AITEST or {}
local A = ME163_AITEST
local TESTS = {
    { group = 'AI air attack', target = 'AI target 1', at = 15, title = 'A: attack from the air' },
    { group = 'AI take-off',   target = 'AI target 2', at = 60, title = 'B: take-off and attack' },
    { group = 'AI landing',                            at = 60, title = 'C: landing' },
}
local EVERY, GIVE_UP = 5, 90                                    -- s between log lines; B must be airborne this long after its start
local ARGS = { 38, 3, 5, 9, 50, 114, 851 }                      -- canopy, skid, dolly, flaps, pilot, pilot hidden, crew
local function log(t) env.info('ME163 AITEST ' .. t) end
local function say(t) trigger.action.outText('AI TEST  ' .. t, 12); log('MESSAGE ' .. t) end
local function first(name) local g = Group.getByName(name); local u = g and g:isExist() and g:getUnit(1); return u and u:isExist() and u or nil end
local function height(p) return p.y - land.getHeight({ x = p.x, y = p.z }) end
local function state(u)
    local p, v = u:getPoint(), u:getVelocity(); local a = {}
    for i, n in ipairs(ARGS) do a[i] = string.format('%d=%.2f', n, u:getDrawArgumentValue(n) or -1) end
    return string.format('x %.0f z %.0f alt %.0f height %.1f speed %.0f km/h climb %.1f fuel %.2f inAir %s args %s', p.x, p.z, p.y, height(p),
        3.6 * math.sqrt(v.x ^ 2 + v.y ^ 2 + v.z ^ 2), v.y, u:getFuel() or -1, tostring(u:inAir()), table.concat(a, ' '))
end
-- one word per fact, so that the result at the end can be read at a glance
local function mark(t, what, text) if not t.seen[what] then t.seen[what] = timer.getTime(); say(t.title .. ': ' .. text) end end
local function test_of(u) local ok, n = pcall(function() return u:getName() end); for _, t in ipairs(TESTS) do if ok and n == t.group then return t, 'self' elseif ok and t.target and n == t.target then return t, 'target' end end end

local NAMES = {}; for k, v in pairs(world.event) do NAMES[v] = k:gsub('S_EVENT_', '') end
local function event(e)
    local t, who = nil, nil
    if e.initiator then t, who = test_of(e.initiator) end
    if not t and e.target then t, who = test_of(e.target) end
    if not t then return end
    local n = NAMES[e.id] or tostring(e.id)
    log(string.format('EVENT t %.1f %s: %s by %s', timer.getTime(), t.title, n, who == 'self' and 'the Me 163' or 'its target'))
    if who == 'self' and e.initiator then
        if n == 'TAKEOFF' or n == 'RUNWAY_TAKEOFF' then mark(t, 'took off', 'it has taken off') end
        if n == 'LAND' or n == 'RUNWAY_TOUCH' then mark(t, 'landed', 'it has touched down') end
        if n == 'SHOT' or n == 'SHOOTING_START' then mark(t, 'fired', 'it is firing') end
        if n == 'HIT' and e.target and select(2, test_of(e.target)) == 'target' then mark(t, 'hit', 'it has hit its target') end
        if n == 'CRASH' then mark(t, 'crashed', 'it has crashed') end
        if n == 'ENGINE_SHUTDOWN' then mark(t, 'engine off', 'engine off') end
    elseif who == 'target' and (n == 'CRASH' or n == 'DEAD') and (t.seen.fired or t.seen.hit) then mark(t, 'shot down', 'its target is down') end
end
function A.result()
    local out = {}
    for _, t in ipairs(TESTS) do
        local s = {}; for _, w in ipairs({ 'took off', 'fired', 'hit', 'shot down', 'landed', 'engine off', 'crashed', 'removed' }) do if t.seen[w] then s[#s + 1] = w end end
        out[#out + 1] = t.title .. ': ' .. (t.failed or (#s > 0 and table.concat(s, ', ') or 'nothing yet'))
    end
    trigger.action.outText('AI TEST RESULT\n' .. table.concat(out, '\n'), 30); log('RESULT ' .. table.concat(out, ' | '))
end
local function start(t)
    local g = Group.getByName(t.group); if not g then t.failed = 'group is missing in the mission'; return say(t.title .. ': ' .. t.failed) end
    local w = t.target and Group.getByName(t.target); if w then w:activate() end
    g:activate(); t.on = timer.getTime(); say(t.title .. ' begins')
end
local last = -99
local function step(_, now)
    for _, t in ipairs(TESTS) do
        if not t.on and not t.failed and now >= t.at then start(t) end
        local u = t.on and first(t.group)
        if u then t.lived = true
            if t.group == 'AI take-off' and not t.seen['took off'] then
                if u:inAir() and height(u:getPoint()) > 15 then mark(t, 'took off', 'it has taken off')
                elseif now - t.on > GIVE_UP then t.failed = 'did not take off in ' .. GIVE_UP .. ' s, removed'; say(t.title .. ': ' .. t.failed); log('B last state: ' .. state(u)); u:destroy(); mark(t, 'removed', 'taken away so that the runway is free') end
            end
        elseif t.on and t.lived and not t.gone then t.gone = true; log(t.title .. ': aircraft no longer exists') end
    end
    if now - last >= EVERY then last = now
        for _, t in ipairs(TESTS) do local u = t.on and first(t.group); if u then log(string.format('t %.0f %s: %s', now, t.title, state(u))) end end
        local me = world.getPlayer(); if me and me:isExist() then log(string.format('t %.0f player: canopy outside 38=%.2f', now, me:getDrawArgumentValue(38) or -1)) end
    end
end
if not A.running then
    A.running = true
    for _, t in ipairs(TESTS) do t.seen = {} end
    world.addEventHandler({ onEvent = function(_, e) local ok, why = pcall(event, e); if not ok then log('event error: ' .. tostring(why)) end end })
    timer.scheduleFunction(function(_, now) local ok, why = pcall(step, _, now); if not ok then log('error: ' .. tostring(why)) end; return now + 0.5 end, nil, timer.getTime() + 1)
    for _, s in ipairs({ 300, 600, 900 }) do timer.scheduleFunction(function() A.result() end, nil, timer.getTime() + s) end
    missionCommands.addCommand('AI test: show the result', nil, A.result)
    say('Three computer-flown Me 163s will be tested: A attacks from the air, B takes off, C lands. Watch with F2. F10 Other shows the result.')
end
