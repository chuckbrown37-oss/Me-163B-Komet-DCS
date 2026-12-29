-- Walter HWK 109-509A as the pilot hears it. A historically informed reconstruction, not a recording of the real motor.
-- Reads the ME163_* values of Me163FM.dll and never writes them, so the flight model is not affected.
-- Only sound functions seen in working DCS mods are used: create_sound_host, create_sound, play_once, play_continue, stop, is_playing, update.
-- Wind is not touched here: DCS's own airflow sound carries on during the glide.
local STEP = 0.02
make_default_activity(STEP)

local PREFIX = 'Aircrafts/Me-163B/me163_cpt_'
local OFF, STARTING, RUNNING = 0, 1, 2             -- EngineState in me163_core.h; 3 = cut out
local MASTER = 0.94                                -- overall level of this package in the cockpit: the loudest mix stays just below full scale
local CANOPY_OPEN = 0.5                            -- this much louder with the canopy fully open (estimate)

local state_h, chamber_h = get_param_handle('ME163_ENGINE_STATE'), get_param_handle('ME163_CHAMBER_PRESSURE')
local turbine_h, canopy_h = get_param_handle('ME163_TURBINE_RPM'), get_param_handle('ME163_CANOPY')
local t_stoff, c_stoff = get_param_handle('ME163_TSTOFF_KG'), get_param_handle('ME163_CSTOFF_KG')

-- Speed warning: from 850 km/h indicated or Mach 0.80 until it is below 835 km/h and Mach 0.785 again. High up the Mach number comes first:
-- the nose drops by itself past Mach 0.84 (Me163FM.dll). The manual gives the 850 km/h, but not what the warning is like:
-- that it is a horn, and how it sounds, is a guess. It needs power (Systems/electric.lua).
local WARN_ON, WARN_OFF, WARN_VOLTS, WARN_GAIN = 850, 835, 18, 0.5
local MACH_ON, MACH_OFF = 0.80, 0.785
local ROOM = 0.80                                  -- the rocket this much quieter while the warning sounds, or the two together would clip
local bus_h = get_param_handle('ME163C_BUS_V')
local air = get_base_data and get_base_data()
local fast, warned = false, false

local snd = {}
local last_state, last_chamber, shut_level = nil, 0, 0

local function clamp(x, a, b) return math.max(a, math.min(b, x)) end
local function ramp(x, a, b) local t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) end

local function loop(name, gain, pitch)
    local s = snd[name]
    if not s then return end
    if gain < 0.005 then
        if s:is_playing() then s:stop() end
        return
    end
    s:update(pitch, gain, nil)
    if not s:is_playing() then s:play_continue() end
end

local function warning()
    local v = air and air.getIndicatedAirSpeed and air.getIndicatedAirSpeed() * 3.6 or 0
    local m = air and air.getMachNumber and air.getMachNumber() or 0
    if fast then fast = v >= WARN_OFF or m >= MACH_OFF else fast = v >= WARN_ON or m >= MACH_ON end
    warned = fast and bus_h:get() > WARN_VOLTS
    loop('speedhorn', warned and WARN_GAIN or 0, 1)
end

local function once(name, gain)
    local s = snd[name]
    if not s then return end
    if s:is_playing() then s:stop() end
    s:update(1, gain, nil)
    s:play_once()
end

local function cut(name)
    if snd[name] and snd[name]:is_playing() then snd[name]:stop() end
end

-- Three roars, blended so that the summed power stays even between two neighbours. Same curve as the outside sound.
local function blend(c)
    if c < 0.02 then return 0, 0, 0 end
    local level = 0.45 + 0.55 * c ^ 0.7
    if c < 0.5 then
        local a = ramp(c, 0.07, 0.5) * math.pi / 2
        return level * math.cos(a), level * math.sin(a), 0
    end
    local a = ramp(c, 0.5, 1) * math.pi / 2
    return 0, level * math.cos(a), level * math.sin(a)
end

function post_initialize()
    if not create_sound_host then return end                          -- no sound functions: stay silent, the cockpit loads all the same
    local host = create_sound_host('COCKPIT', '2D', 0, 0, 0)          -- DCS's "In Cockpit" volume slider
    if not host then return end
    for _, n in ipairs({ 'low', 'medium', 'full', 'turbopump', 'vibration', 'prestart', 'ignition', 'shutdown', 'hiss', 'speedhorn' }) do
        snd[n] = host:create_sound(PREFIX .. n)
    end
    if log and log.write then log.write('ME163 SOUND', log.INFO, 'Walter cockpit sounds ready') end
end

function SetCommand() end

function update()
    warning()
    -- Until the flight model has written its first values everything reads 0: wait, so a running start makes no false start-up sounds.
    if last_state == nil and t_stoff:get() + c_stoff:get() + turbine_h:get() <= 0 then return end
    local state = math.floor(state_h:get() + 0.5)
    local chamber, turbine = clamp(chamber_h:get(), 0, 1), clamp(turbine_h:get() / 100, 0, 1)
    local level = (warned and ROOM or 1) * MASTER * (1 + CANOPY_OPEN * clamp(canopy_h:get(), 0, 1) * (1 - chamber) ^ 2)      -- less boost with thrust: at full thrust the mix is already as loud as it can be

    if last_state ~= nil and state ~= last_state then
        if state == STARTING then
            cut('shutdown'); cut('hiss')
            once('prestart', level)
        elseif state == RUNNING then
            cut('prestart'); cut('shutdown'); cut('hiss')
            once('ignition', MASTER * (0.9 - 0.15 * clamp(canopy_h:get(), 0, 1)))      -- it plays on top of the roar
        elseif last_state == RUNNING then                             -- stop button, empty tanks, negative g or damage
            cut('ignition')
            shut_level = 0.45 + 0.55 * last_chamber
            once('shutdown', level * shut_level)
            once('hiss', level)
        elseif last_state == STARTING then
            cut('prestart')                                           -- start given up
        end
    end
    last_state = state
    if state == RUNNING then last_chamber = chamber end

    -- The flight model lets the pressure die away within half a second, so the roar ends with the thrust.
    local low, medium, full = blend(chamber)
    loop('low', level * low, 1)
    loop('medium', level * medium, 1)
    loop('full', level * full, 1)
    loop('vibration', level * ramp(chamber, 0.02, 0.9), 1)
    -- Turbine speed: 0 to 0.55 before ignition, up to 1 at full thrust.
    loop('turbopump', level * ramp(turbine, 0.02, 0.35) * (0.6 + 0.4 * chamber), 0.35 + 0.65 * math.min(1, turbine / 0.55 * 0.8 + 0.2 * chamber))
end

need_to_be_closed = false
