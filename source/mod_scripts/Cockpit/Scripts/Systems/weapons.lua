-- Cannon: DCS's weapon system for this cockpit. The trigger command itself still goes straight from the controls to DCS.
-- This device looks at the trigger and at the rounds that leave (both measured by Me163FM.dll). If the trigger is held
-- and nothing leaves, it helps in two steps and writes to dcs.log which step made the guns fire: look for "ME163 GUNS".
local FIRE, STOP, CANNON = 84, 85, 113          -- iCommandPlaneFire, iCommandPlaneFireOff, iCommandPlaneModeCannon
local STEP = 0.05
make_default_activity(STEP)

local trigger = get_param_handle('ME163_TRIGGER')
local fired   = get_param_handle('ME163_GUN_ROUNDS')
local held, start, stage, helped, said, chosen = 0, 0, 0, false, false, false
local NAMES = { [0] = 'by the trigger alone', 'after the fire command was passed on from the cockpit', 'after choosing the cannon' }

local function note(text) if log and log.write then log.write('ME163 GUNS', log.INFO, text) end end

-- The rocket's trail: two smoke stores at the nozzle (see Me-163B.lua). "Launching" a smoke store switches it on or off.
-- Station 0 is thin and stays on while the rocket burns; station 1 adds the dense trail at high thrust.
local SMOKE = 50                                 -- wsType_Smoke_Cont
local chamber = get_param_handle('ME163_CHAMBER_PRESSURE')
local self = GetSelf()
local trail = { [0] = { on = 0.04, off = 0.02 }, [1] = { on = 0.55, off = 0.45 } }
for _, t in pairs(trail) do t.lit, t.wait = false, 0 end

local function smoke()
    local p = chamber:get()
    for i, t in pairs(trail) do
        t.wait = math.max(0, t.wait - STEP)
        local want = t.lit
        if p > t.on then want = true elseif p < t.off then want = false end
        if want ~= t.lit and t.wait == 0 then
            local s = self:get_station_info(i)
            local ours = s and (s.count or 0) > 0 and s.weapon and s.weapon.level3 == SMOKE
            if ours then self:launch_station(i) end
            if log and log.write and not t.told then
                t.told = true
                log.write('ME163 TRAIL', log.INFO, 'station ' .. i .. (ours and ' switched on' or ' has no smoke store') .. string.format(', chamber %.2f', p))
            end
            t.lit, t.wait = want, 0.3
        end
    end
end

-- For dcs.log: which type number DCS gave each trail store. The number shows whether another object could share it.
local function tell_stores()
    for i = 0, 1 do
        local s = self:get_station_info(i); local w = s and s.weapon
        if log and log.write then
            log.write('ME163 TRAIL', log.INFO, 'store ' .. i .. (w and string.format(': type %s.%s.%s.%s, id %s, count %s', tostring(w.level1), tostring(w.level2), tostring(w.level3), tostring(w.level4), tostring(s.CLSID), tostring(s.count)) or ': empty'))
        end
    end
end

function post_initialize()
    note('weapon system ready')
end

local age = 0
function update()
    if age < 2 then age = age + STEP; if age >= 2 then tell_stores() end end      -- once, two seconds after the start
    smoke()
    local count = fired:get()
    if trigger:get() > 0.5 then
        if held == 0 then start, stage, said = count, 0, false; note('trigger pressed, rounds fired so far ' .. count) end
        held = held + STEP
        if count > start then
            if not said then said = true; note('firing ' .. NAMES[stage]) end
        elseif stage == 0 and held > 0.4 then
            stage, helped = 1, true
            note('no round after 0.4 s: passing the fire command on')
            dispatch_action(nil, FIRE)
        elseif stage == 1 and held > 0.9 and count == 0 and not chosen then
            stage, chosen = 2, true                                  -- once a flight only: the command may switch back and forth
            note('still no round after 0.9 s: choosing the cannon')
            dispatch_action(nil, STOP); dispatch_action(nil, CANNON); dispatch_action(nil, FIRE)
        end
    elseif held > 0 then
        note(string.format('trigger released after %.1f s, %d rounds left the guns', held, count - start))
        if helped then dispatch_action(nil, STOP) end
        held, helped = 0, false
    end
end

need_to_be_closed = false
