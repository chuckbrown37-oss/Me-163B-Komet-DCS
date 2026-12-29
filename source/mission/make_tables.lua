-- Makes the mission table from my Test 4 mission. TEMPLATE, OUT and LIB are set by build_intercept.py.
local src = assert(io.open(LIB)):read('*a'); src = src:sub(1, src:find('\nlocal KEYS = ', 1, true))             -- load, save, point, group, me163, option
assert(loadstring(src .. '\nload_, save_, point_, group_, me163_, option_ = load, save, point, group, me163, option'))()
local H, FIELD, ALT = math.rad(82.77), { x = -83450.41796875, y = 834461.78125, id = 28 }, 155
local m = load_(TEMPLATE .. '/mission', 'mission')
local player = group_(1, 'Me 163B', 'Intercept', me163_(FIELD.x, FIELD.y, ALT, 0, H),
    { point_(FIELD.x, FIELD.y, ALT, 0, nil, { type = 'TakeOff', action = 'From Runway', airdromeId = FIELD.id, ETA_locked = true }) }, 124)
player.units[1].payload.pylons = { [1] = { CLSID = '{ME163_TRAIL_THIN}' }, [2] = { CLSID = '{ME163_TRAIL_FULL}' } }      -- the rocket's trail
player.units[1].payload.fuel = 2026; player.units[1].name = 'Me 163B'                    -- the script looks for this name
m.coalition.blue.country = { { id = 6, name = 'Germany', plane = { group = { player } } } }
m.coalition.red.country = { { id = 2, name = 'USA' } }                                                          -- the script adds the targets to it
for i = #m.coalitions.blue, 1, -1 do if m.coalitions.blue[i] == 2 then table.remove(m.coalitions.blue, i) end end; table.insert(m.coalitions.red, 2)
m.requiredModules = m.requiredModules or {}; m.requiredModules['WWII Armour and Technics'] = KIND ~= 'C-130' and 'WWII Armour and Technics' or nil
m.coalition.blue.bullseye = { x = -83557, y = 834215 }
m.map = { centerX = -81000, centerY = 850000, zoom = 100000 }
m.date = { Year = 2016, Month = 7, Day = 15 }; m.start_time = 61200
m.weather.season.temperature = 22; m.weather.clouds = { thickness = 200, density = 0, base = 2500, iprecptns = 0 }; m.weather.groundTurbulence = 0
for k, v in pairs({ atGround = 2, at2000 = 3, at8000 = 5 }) do m.weather.wind[k] = { speed = v, dir = 263 } end      -- dir is where the wind blows to: down the runway, a headwind for take-off
m.pictureFileNameB = { 'ResKey_ImageBriefing_8' }                                                                -- briefing picture
m.maxDictId = 8; m.currentKey = 40
m.trig = { actions = { [1] = 'a_do_script_file(getValueResourceByKey("ResKey_Action_6"));' }, conditions = { [1] = 'return(true)' }, custom = {}, customStartup = {}, events = {},
    flag = { [1] = true }, func = {}, funcStartup = { [1] = 'if mission.trig.conditions[1]() then mission.trig.actions[1]() end' } }
m.trigrules = { [1] = { actions = { [1] = { file = 'ResKey_Action_6', predicate = 'a_do_script_file' } }, comment = 'Intercept', eventlist = '', predicate = 'triggerStart', rules = {} } }
save_(OUT .. '/mission', 'mission', m)
save_(OUT .. '/mapResource', 'mapResource', { ResKey_Action_6 = 'Me163Intercept.lua', ResKey_ImageBriefing_8 = 'Me163_briefing.jpg' })
save_(OUT .. '/dictionary', 'dictionary', { DictKey_sortie_5 = KIND == 'C-130' and 'Me 163B: C-130 intercept' or 'Me 163B: B-17 intercept', DictKey_descriptionBlueTask_3 = '', DictKey_descriptionRedTask_2 = '', DictKey_descriptionNeutralsTask_4 = '',
    DictKey_descriptionText_1 = KIND == 'C-130' and [[
IN SHORT: take off on heading 265 and climb straight ahead at 500 km/h. The C-130s appear when you climb past 4,000 m above sea level, about two and a quarter minutes after you start to roll. Then look straight ahead and a little to the right: the message on the screen gives the direction, distance and height. If you level off below 4,000 m, they do not come.

Mozdok, 17:00 on a clear summer day. You are lined up on the runway, engine running, full propellant, guns loaded. You take off to the west, compass 265, with the sun ahead of you and a little to the left.

Six C-130 transports are coming through at about 6,000 m, on your take-off heading. They are timed from your own climb: take off, climb straight ahead, and when you level off they are about 4 km in front of you, a little to the right and 700 m below.

Short instructions appear as you fly. The radio menu (\\), under F10 Other, has "Repeat last instruction", "Where are the transports?", "Where is the field?", "Where do I land?" and "Send new transports".

This mission needs no other module or asset pack: the C-130 is part of DCS itself.

THE FLIGHT
1. Flaps down, canopy closed, full throttle. Open the throttle smoothly: slammed open, the engine usually cuts out.
2. At 260 km/h ease the stick back. Drop the dolly at 6 to 9 m (20 to 30 ft), not lower, or it bounces back up and hits you: push button on the left panel, or press G. Flaps up.
3. Stay straight, compass 265. Let the speed build to 500 km/h on the dial, then hold it with the nose, about 20 degrees up. At 650 km/h or more you run low before you reach them.
4. The climb to about 6,700 m takes a little under three minutes from full throttle. The C-130s appear as you pass 4,000 m.
5. Level off gently about 700 m above them. NEVER push the stick forward hard: negative g cuts the engine.
6. Dive on them from behind. You have a little over a minute of full power left, enough for two or three passes. Use the speed of each dive to climb again.
7. Propellant gone: glide home at about 350 km/h. The messages give the heading and distance.
8. Land on the skid to the east, heading 085, sun behind you, just past the first green smoke. Without green smoke, use the runway between the white smokes.

AIMING
Two MK 108, 30 mm, 60 rounds each: about 5 seconds of fire in all. Use bursts of half a second.
The shells cross the centre dot of the gunsight about 300 m ahead at 550 km/h. They are slow and drop fast: beyond 400 m, aim high. You close very quickly, so start firing at 300 m and break away below.
The transports hold their course and are unarmed. A C-130 is 40 m across, so it fills the ring of the gunsight at 400 m: wait until it is wider than the ring.

KEYS
Num + / Num -: throttle. Page Up / Page Down: throttle steps
Left Shift + F / Left Ctrl + F: flaps down / up
G: drops the dolly and raises the skid. Press again to lower the skid. Not on the ground before take-off
Right Shift + Home / End: engine start / stop. After it stops, the engine can only be lit again after 2 minutes
Right Ctrl + . and Right Ctrl + ; : trim
Left Ctrl + C: canopy. L: dial lights
Weapon Fire: your trigger button. C: choose the cannon

LIMITS
Full throttle uses all the propellant in about 4 minutes.
Stay below 900 km/h, and below Mach 0.82 up high. Use flaps only below 300 km/h.

LANDING
Skid down, flaps down. Touch down at about 260 km/h with a gentle sink, nose only slightly up, wings level.

Made by PaleRider37 Studios. Contact: see README
THIS MATERIAL IS NOT MADE OR SUPPORTED BY TFC.
]] or [[
IN SHORT: take off on heading 265 and climb straight ahead at 500 km/h. The B-17s appear when you climb past 4,000 m above sea level, about two and a quarter minutes after you start to roll. Then look straight ahead and a little to the right: the message on the screen gives the direction, distance and height. If you level off below 4,000 m, they do not come.

Mozdok, 17:00 on a clear summer day. You are lined up on the runway, engine running, full propellant, guns loaded. You take off to the west, compass 265, with the sun ahead of you and a little to the left.

Nine B-17s are coming through at about 6,000 m, on your take-off heading. They are timed from your own climb: take off, climb straight ahead, and when you level off they are about 4 km in front of you, a little to the right and 700 m below.

Short instructions appear as you fly. The radio menu (\\), under F10 Other, has "Repeat last instruction", "Where are the bombers?", "Where is the field?", "Where do I land?" and "Send new bombers".

This mission needs the WWII Assets Pack, which has the B-17.

THE FLIGHT
1. Flaps down, canopy closed, full throttle. Open the throttle smoothly: slammed open, the engine usually cuts out.
2. At 260 km/h ease the stick back. Drop the dolly at 6 to 9 m (20 to 30 ft), not lower, or it bounces back up and hits you: push button on the left panel, or press G. Flaps up.
3. Stay straight, compass 265. Let the speed build to 500 km/h on the dial, then hold it with the nose, about 20 degrees up. At 650 km/h or more you run low before you reach them.
4. The climb to about 6,700 m takes a little under three minutes from full throttle. The B-17s appear as you pass 4,000 m.
5. Level off gently about 700 m above them. NEVER push the stick forward hard: negative g cuts the engine.
6. Dive on them from behind. You have a little over a minute of full power left, enough for two or three passes. Use the speed of each dive to climb again.
7. Propellant gone: glide home at about 350 km/h. The messages give the heading and distance.
8. Land on the skid to the east, heading 085, sun behind you, just past the first green smoke. Without green smoke, use the runway between the white smokes.

AIMING
Two MK 108, 30 mm, 60 rounds each: about 5 seconds of fire in all. Use bursts of half a second.
The shells cross the centre dot of the gunsight about 300 m ahead at 550 km/h. They are slow and drop fast: beyond 400 m, aim high. You close very quickly, so start firing at 300 m and break away below.
The bombers hold their course and their gunners shoot back.

KEYS
Num + / Num -: throttle. Page Up / Page Down: throttle steps
Left Shift + F / Left Ctrl + F: flaps down / up
G: drops the dolly and raises the skid. Press again to lower the skid. Not on the ground before take-off
Right Shift + Home / End: engine start / stop. After it stops, the engine can only be lit again after 2 minutes
Right Ctrl + . and Right Ctrl + ; : trim
Left Ctrl + C: canopy. L: dial lights
Weapon Fire: your trigger button. C: choose the cannon

LIMITS
Full throttle uses all the propellant in about 4 minutes.
Stay below 900 km/h, and below Mach 0.82 up high. Use flaps only below 300 km/h.

LANDING
Skid down, flaps down. Touch down at about 260 km/h with a gentle sink, nose only slightly up, wings level.

Made by PaleRider37 Studios. Contact: see README
THIS MATERIAL IS NOT MADE OR SUPPORTED BY TFC.
]] })
