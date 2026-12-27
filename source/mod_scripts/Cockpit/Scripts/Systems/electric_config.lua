-- Every number of the aircraft's 24 V system. Amps and voltage limits are design guesses, not history.
electric_config = {
    -- Stages of the build. false = not built in yet, the flight behaves as before.
    CART      = false,            -- stage 2: ground cart
    WINDMILL  = false,            -- stage 4: nose generator
    DEBUG     = false,            -- true: voltage on the screen every 2 s, for testing only
    READOUT   = 2,                -- s between two lines on the screen

    BATTERY_AH  = 20,
    OCV_LOW     = 22.5,           -- V without load: 22.5 + 3.1 x charge
    OCV_SLOPE   = 3.1,
    KNEE        = 0.10,           -- below this charge the voltage falls straight to zero
    RESISTANCE  = 0.02,           -- ohm
    CART_V      = 28.0,
    GEN_V       = 28.5,
    GEN_MAX     = 70,             -- A
    GEN_ON      = 180,            -- km/h indicated: cut-out relay closes
    GEN_OFF     = 175,            -- and opens again 5 km/h lower
    GEN_FULL    = 300,            -- km/h: full output
    GEN_FIRST   = 0.25,           -- share of the output when the relay closes
    CHARGE_CART = 10,             -- A at most from the cart
    CHARGE_GEN  = 15,             -- A at most from the generator
    CHARGE_TAPER = 60,            -- A x missing charge: less and less as it fills up

    -- amps; the engine starter and the guns draw only for a moment
    STARTER = 150,
    GUNS    = 10,
    LOADS   = { GYROS = 3, SIGHT = 2, GAUGES = 1.5, LIGHTS = 1.5, LAMPS = 0.5, FUG16 = 8, PITOT = 5, FUG25 = 4 },
}
