-- The sums of the 24 V system, without anything of DCS, so that they can be tested outside the game.
-- soc = battery charge 0 to 1, v = indicated airspeed in km/h, load = amps of everything that is switched on.
local C = electric_config
electric_system = {}
local E = electric_system

function E.battery_voltage(soc)
    if soc >= C.KNEE then return C.OCV_LOW + C.OCV_SLOPE * soc end
    return (C.OCV_LOW + C.OCV_SLOPE * C.KNEE) * soc / C.KNEE
end
-- closed = the cut-out relay as it stands now. Returns the new state.
function E.relay(closed, v) return v >= (closed and C.GEN_OFF or C.GEN_ON) end
function E.generator_amps(closed, v)
    if not closed then return 0 end
    local share = C.GEN_FIRST + (1 - C.GEN_FIRST) * (v - C.GEN_ON) / (C.GEN_FULL - C.GEN_ON)
    return C.GEN_MAX * math.max(0, math.min(1, share))
end
-- s = { soc, battery = switch on, cart = plugged in, gen = generator amps }
function E.bus_voltage(s, load)
    if s.cart then return C.CART_V end
    if s.gen > 0 and s.gen >= load then return C.GEN_V end
    if s.battery and s.soc > 0 then return math.max(0, E.battery_voltage(s.soc) - C.RESISTANCE * (load - s.gen)) end
    if s.gen > 0 then return C.GEN_V * s.gen / load end
    return 0
end
-- plus = the battery drains, minus = it charges
function E.battery_amps(s, load)
    if not s.battery then return 0 end
    local room = (1 - s.soc) * C.CHARGE_TAPER
    if s.cart then return -math.min(C.CHARGE_CART, room) end
    if s.gen >= load then return -math.min(s.gen - load, C.CHARGE_GEN, room) end
    if s.soc <= 0 then return 0 end
    return load - s.gen
end
function E.charge(s, amps, dt) return math.max(0, math.min(1, s.soc - amps * dt / (C.BATTERY_AH * 3600))) end
function E.continuous_load()
    local sum = 0
    for _, amps in pairs(C.LOADS) do sum = sum + amps end
    return sum
end
