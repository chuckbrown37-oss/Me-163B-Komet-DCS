-- The aircraft's 24 V system: battery, main switch and bus. Cart and windmill follow in later stages (electric_config.lua).
-- Its voltage feeds the skid and dolly lamps (gauges.lua) and the speed warning (sound.lua). DCS's own power stays on, so guns and radio work as before.
-- Main cut-off switch (Netzausschalter): one press takes battery and generator off the network. That a second press puts them back is our choice: the manual does not say how.
-- Results: ME163C_BUS_V, ME163C_BATT_SOC, ME163C_BATT_SWITCH, ME163C_GEN_A, ME163C_CART_ON.
dofile(LockOn_Options.script_path .. 'click_commands.lua')
dofile(LockOn_Options.script_path .. 'Systems/electric_config.lua')
dofile(LockOn_Options.script_path .. 'Systems/electric_system.lua')
local C, E = electric_config, electric_system
local STEP = 0.02
make_default_activity(STEP)

local dev, sensors = GetSelf(), get_base_data()
local out = {}
for _, n in ipairs({ 'BUS_V', 'BATT_SOC', 'BATT_SWITCH', 'GEN_A', 'CART_ON', 'CUTOFF' }) do out[n] = get_param_handle('ME163C_' .. n) end
local cart = get_param_handle('ME163C_GROUND_POWER')           -- set by groundcrew.lua
for _, c in pairs(power_commands) do dev:listen_command(c) end

-- Engine off on the ground: battery off. Every other start: on. The battery is always full at the start.
local begin = LockOn_Options.init_conditions and LockOn_Options.init_conditions.birth_place
local s = { soc = 1, battery = begin ~= 'GROUND_COLD', cart = false, gen = 0 }
local relay, bus, amps, readout, line = false, 0, 0, 0, 0
local button = s.battery and 0 or 1                        -- the button stays in while the network is off, so that its state can be seen (our choice)

local function note(text) if log and log.write then log.write('ME163 POWER', log.INFO, text) end end
local function state()
    return string.format('battery switch %s, bus %.1f V, charge %.1f %%, battery %+.1f A', s.battery and 'ON' or 'OFF', bus, 100 * s.soc, -amps)
end
local function publish()
    out.BUS_V:set(bus); out.BATT_SOC:set(s.soc); out.BATT_SWITCH:set(s.battery and 1 or 0); out.GEN_A:set(s.gen); out.CART_ON:set(s.cart and 1 or 0)
end
local function work_out(dt)
    local v = sensors.getIndicatedAirSpeed() * 3.6             -- DCS gives m/s
    s.cart = C.CART and cart:get() > 0.5
    relay  = C.WINDMILL and E.relay(relay, v)
    s.gen  = s.battery and E.generator_amps(relay, v) or 0     -- the main switch takes both off
    local load = E.continuous_load()
    amps  = E.battery_amps(s, load)
    s.soc = E.charge(s, amps, dt)
    bus   = E.bus_voltage(s, load)
    publish()
end

function SetCommand(command, value)
    if value < 0.5 then return end
    local was = s.battery
    if command == power_commands.BATTERY then s.battery = not s.battery
    elseif command == power_commands.BATTERY_ON then s.battery = true
    elseif command == power_commands.BATTERY_OFF then s.battery = false else return end
    if s.battery ~= was then work_out(0); note(state()); readout = 0 end      -- shown at once
end
function post_initialize()
    dev:DC_Battery_on(true)
    dev:AC_Generator_1_on(true)
    work_out(0); out.CUTOFF:set(button); note('start: ' .. state())
end
function update()
    work_out(STEP)
    button = math.max(0, math.min(1, button + (s.battery and -STEP or STEP) / 0.1))
    out.CUTOFF:set(button)
    readout, line = readout - STEP, line + STEP
    if C.DEBUG and readout <= 0 then
        readout = C.READOUT
        if print_message_to_user then print_message_to_user('TEST  ' .. state(), C.READOUT) end
    end
    if line >= 30 then line = 0; note(state()) end
end

need_to_be_closed = false
