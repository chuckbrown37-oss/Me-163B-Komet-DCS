-- Aircraft definition for the Me 163B test build.
-- "published" = from published data, "model" = measured on our 3D model, "guess" = a starting value to be tuned.
-- Positions are metres from the model origin (about the centre of gravity): forward, up, right.

local ID = 'Me-163B'

---------------------------------------------------------------- cannon and ammunition
-- 30 mm mine shell with tracer: 0.33 kg at 500 m/s with 85 g of explosive. Weight, speed and drag match DCS's own MK 108 (Bf 109 K-4).
-- It is declared here under its own name, so the mod does not need the WWII units.
declare_weapon({
    category = CAT_SHELLS, name = 'ME163_30MM_HE', user_name = _('30 mm HE'),
    model_name = 'tracer_bullet_yellow', projectile = 'HE',
    mass = 0.330, round_mass = 0.580, cartridge_mass = 0.0,
    payload = 0.085, payloadEffect = 'Concussion', payloadMaterial = 'PETN',
    v0 = 500.0, Dv0 = 0.008, Da0 = 0.0004, Da1 = 0.0,
    life_time = 5.0, caliber = 30.0,
    s = 0.0, j = 0.0, l = 0.0, charTime = 0,
    cx = { 1.0, 0.5, 0.66, 0.25, 1.7 }, k1 = 2.2e-08,
    tracer_off = 2.7, smoke_tail_life_time = 2.7, scale_tracer = 1, cartridge = 0,
})

-- Both guns meet the gunsight's centre dot 300 m ahead at about 550 km/h (our choice, worked out in Source/check_guns.py).
-- Elevation: positive is up. Azimuth: the left gun turns inwards with a negative value, as on DCS's P-51 and P-47.
local function mk108(n, azimuth, flash)
    return declare_weapon({
        category = CAT_GUN_MOUNT, name = 'ME163_MK108', display_name = _('MK 108'),
        supply = { shells = { 'ME163_30MM_HE' }, mixes = { { 1 } }, count = 60 },       -- published: 60 rounds each
        gun = { max_burst_length = 60, rates = { 660 }, recoil_coeff = 1.0, barrels_count = 1 },
        muzzle_pos            = { 0, 0, 0 },
        muzzle_pos_connector  = 'GUN_POINT_' .. n,
        ejector_pos           = { 0, 0, 0 },
        ejector_pos_connector = 'GUN_EJECT_' .. n,
        ejector_dir           = { 0, -1, 0 },
        supply_position       = { -0.6, 0.0, 0.0 },
        effective_fire_distance = 1000,
        aft_gun_mount = false, drop_cartridge = 0,
        azimuth_initial = azimuth, elevation_initial = 0.66,
        effects = { { name = 'FireEffect', arg = flash }, { name = 'SmokeEffect' } },
    })
end

---------------------------------------------------------------- the rocket's trail
-- Two weightless smoke stores at the nozzle, drawn by DCS like the smoke of display aircraft: a thin one and a dense one.
-- Cockpit/Scripts/Systems/weapons.lua switches them with the rocket's chamber pressure.
-- White: the exhaust is mostly steam, and a wartime photo of a take-off shows a white plume. Density is a guess.
-- Each has a tiny hidden model of its own (Shapes/me163b_trail_*.edm): without one, a fuel tank of some other aircraft was drawn in its place.
local function trail(clsid, name, alpha, shape)
    declare_loadout({
        category = CAT_PODS, CLSID = clsid, Picture = 'Me-163B.png', displayName = name,
        attribute = { wsType_Weapon, wsType_GContainer, wsType_Smoke_Cont, WSTYPE_PLACEHOLDER },
        Count = 1, Weight = 0, Cx_pil = 0,
        shape_table_data = { { name = shape, file = shape, username = shape, life = 1, fire = { 0, 1 }, index = WSTYPE_PLACEHOLDER } },
        Elements = { { ShapeName = shape } },
        Smoke = { alpha = alpha, r = 240, g = 243, b = 246, dx = -0.4, dy = 0 },
    })
end
trail('{ME163_TRAIL_THIN}', _('Rocket trail, low thrust'), 70, 'me163b_trail_thin')
trail('{ME163_TRAIL_FULL}', _('Rocket trail, high thrust'), 170, 'me163b_trail_full')
local function nozzle(number, clsid)
    return pylon(number, 0, -3.5, 0.0, 0.0, { FiZ = 0, use_full_connector_position = false }, { { CLSID = clsid, connector = '', arg_value = 0 } })
end

---------------------------------------------------------------- damage: one entry per collision shell in the model
local cells = {
    NOSE_CENTER = 4, COCKPIT = 2, FUSELAGE_LEFT_SIDE = 5, FUSELAGE_RIGHT_SIDE = 5, ENGINE = 4, TAIL = 5,
    WHEEL_F = 2, WHEEL_L = 3, WHEEL_R = 3, RUDDER = 2, AILERON_L = 2, AILERON_R = 2, FLAP_L = 2, FLAP_R = 2,
    FIN_L_BOTTOM = 4, FIN_L_TOP = 3,
    FUSELAGE_TOP = 4,      -- only a collision line (cockpit to canopy top), but DCS wants a record for every line too
    WING_L_IN = 6, WING_L_CENTER = 5, WING_L_OUT = 4, WING_R_IN = 6, WING_R_CENTER = 5, WING_R_OUT = 4,
}
local falls_with = {
    FIN_L_BOTTOM = { 'FIN_L_TOP', 'RUDDER' },
    WING_L_IN = { 'WING_L_CENTER', 'FLAP_L' }, WING_L_CENTER = { 'WING_L_OUT' }, WING_L_OUT = { 'AILERON_L' },
    WING_R_IN = { 'WING_R_CENTER', 'FLAP_R' }, WING_R_CENTER = { 'WING_R_OUT' }, WING_R_OUT = { 'AILERON_R' },
}
local damage = {}
for name, strength in pairs(cells) do
    damage[name] = { critical_damage = strength, deps_cells = falls_with[name] }
end

---------------------------------------------------------------- rocket engine
-- Published: 14.7 kN at full thrust, 0.98 kN at the lowest setting, about 4 minutes at full thrust.
-- 2000 kg of propellant in 4 minutes = 8.33 kg/s, which is 20 kg per hour for each kg of thrust.
local FULL, LOW, IDLE = 14700, 980, 55
local MACH = { 0.0, 0.3, 0.6, 0.9, 1.2 }
local HEIGHT = { 0, 4000, 8000, 12000, 16000 }
local function constant(value)
    local t = {}
    for i = 1, #HEIGHT do
        t[i] = {}
        for k = 1, #MACH do t[i][k] = value end
    end
    return t
end

local aircraft = {
    Name        = ID,
    DisplayName = _('Me 163B'),
    Picture     = 'Me-163B.png',
    Rate        = 30,
    Shape       = ID,
    WorldID     = WSTYPE_PLACEHOLDER,
    date_of_introduction = 1944.4,
    country_of_origin    = 'GER',
    Countries   = { 'Third Reich', 'Germany', 'USA', 'UK', 'Russia', 'France', 'CJTF Blue', 'CJTF Red' },

    HumanCockpit     = true,
    HumanCockpitPath = current_mod_path .. '/Cockpit/Scripts/',

    shape_table_data = {
        {
            file = ID, username = ID, index = WSTYPE_PLACEHOLDER,
            classname = 'lLandPlane', positioning = 'BYNORMAL',
            life = 15, vis = 2, fire = { 240, 2 },
            desrt = 'Fighter-2-crush',                     -- DCS's own wreck, stands in for now
        },
    },
    net_animation = { 0, 2, 3, 5, 9, 10, 11, 12, 15, 16, 17, 38, 101, 102, 103, 246, 407, 851, 852, 853, 854, 855, 856, 857, 858, 859, 860, 720, 721, 722, 723, 724, 725, 726, 727 },      -- 851 to 860: ground crew and vehicles; 720 to 727: the dolly after its release

    mapclasskey = 'P0091000024',
    attribute   = { wsType_Air, wsType_Airplane, wsType_Fighter, WSTYPE_PLACEHOLDER, 'Battleplanes' },
    Categories  = { '{78EFB7A2-FD52-4b57-A6A6-3BF0E1D6555F}', 'Interceptor' },

    ------------------------------------------------------------ weights, kg
    M_empty    = 2004.4,                                   -- with pilot, without ammunition: 1944 manual, 2074 less 120 rounds of 0.58
    M_fuel_max = 2026,                                     -- 1944 manual; must match the tanks in Me163FM.dll (1534 + 492)
    M_nominal  = 3000,
    M_max      = 4309,                                     -- published
    H_max      = 12000,                                    -- published ceiling about 12 km

    ------------------------------------------------------------ size, m
    length = 5.70, height = 2.52, wing_span = 9.30,         -- model
    wing_area = 18.5,                                      -- published; 19.6 is also quoted, our outline gives 16.7 to 17.3
    wing_tip_pos = { -1.40, 0.12, 4.60 }, wing_type = 0,
    flaps_maneuver = 0.5, has_speedbrake = false,
    RCS = 2.0, IR_emission_coeff = 0.6, IR_emission_coeff_ab = 0,

    ------------------------------------------------------------ computer pilots only (m/s, km)
    CAS_min = 5, V_opt = 200, V_take_off = 78, V_land = 56,
    V_max_sea_level = 250, V_max_h = 260, Vy_max = 80, Mach_max = 0.84,
    Ny_min = -3, Ny_max = 7, Ny_max_e = 7, AOA_take_off = 0.14, bank_angle_max = 60, range = 80,

    ------------------------------------------------------------ engine
    thrust_sum_max = 1500, thrust_sum_ab = 1500,           -- kg of thrust
    has_afteburner = false, has_differential_stabilizer = false,
    average_fuel_consumption = 20.0,
    is_tanker = false, tanker_type = 0,
    engines_count = 1,
    engines_nozzles = {
        [1] = { pos = { -3.41, 0.0, 0.0 }, elevation = 0, diameter = 0.18, exhaust_length_ab = 2.5,
                exhaust_length_ab_K = 0.76, smokiness_level = 0.3, engine_number = 1 },
    },
    sounderName = 'Aircraft/Planes/Me-163B',

    ------------------------------------------------------------ take-off dolly and tail wheel as ordinary gear (model)
    -- The "nose" entries describe the tail wheel. Lowest point of each tyre; springs are guesses.
    tand_gear_max = 0.30,
    nose_gear_pos = { -3.195, -0.914, 0.0 },
    nose_gear_amortizer_direct_stroke = 0.0, nose_gear_amortizer_reversal_stroke = -0.06,
    nose_gear_amortizer_normal_weight_stroke = -0.02, nose_gear_wheel_diameter = 0.268,
    main_gear_pos = { 0.27, -1.105, 0.4875 },
    main_gear_amortizer_direct_stroke = 0.0, main_gear_amortizer_reversal_stroke = -0.09,
    main_gear_amortizer_normal_weight_stroke = -0.03, main_gear_wheel_diameter = 0.70,
    brakeshute_name = 0,

    ------------------------------------------------------------ pilot
    crew_size = 1,
    crew_members = {
        [1] = { ejection_seat_name = 0, drop_canopy_name = 0, pos = { 0.70, 0.15, 0.0 }, canopy_pos = { 0.90, 0.60, 0.0 } },
    },
    mechanimations = {
        Door0 = {
            -- Me163FM.dll moves the canopy (argument 38) itself.
            { Transition = { 'Any', 'Bailout' }, Sequence = { { C = { { 'TearCanopy', 0 } } } } },
        },
    },
    fires_pos = {
        [1] = { -0.8, 0.3, 0.0 },  [2] = { -0.5, 0.0, 0.9 },   [3] = { -0.5, 0.0, -0.9 }, [4] = { -0.9, 0.05, 2.0 },
        [5] = { -0.9, 0.05, -2.0 }, [6] = { -1.3, 0.1, 3.8 },  [7] = { -1.3, 0.1, -3.8 }, [8] = { -3.4, 0.0, 0.0 },
        [9] = { -2.4, 0.0, 0.0 },  [10] = { -2.4, 0.0, 0.0 },  [11] = { -2.4, 0.0, 0.0 },
    },

    ------------------------------------------------------------ radio, sensors, weapons
    detection_range_max = 0, radar_can_see_ground = false,
    CanopyGeometry = { azimuth = { -140, 140 }, elevation = { -30, 90 } },
    HumanRadio = { frequency = 40.0, editable = true, minFrequency = 38.5, maxFrequency = 42.3, modulation = MODULATION_AM },
    Guns = { mk108(1, -0.18, 434), mk108(2, 0.18, 435) },      -- left, right
    Pylons = { nozzle(1, '{ME163_TRAIL_THIN}'), nozzle(2, '{ME163_TRAIL_FULL}') },      -- weightless, without drag
    Tasks = { aircraft_task(Intercept), aircraft_task(CAP), aircraft_task(FighterSweep), aircraft_task(Escort) },
    DefaultTask = aircraft_task(Intercept),

    ------------------------------------------------------------ built-in basic flight model (SFM)
    SFM_Data = {
        aerodynamics = {
            Cy0 = 0.02, Mzalfa = 5.0, Mzalfadt = 0.9,      -- guess: pitch stiffness and damping
            kjx = 2.4, kjz = 0.0012, Czbe = -0.014,        -- guess: roll and yaw inertia, side force
            cx_gear = 0.018,                               -- guess: the dolly
            cx_flap = 0.050, cy_flap = 0.25,               -- guess: landing flaps
            cx_brk = 0.0,
            -- Drag at low speed is matched to 900 km/h at full thrust; the steep rise above Mach 0.8 is a guess.
            table_data = {
            --    Mach   Cx0     Cya     B2     B4     roll   maxAoA  Cymax
                { 0.00, 0.0125, 0.068, 0.085, 0.010,  0.40,  17.0,   1.15 },
                { 0.20, 0.0125, 0.068, 0.085, 0.010,  1.40,  17.0,   1.15 },
                { 0.40, 0.0125, 0.070, 0.085, 0.010,  2.20,  16.0,   1.10 },
                { 0.60, 0.0128, 0.074, 0.087, 0.012,  2.40,  14.5,   1.00 },
                { 0.70, 0.0150, 0.077, 0.092, 0.020,  2.20,  13.0,   0.90 },
                { 0.75, 0.0205, 0.079, 0.100, 0.030,  2.00,  12.0,   0.82 },
                { 0.80, 0.0300, 0.078, 0.115, 0.050,  1.60,  10.0,   0.70 },
                { 0.85, 0.0480, 0.072, 0.140, 0.080,  1.10,   8.0,   0.55 },
                { 0.90, 0.0720, 0.064, 0.180, 0.120,  0.70,   7.0,   0.42 },
                { 1.00, 0.0950, 0.058, 0.240, 0.200,  0.50,   6.0,   0.35 },
                { 1.20, 0.0950, 0.055, 0.280, 0.250,  0.50,   6.0,   0.35 },
            },
        },
        engine = {
            typeng = 0,                                    -- run as a jet without afterburner
            Nmg = IDLE, MinRUD = 0, MaxRUD = 1, MaksRUD = 1, ForsRUD = 1,
            hMaxEng = 18, dcx_eng = 0.002,
            cemax = 20.0, cefor = 20.0,                    -- used by computer pilots only
            dpdh_m = 0, dpdh_f = 0,                        -- thrust does not fall with height
            table_data = {
            --    Mach  max kN  afterburner kN
                { 0.0, FULL / 1000, FULL / 1000 },
                { 1.2, FULL / 1000, FULL / 1000 },
            },
            extended = {
                thrust_max = { M = MACH, H = HEIGHT, thrust = constant(FULL) },
                TSFC_max   = { M = MACH, H = HEIGHT, TSFC = constant(20.0) },
                -- guess: the rocket is thirstier for its thrust when throttled back
                TSFC_throttle_responce = { RPM = { 0, IDLE, 75, 100 }, K = { 1.8, 1.8, 1.3, 1.0 } },
                rpm_throttle_responce  = { throttle = { 0, 1 }, RPM = { IDLE, 100 } },
                thrust_rpm_responce    = { RPM = { 0, IDLE - 1, IDLE, 100 }, K = { 0, 0, LOW / FULL, 1 } },
            },
        },
    },

    Damage = verbose_to_dmg_properties(damage),
    DamageParts = {},
    lights_data = { typename = 'collection', lights = {} },
}

---------------------------------------------------------------- the same aircraft for computer pilots
-- A separate entry, so that nothing of the player's aircraft changes. It uses DCS's basic flight model, DCS's own flame at our nozzle
-- (the player's flame is driven by Me163FM.dll, which computer pilots don't have) and the same model and paint schemes.
local function copy(t)
    if type(t) ~= 'table' then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = copy(v) end
    return c
end
local ai = {}
for k, v in pairs(aircraft) do ai[k] = v end
ai.Name, ai.DisplayName = ID .. '-AI', _('Me 163B (AI)')
ai.HumanCockpit, ai.HumanCockpitPath = false, nil
ai.livery_entry = ID
ai.shape_table_data = copy(aircraft.shape_table_data)
ai.shape_table_data[1].username = ai.Name
ai.CAS_min, ai.V_opt, ai.Vy_max, ai.V_land = 62, 180, 88, 61      -- m/s; stall 198 km/h full, best climb as measured on the player's flight model
ai.has_afteburner = true                                           -- DCS spells it like this
ai.engines_nozzles = copy(aircraft.engines_nozzles)
ai.engines_nozzles[1].exhaust_length_ab = 1.9
ai.engines_nozzles[1].smokiness_level = 1.0                          -- DCS's own engine smoke, follows the thrust without any script
ai.SFM_Data = copy(aircraft.SFM_Data)
local e = ai.SFM_Data.engine
e.typeng, e.ForsRUD, e.extended = 1, 1, nil
e.table_data = { { 0.0, 0.45 * FULL, FULL }, { 1.2, 0.45 * FULL, FULL } }      -- newtons, as in DCS's own aircraft; cruise below half thrust, everything with the flame
ai.thrust_sum_max = 0.45 * ai.thrust_sum_ab
ai.Guns = { mk108(1, -0.18, 434), mk108(2, 0.18, 435) }
add_aircraft(ai)

add_aircraft(aircraft)
