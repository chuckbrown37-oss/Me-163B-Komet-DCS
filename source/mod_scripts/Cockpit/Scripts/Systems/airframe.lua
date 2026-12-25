-- Spins the nose generator propeller. The airstream drives it, not the engine: dead still when parked, engine running or not.
-- It starts at about 70 km/h true airspeed, then levels off because the real one governs itself (start speed and look are a guess).
-- Shown at no more than 6 turns a second, so the two blades never seem to turn backward at low frame rates. Looks only. Everything else that moves is set by Me163FM.dll.
local STEP = 0.02
make_default_activity(STEP)

local PROPELLER_ARG = 407                     -- argument 0..1 = one turn
local sensors = get_base_data()
local turn, rate = 0, 0
local START, FULL = 19.4, 6                   -- m/s, turns per second

function post_initialize()
end

function update()
    local over = math.max(0, sensors.getTrueAirSpeed() - START)
    local target = FULL * (1 - math.exp(-over / 25))
    rate = rate + (target - rate) * STEP / (target > rate and 0.8 or 2.0)
    if target == 0 and rate < 0.03 then rate = 0 end
    turn = (turn - rate * STEP) % 1             -- clockwise seen from in front, as the blades are shaped
    set_aircraft_draw_argument_value(PROPELLER_ARG, turn)
end

need_to_be_closed = false
