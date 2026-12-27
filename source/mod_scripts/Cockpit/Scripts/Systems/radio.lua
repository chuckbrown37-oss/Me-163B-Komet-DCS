-- FuG 16 as a simple radio: always powered, tuned by the mission or by DCS's easy communication.
-- 38.5 to 42.3 MHz is the usual range given for the FuG 16; not checked for the set in the Komet. The receiver's figures are those of DCS's own example, not of the FuG 16.
dofile(LockOn_Options.common_script_path .. 'Radio.lua')
dofile(LockOn_Options.common_script_path .. 'mission_prepare.lua')
local dev = GetSelf()
device_timer_dt = 0.2

innerNoise         = getInnerNoise(2.5E-6, 10.0)
frequency_accuracy = 500.0
band_width         = 12E3
power              = 10.0
goniometer = { isLagElement = true, T1 = 0.3, bias = { { valmin = math.rad(0), valmax = math.rad(360), bias = math.rad(1) } } }
agr = { input_signal_deviation = rangeUtoDb(4E-6, 0.5), output_signal_deviation = 5 - (-4), input_signal_linear_zone = 10.0, regulation_time = 0.25 }
GUI = { range = { min = 38.5E6, max = 42.3E6, step = 25E3 }, displayName = 'FuG 16', AM = true, FM = false }

local function note(text) if log and log.write then log.write('ME163 RADIO', log.INFO, text) end end
function post_initialize()
    local good, why = pcall(function()
        local set = 40.0
        if get_aircraft_mission_data then
            local ok, mhz = pcall(get_aircraft_mission_data, 'frequency')
            if ok and tonumber(mhz) and tonumber(mhz) >= 38.5 and tonumber(mhz) <= 42.3 then set = tonumber(mhz) end
        end
        dev:set_frequency(set * 1E6); dev:set_modulation(MODULATION_AM or 0)
        note(string.format('radio ready, %.3f MHz', set))
    end)
    if not good then note('radio: ' .. tostring(why)) end
end

need_to_be_closed = false
