-- Intercept missions for the Me 163B: the targets are placed so that a straight climb ends just above and behind them.
-- Uses only DCS's normal mission scripting functions. build_intercept.py writes the block between the two TARGET lines for each mission.
-- TARGET
local TARGET = { type = 'B-17G', one = 'B-17', many = 'B-17s', word = 'bomber', count = 'Nine', livery = '91st BG, 324th BS Generic', speed = 92, task = 'Ground Attack', fuel = 5000, gun = 100, shoots = true,
    missing = 'This mission needs the WWII Assets Pack.', range = 300,
    box = { { 0, 0, 0 }, { 45, 50, 0 }, { 45, -50, 0 },  { 260, 220, 90 }, { 305, 270, 90 }, { 305, 170, 90 },  { 260, -220, -90 }, { 305, -170, -90 }, { 305, -270, -90 } } }
-- TARGET END
local BIG = TARGET.word:upper() .. 'S'
local PLAYER = 'Me 163B'
local FIELD = { x = -83488, y = 834206 }          -- middle of the Mozdok runway, on the line of its landing beacons (Beacons.lua)
local STEP, SHOW = 0.5, 25
local GRID_TO_COMPASS = 2                         -- at Mozdok the compass reads about 2 degrees more than the map grid

local unit, rest, last, started                   -- player, height of the aircraft's centre at rest, last text, time of the first look
local shown, peak, airborne, stopped, spare = {}, 0, nil, 0, {}
local strip, surveyed                             -- the grass landing strip, once the ground has been measured
local live = 0                                    -- the prompt whose numbers are being refreshed, or 0
local engine, ready, top, burn = true, false, nil, {}     -- engine running, pilot asked for the take-off step, height when the propellant ran out
local fired_at = 0                                -- when the last round left
local function now() return timer.getTime() end
local function ground(p) return land.getHeight({ x = p.x, y = p.z }) end
-- Hints off (Options > Special > Me 163B): the cockpit says so and a mission trigger raises flag 16320. Then only answers to the F10 menu
-- and a missing target come on the screen ('always'). 'Repeat last instruction' still knows the latest one.
local function hints_on() local v = trigger.misc.getUserFlag('16320'); return not (v == 1 or v == true) end
local function say(text, keep, always) if not keep then last = text end; if always or hints_on() then trigger.action.outText(text, SHOW, true) end end
local function arg(n) return unit:getDrawArgumentValue(n) or 0 end                     -- 3 skid, 5 dolly, 9 flaps, 38 canopy
-- the skid as the aircraft shows it: G only switches between up and down, so the landing message has to look first
local skid_was
local function skid_text()
    local now_at = arg(3); local lowering = skid_was and now_at > skid_was + 0.01; skid_was = now_at
    return (now_at > 0.9 or lowering) and 'Skid is DOWN: leave it.' or 'Skid is UP: press G once.'
end

local function look()
    local p, v = unit:getPoint(), unit:getVelocity()
    local s = { t = now() - started, p = p, v = v, vs = v.y, speed = math.sqrt(v.x ^ 2 + v.y ^ 2 + v.z ^ 2) * 3.6 }
    s.up = p.y - ground(p) - (rest or 0)                                          -- metres above the height at rest
    s.asl = p.y
    local w = atmosphere and atmosphere.getWind(p) or { x = 0, y = 0, z = 0 }
    s.air = math.sqrt((v.x - w.x) ^ 2 + (v.y - w.y) ^ 2 + (v.z - w.z) ^ 2) * 3.6     -- through the air
    s.ias = s.air * math.sqrt(math.max(0.05, (1 - 2.25577e-5 * math.min(p.y, 11000)) ^ 4.2559))      -- as the airspeed dial shows it
    s.mach = s.air / 3.6 / math.sqrt(401.9 * math.max(216.65, 295.15 - 0.0065 * p.y))
    s.fuel = unit:getFuel() or 1
    local dx, dy = FIELD.x - p.x, FIELD.y - p.z; s.home = math.sqrt(dx * dx + dy * dy)
    return s
end
local function compass(dx, dy) local d = math.floor(((math.deg(math.atan2(dy, dx)) + GRID_TO_COMPASS) % 360) / 5 + 0.5) * 5 % 360; return d == 0 and 360 or d end
local function way(p)
    local dx, dy = FIELD.x - p.x, FIELD.y - p.z
    return string.format('Field: compass %03d, %.0f km. Look for the black smoke.', compass(dx, dy), math.sqrt(dx * dx + dy * dy) / 1000)
end
local function where()
    if strip then return string.format('GRASS, %s of the runway, %d m long.\nHeading 085, sun behind you.\nTouch down just past the first GREEN smoke.', strip.side, strip.length) end
    return 'THE RUNWAY, between the two WHITE smokes.\nHeading 085, sun behind you.\nNo level grass was found, so no green smoke.'
end

-- the cannon: rounds left as DCS counts them, and hits as DCS reports them
local FULL_ROUNDS, rounds, hits, down, targets = 120, nil, 0, 0, {}
local function count()
    local ok, n = pcall(function() local n = 0; for _, a in ipairs(unit:getAmmo() or {}) do n = n + (a.count or 0) end; return n end)
    return ok and n or nil
end
local function fired() return fired_at > 0 and rounds and FULL_ROUNDS - rounds or 0 end      -- nothing claimed until a round is seen to leave
local function score() return string.format('%d rounds fired, %d hits, %d %ss down', fired(), hits, down, TARGET.word) end

---------------------------------------------------------------- the bombers
local USA, SPEED = 2, TARGET.speed                  -- country number in DCS; the B-17's 92 m/s is 330 km/h true, about 240 km/h on the dial at 6,000 m
local AHEAD, ASIDE, ABOVE = 4000, 500, 700          -- where the player should be when the climb ends: this far behind, beside and above
local PLAN_AT, BURN, KEEP = 4000, 8.33 / 2026, 400 / 2026      -- height for placing them; full-power use per second and what should be left, as parts of full tanks
local wave, names, height, failed = 0, {}, nil, nil
local track = {}                                    -- the last 15 seconds of the player's movement

-- Elements of three. Offsets in metres: back, right, up.
local BOX = TARGET.box
local function send(p, hx, hy, ahead, alt)           -- p: player, hx hy: unit vector of the course on the map
    for _, n in ipairs(names) do local b = Unit.getByName(n); if b and b:isExist() then b:destroy() end end
    wave = wave + 1; names, height = {}, alt
    local x0, y0, course = p.x + hx * ahead - hy * ASIDE, p.z + hy * ahead + hx * ASIDE, math.atan2(hy, hx)
    local function point(x, y, a, tasks) return { x = x, y = y, alt = a, alt_type = 'BARO', speed = SPEED, speed_locked = true, type = 'Turning Point', action = 'Turning Point', ETA = 0, ETA_locked = false, task = { id = 'ComboTask', params = { tasks = tasks or {} } } } end
    local function option(n, id, value) return { number = n, auto = false, enabled = true, id = 'WrappedAction', params = { action = { id = 'Option', params = { name = id, value = value } } } } end
    for g = 1, #BOX / 3 do
        local units = {}
        for k = 1, 3 do
            local n = (g - 1) * 3 + k; local o = BOX[n]; local name = string.format('%s %d-%d', TARGET.one, wave, n); names[n] = name
            units[k] = { type = TARGET.type, name = name, livery_id = TARGET.livery, skill = 'Average', x = x0 - hx * o[1] - hy * o[2], y = y0 - hy * o[1] + hx * o[2], alt = alt + o[3], alt_type = 'BARO',
                speed = SPEED, heading = course, psi = -course, onboard_num = string.format('0%d%d', wave % 10, n), payload = { pylons = {}, fuel = TARGET.fuel, flare = 0, chaff = 0, gun = TARGET.gun } }
        end
        local a, u = alt + BOX[g * 3 - 2][3], units[1]
        local group = { name = string.format('%s element %d-%d', TARGET.one, wave, g), task = TARGET.task, tasks = {}, start_time = 0, communication = true, frequency = 251, modulation = 0, uncontrolled = false, hidden = false, x = u.x, y = u.y, units = units,
            route = { points = { point(u.x, u.y, a, { option(1, 0, 2), option(2, 1, 0) }), point(u.x + hx * 150000, u.y + hy * 150000, a) } } }      -- gunners may fire; the pilots hold course
        local ok, made = pcall(coalition.addGroup, USA, Group.Category.AIRPLANE, group)
        if not ok or not made then failed = true; env.info('ME163 TARGET element ' .. g .. ' not created: ' .. tostring(made)) end
    end
    env.info(string.format('ME163 TARGET %s wave %d at %d m, %.0f m ahead, course %.0f', TARGET.type, wave, alt, ahead, math.deg(course)))
end
local function follow(s)                             -- climb over the last 15 seconds, ground speed over the last 5
    track[#track + 1] = { s.p.x, s.p.y, s.p.z, now() }; if #track > 31 then table.remove(track, 1) end
    if #track < 31 then return nil end
    local a, c, b = track[1], track[21], track[31]; local dt = b[4] - c[4]
    if dt <= 0 then return nil end
    local dx, dy = (b[1] - c[1]) / dt, (b[3] - c[3]) / dt; local v = math.sqrt(dx * dx + dy * dy)
    if v < 30 then return nil end
    return { v = v, vs = (b[2] - a[2]) / (b[4] - a[4]), hx = dx / v, hy = dy / v }
end
-- The climb gets faster with height. The factors come from climbs flown with the mod's own flight model at 450 to 650 km/h,
-- and from a real flight whose speed kept growing: they are the middle between the two.
local function plan(s, m)
    local rise = math.max(38, math.min(75, m.vs)) * 1.17
    local alt, time
    for a = 6000, 4000, -500 do                       -- lower if too little propellant would be left for two or three passes
        alt, time = a, math.max(0, a + ABOVE - s.asl) / rise
        if s.fuel - time * BURN >= KEEP then break end
    end
    send(s.p, m.hx, m.hy, m.v * 1.12 * time + AHEAD - SPEED * time, alt)
end
local function bomber(s)                              -- the nearest one, seen from the player
    local best, dist
    for _, n in ipairs(names) do
        local b = Unit.getByName(n)
        if b and b:isExist() then
            local q = b:getPoint(); local d = math.sqrt((q.x - s.p.x) ^ 2 + (q.z - s.p.z) ^ 2)
            if not dist or d < dist then best, dist = q, d end
        end
    end
    if not best then return nil end
    local turn = math.atan2(best.z - s.p.z, best.x - s.p.x) - math.atan2(s.v.z, s.v.x)
    local clock = math.floor(math.deg(turn) / 30 + 0.5) % 12; if clock == 0 then clock = 12 end
    local dh = best.y - s.asl
    return { dist = dist, dh = dh, clock = clock, text = string.format("%d o'clock, %.1f km, %s", clock, dist / 1000, math.abs(dh) < 100 and 'level with you' or string.format('%d m %s you', math.floor(math.abs(dh) / 100 + .5) * 100, dh > 0 and 'above' or 'below')) }
end
local function bombers(s) local b = bomber(s); return b and TARGET.many .. ': ' .. b.text .. '.' or failed and 'The ' .. TARGET.many .. ' did not appear.\n' .. TARGET.missing or wave == 0 and 'The ' .. TARGET.many .. ' come when you climb past 4,000 m.' or 'No ' .. TARGET.word .. 's left.' end

-- when() decides from the real speed, height, propellant and time. Each prompt comes once, and the order is kept.
-- live = seconds for which the numbers keep updating. No prompt waits for a step to be done: time or the flight itself moves on.
local PROMPTS = {
    { id = 1, when = function(s) return s.t > 5 end,                              -- time to look around
      text = '1. ' .. BIG .. ' REPORTED\n' .. TARGET.count .. ' ' .. TARGET.many .. ', about 6,000 m, on your take-off heading.\nTake off, climb straight ahead, and you will come out\nabove and behind them.\nTest the guns with a short burst if you like.' },
    { id = 2, when = function(s) return ready or s.t > 25 or fired() > 0 and now() - fired_at > 4 or s.speed > 15 end,
      text = function(s)
          return '2. TAKE-OFF, WHEN YOU ARE READY\n' .. (fired() > 0 and string.format('Guns work: %d rounds fired.\n', fired()) or '') .. (engine and '' or 'Engine: Right Shift + Home.\n')
              .. (arg(38) > 0.1 and 'Close the canopy.\n' or '') .. (arg(9) < 0.5 and 'Flaps down: Left Shift + F.\n' or '') .. 'Full throttle, smoothly: hold Num +.'
      end },
    { id = 3, when = function(s) return s.ias > 255 and s.up < 1.5 end, text = '3. 260 km/h\nEase the stick back.' },
    { id = 4, when = function(s) return s.up > 8 end,
      text = '4. AIRBORNE\nDolly: PUSH ITS BUTTON, top of the left panel.\nOnly if nothing happens: press G.\nLeft Ctrl + F: flaps up.\nStay straight: compass 265. Let the speed build.' },
    { id = 5, when = function(s) return s.up > 500 end,
      text = '5. CLIMB AT 500 km/h\nFull throttle, straight ahead.\nHold 500 on the dial with the nose, about 20 degrees up.\nNever push the stick forward hard: the engine cuts out.' },
    { id = 6, live = 25, when = function(s) return wave > 0 and s.asl > 4100 end,
      text = function(s) return string.format('6. ' .. BIG .. ' AHEAD\n%s\nKeep climbing to %d m, then level off gently.', bombers(s), math.floor((height + ABOVE) / 100 + .5) * 100) end },
    { id = 7, live = 20, when = function(s) local b = wave > 0 and bomber(s); return b and (s.asl > height + 350 or b.dist < 3500 and shown[6]) end,
      text = function(s) return '7. ATTACK\n' .. bombers(s) .. '\nThrottle back and dive on them from behind.\n' .. (TARGET.shoots and 'Their gunners shoot back.' or 'They are unarmed.') .. '\nFire at 300 m or less, half-second bursts.\nBreak away below, then use the speed to climb again.' end },
    { id = 8, live = 20, when = function(s) return shown[4] and (s.fuel < 0.01 or now() - shown[4] > 600) end,
      text = function(s)
          if s.fuel < 0.01 then
              top = top or math.floor(s.asl / 10 + .5) * 10
              return string.format('8. PROPELLANT GONE at about %d m\nNose down. Glide at about 350 km/h.\n', top) .. way(s.p)
          end
          return '8. GLIDE HOME\nEngine off: Right Shift + End.\nGlide at about 350 km/h.\n' .. way(s.p)
      end },
    { id = 9, live = 60, when = function(s) return peak > 1000 and s.up < 1200 and s.vs < 0 and (shown[8] or shown[5] and arg(3) > 0.5 and arg(5) < 0.5) end,
      text = function(s) return '9. LANDING\n' .. skid_text() .. (arg(9) < 0.5 and ' Flaps down: Left Shift + F.' or '') .. '\n' .. where() .. '\nApproach 200-220 km/h, touch gently at 180-190, wings level.\n' .. way(s.p) end },
    { id = 10, when = function() return airborne and stopped >= 3 end,
      text = function() return '10. STOPPED\n' .. score() .. '.\n' .. (top and string.format('Propellant ran out at about %d m.\n', top) or '') .. 'Restart: Left Shift + R.' end },
}

local function tick()
    if not (unit and unit:isExist()) then
        if started then say('The aircraft is lost.\n' .. score() .. '.\nRestart: Left Shift + R.'); return nil end
        unit = Unit.getByName(PLAYER)
        if not unit then return now() + STEP end
    end
    if not started then
        started = now(); local p = unit:getPoint(); rest = p.y - ground(p)
    end
    local s = look()
    local c = count()
    if c ~= rounds and not (c and rounds) then env.info('ME163 GUN loaded: ' .. tostring(c) .. ' rounds as DCS counts them') end
    if c then if rounds and c < rounds then fired_at = now(); env.info(string.format('ME163 GUN fired %d, left %d, speed %.0f km/h, height %.0f m', rounds - c, c, s.ias, s.up)) end; rounds = c end
    peak = math.max(peak, s.up)
    burn[#burn + 1] = s.fuel; if #burn > 7 then table.remove(burn, 1) end               -- the engine runs if the propellant went down in the last 3 seconds
    if #burn == 7 then engine = burn[1] - burn[7] > 0.0004 end
    -- Take-off with the flaps up. A mission can't read the throttle, but half throttle and more uses over 3.3 kg/s (idle 1.1, full 8.1).
    local flow = #burn > 2 and (burn[#burn - 2] - s.fuel) * 2026 / (2 * STEP) or 0
    if not airborne and s.up < 3 then
        if flow > 3.3 and arg(9) < 0.5 and not spare.flaps_up then
            spare.flaps_up = now(); live = 0; say('FLAPS UP: lower them before takeoff\nLeft Shift + F', true)
        elseif flow < 2 and s.speed < 15 then spare.flaps_up = nil end                         -- throttled back and standing: the next try gets its own warning
    end
    if s.up > 8 and not airborne then airborne = now() end
    stopped = airborne and s.speed < 4 and s.up < 3 and stopped + STEP or 0
    local m = follow(s)
    if airborne and wave == 0 and m and s.asl > PLAN_AT and m.vs > 15 then plan(s, m) end
    if failed and not spare.failed then spare.failed = true; say('THE ' .. TARGET.many .. ' DID NOT APPEAR\n' .. TARGET.missing, true, true); return now() + 8 end
    local pick
    for _, x in ipairs(PROMPTS) do if not shown[x.id] and x.when(s) then pick = x end end          -- the latest one that fits
    if pick and pick.id < 3 and spare.flaps_up and now() - spare.flaps_up < 5 then pick = nil end      -- leave the warning on the screen for a moment
    if pick then
        for _, x in ipairs(PROMPTS) do if x.id <= pick.id and not shown[x.id] then shown[x.id] = now() end end      -- older ones are out of date
        say(type(pick.text) == 'function' and pick.text(s) or pick.text)
        if pick.id == 9 then last = pick.text end
        live = pick.live and { m = pick, till = now() + pick.live } or 0
    -- still low two minutes after take-off: say once how to meet them. Not on the way to a landing: flaps down, or low, slow and not climbing.
    elseif airborne and wave == 0 and not spare.climb and now() - airborne > 120 and s.asl < 1500 and not shown[8] and not shown[9] and s.fuel > 0.3
        and arg(9) < 0.5 and not (s.up < 400 and s.ias < 350 and s.vs < 2) then
        spare.climb = true; live = 0; say('The ' .. TARGET.many .. ' come when you climb past 4,000 m. Heading 265.', true)
    -- levelled off between 1,500 m and the height where they come: flight 15 stopped at 3,054 m and never met them
    elseif airborne and wave == 0 and not spare.higher and now() - airborne > 45 and s.asl >= 1500 and s.asl <= PLAN_AT and s.vs < 15 and s.vs > -15 and not shown[8] and not shown[9] and s.fuel > 0.15 then
        spare.higher = true; live = 0; say(string.format('KEEP CLIMBING: you are at %d m.\nThe %s come when you climb past 4,000 m. Heading 265.', math.floor(s.asl / 100 + .5) * 100, TARGET.many), true)
    elseif airborne and s.ias > 900 and not spare.fast then
        spare.fast = true; live = 0; say('Over 900 km/h: throttle back and raise the nose gently.', true)
    elseif airborne and s.up > 8 and (spare.dolly or 0) < 2 and arg(5) > 0.5
        and now() - (spare.dolly_at or airborne) > (spare.dolly_at and 12 or s.vs < -1 and 1 or 8) then              -- 8 s after take-off or when sinking; once more 12 s later
        spare.dolly = (spare.dolly or 0) + 1; spare.dolly_at = now(); live = 0; say('The dolly is still on. Push its button on the left panel.\nNo luck? PRESS G. It pulls the nose down: hold the stick.', true)
    elseif s.up > 150 and s.ias > 400 and shown[4] and now() - shown[4] > 12 and not shown[8] and not spare.flaps and arg(9) > 0.5 then
        spare.flaps = true; live = 0; say('Flaps are still down. Raise them: Left Ctrl + F.', true)
    elseif shown[6] and not shown[8] and not spare.low and s.fuel < 0.12 and s.fuel > 0.02 then
        spare.low = true; live = 0; say(string.format('PROPELLANT LOW: about %d seconds of full power.\nOne more pass, then home.\n', math.floor(s.fuel / BURN / 5) * 5) .. way(s.p))
    elseif shown[5] and not shown[9] and not spare.far and s.fuel < 0.3 and s.home > 8 * (s.asl - 700) then            -- the glide is about 11 to 1 at 350 km/h
        spare.far = true; live = 0; say('TURN HOME NOW\nMuch farther and you cannot glide back.\n' .. way(s.p))
    elseif s.mach > 0.82 and not spare.mach then
        spare.mach = true; live = 0; say('Mach ' .. string.format('%.2f', s.mach) .. ': too fast for this height. Raise the nose gently.', true)
    elseif live ~= 0 then
        if now() < live.till then say(live.m.text(s)); if live.m.id == 9 then last = live.m.text end else live = 0 end
    end
    if shown[10] then return nil end
    return now() + STEP
end

-- things to see from the air. Coloured smoke lasts five minutes, so it is lit again.
local function at(o, dx, dy) local x, y = o.x + dx, o.y + dy; return { x = x, y = land.getHeight({ x = x, y = y }), z = y } end
local ALONG = { x = math.cos(math.rad(82.77)), y = math.sin(math.rad(82.77)) }                     -- runway direction on the map
local RIGHT = { x = -ALONG.y, y = ALONG.x }                                                        -- south side of the runway
local function on(along, right) return at(FIELD, ALONG.x * along + RIGHT.x * right, ALONG.y * along + RIGHT.y * right) end

-- Finds level, clear grass beside the runway, 30 m wide. The ground is measured in DCS, because it cannot be read outside it.
-- The limits come from the slides of flights 4 and 5. Flight 5 was smooth on slopes up to 0.0146 and bumps up to 0.0144.
-- Flight 4 hit bumps up to 0.033 and the belly struck the ground, so the bumps must stay near those of flight 5.
local GRID, SIDE = 25, 15                                          -- metres between measured points, along and across
local LENGTHS = { 1500, 1300 }                                     -- the slides took 910 and 1,200 m
local LIMIT = { slope = 0.0150, kink = 0.0145, cross = 0.045 }     -- steepest 50 m, biggest change between two 50 m pieces, sideways tilt
local points = {}                                                  -- measured points, used again by neighbouring strips
local function point(i, k)
    local key = i * 1000 + k; local c = points[key]
    if c == nil then
        local p = on(i * GRID, k * SIDE)
        c = land.getSurfaceType({ x = p.x, y = p.z }) == land.SurfaceType.LAND and p.y or false; points[key] = c
    end
    return c
end
local function measure(i0, k0, length)
    local h, r = {}, { from = i0 * GRID, right = k0 * SIDE, length = length, side = k0 > 0 and 'south' or 'north', slope = 0, kink = 0, cross = 0 }
    for i = 0, length / GRID do
        local row = {}
        for k = -1, 1 do row[k] = point(i0 + i, k0 + k); if not row[k] then return nil end end
        h[i] = row; r.cross = math.max(r.cross, math.abs(row[1] - row[-1]) / (2 * SIDE))
        for k = -1, 1 do
            if i >= 2 then r.slope = math.max(r.slope, math.abs(h[i][k] - h[i - 2][k]) / (2 * GRID)) end
            if i >= 4 then r.kink = math.max(r.kink, math.abs(h[i][k] - 2 * h[i - 2][k] + h[i - 4][k]) / (2 * GRID)) end
        end
    end
    r.score = r.slope / LIMIT.slope + r.kink / LIMIT.kink + r.cross / LIMIT.cross
    r.level = r.slope <= LIMIT.slope and r.kink <= LIMIT.kink and r.cross <= LIMIT.cross
    return r
end
local function objects(r)                                                                         -- trees, buildings, lamps, parked units
    local n = 0
    for a = 0, r.length, 30 do
        local ball = { id = world.VolumeType.SPHERE, params = { point = on(r.from + a, r.right), radius = 30 } }
        for _, kind in ipairs({ Object.Category.SCENERY, Object.Category.STATIC, Object.Category.UNIT }) do world.searchObjects(kind, ball, function() n = n + 1; return true end) end
    end
    return n
end
local function note(r, what) env.info(string.format('ME163 STRIP %s: length %d from %d right %d slope %.4f kink %.4f cross %.4f', what, r.length, r.from, r.right, r.slope, r.kink, r.cross)) end
local function survey()
    local all, level = 0, 0
    for _, length in ipairs(LENGTHS) do for _, side in ipairs({ -1, 1 }) do                        -- north first: both landings so far were there
        local good, row, best = {}, {}, nil
        for k = 3, 24 do for i = -66, 66 - length / GRID, 3 do                                     -- 45 to 360 m from the middle of the runway
            local r = measure(i, k * side, length)
            if r then
                all = all + 1; if r.level then good[#good + 1] = r end
                if not row[k] or r.score < row[k].score then row[k] = r end
            end
        end end
        for k = 3, 24 do if row[k] then note(row[k], 'best of row'); if not best or row[k].score < best.score then best = row[k] end end end
        level = level + #good; table.sort(good, function(a, b) return a.score < b.score end)
        for n = 1, math.min(#good, 40) do
            local r = good[n]; local found = objects(r)
            if found == 0 then strip = r; note(r, 'chosen'); break elseif n <= 5 then note(r, found .. ' objects on it') end
        end
        if strip then break end
    end if strip then break end end
    points = {}
    env.info(string.format('ME163 STRIP measured %d, level %d, %s', all, level, strip and 'grass ' .. strip.side or 'no strip, using the runway'))
end

-- Writes the ground under the skid to dcs.log during a landing, to compare with the survey.
local slides = 0
local function slide()
    if unit and unit:isExist() and airborne and peak > 100 and slides < 80 then
        local p, v = unit:getPoint(), unit:getVelocity(); local g = ground(p)
        local speed = math.sqrt(v.x ^ 2 + v.z ^ 2)
        if p.y - g < 1.6 and speed > 1 then
            slides = slides + 1; local dx, dy = p.x - FIELD.x, p.z - FIELD.y
            env.info(string.format('ME163 SLIDE along %.0f right %.0f ground %.2f speed %.0f surface %d', dx * ALONG.x + dy * ALONG.y, dx * RIGHT.x + dy * RIGHT.y, g, speed * 3.6, land.getSurfaceType({ x = p.x, y = p.z })))
        end
    end
    return now() + 0.5
end

local function smoke()
    if not surveyed then
        surveyed = true
        local ok, err = pcall(survey); if not ok then strip = nil; env.info('ME163 STRIP failed: ' .. tostring(err)) end
        if strip then trigger.action.markToAll(1635, 'Landing strip on the grass, green smoke at both ends', on(strip.from + strip.length / 2, strip.right), true) end
    end
    for _, a in ipairs({ -1650, 1650 }) do trigger.action.smoke(on(a, 70), trigger.smokeColor.White) end          -- 70 m south of the middle, at each runway end
    if strip then                                                                                 -- beside the strip, on the side away from the runway
        local r = strip.right + (strip.right > 0 and 45 or -45)
        for _, a in ipairs({ 0, strip.length }) do trigger.action.smoke(on(strip.from + a, r), trigger.smokeColor.Green) end
    end
    return now() + 300
end
trigger.action.effectSmokeBig(at(FIELD, 900, 0), 7, 0.8, 'Me163 field smoke')                      -- black column north of the runway

trigger.action.markToAll(1631, 'Mozdok: take-off. White smoke at both runway ends', at(FIELD, 0, 0), true)
trigger.action.markToAll(1632, 'Black smoke, 900 m north of the runway', at(FIELD, 900, 0), true)
trigger.action.markToAll(1633, TARGET.many .. ': about here when your climb ends', at(FIELD, -ALONG.x * 23000, -ALONG.y * 23000), true)      -- west: take-off is towards 265

local function flying() return unit and unit:isExist() and started end
missionCommands.addCommand('Repeat last instruction', nil, function()
    if type(last) == 'function' then if unit and unit:isExist() then say(last(look()), true, true) end else say(last or 'No instruction yet.', not last, true) end
end)
missionCommands.addCommand('Ready for take-off', nil, function() ready = true end)
missionCommands.addCommand('Where are the ' .. TARGET.word .. 's?', nil, function() if flying() then say(bombers(look()), true, true) end end)
missionCommands.addCommand('Where is the field?', nil, function() if flying() then say(way(unit:getPoint()), true, true) end end)
missionCommands.addCommand('Where do I land?', nil, function() say(where(), true, true) end)
missionCommands.addCommand('Guns: rounds and hits', nil, function() if flying() then say(score() .. '\n' .. (rounds and rounds .. ' rounds on board' or 'DCS reports no ammunition'), true, true) end end)
missionCommands.addCommand('Send new ' .. TARGET.word .. 's', nil, function()                     -- 8 km ahead and a little lower, whatever happened before
    if not (flying() and airborne) then say('First take off.', true, true); return end
    local s = look(); local v = math.sqrt(s.v.x ^ 2 + s.v.z ^ 2); if v < 30 then return end
    local alt = math.max(ground(s.p) + 1500, math.min(7500, math.floor((s.asl - 500) / 100) * 100))
    send(s.p, s.v.x / v, s.v.z / v, 8000, alt); say('NEW ' .. BIG .. '\n' .. bombers(s), true, true)
end)

timer.scheduleFunction(smoke, nil, now() + 1)
timer.scheduleFunction(tick, nil, now() + 1)
timer.scheduleFunction(slide, nil, now() + 1)

-- the blast when the propellant explodes. The flight model decides and shows it with draw argument 245; this only adds DCS's explosion, once.
-- The argument must first be seen at zero in this flight, so a value left over from before cannot set it off.
local blast = 'wait'
local function boom()
    if blast == 'done' then return nil end
    if unit and unit:isExist() then
        local ok, v = pcall(function() return unit:getDrawArgumentValue(245) or 0 end); v = ok and v or 0
        if v < 0.1 and started and now() - started > 3 then blast = 'armed'
        elseif v > 0.5 and blast == 'armed' then
            blast = 'done'; local p, power = unit:getPoint(), 100 + 300 * math.max(0, math.min(1, unit:getFuel() or 0))
            env.info(string.format('ME163 BLAST power %.0f, height %.0f m', power, p.y - ground(p))); trigger.action.explosion(p, power); return nil
        end
    end
    return now() + 0.1
end
timer.scheduleFunction(boom, nil, now() + 1)

-- hits and kills, as DCS reports them
local watch = {}
function watch:onEvent(e)
    local ok, err = pcall(function()
        if not (e and unit) then return end
        local mine = e.initiator and e.initiator.getName and e.initiator:getName() == PLAYER
        local name = e.target and e.target.getName and e.target:getName() or '?'
        if e.id == world.event.S_EVENT_HIT and mine then hits = hits + 1; env.info('ME163 GUN hit ' .. name)
        elseif e.id == world.event.S_EVENT_DEAD or e.id == world.event.S_EVENT_CRASH then
            local dead = e.initiator and e.initiator.getName and e.initiator:getName()
            if dead and not targets[dead] and dead:sub(1, #TARGET.one + 1) == TARGET.one .. ' ' and dead:sub(#TARGET.one + 2):find('^%d') then
                targets[dead] = true; down = down + 1; env.info('ME163 GUN destroyed ' .. dead); live = 0; say((down == 1 and TARGET.word:upper() .. ' DOWN' or down .. ' ' .. BIG .. ' DOWN') .. '\n' .. score() .. '.', true)
            end
        end
    end)
    if not ok then env.info('ME163 GUN event problem: ' .. tostring(err)) end
end
world.addEventHandler(watch)
