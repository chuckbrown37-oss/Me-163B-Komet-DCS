-- Pilot's eye. The cockpit model has its origin at this same point.
ViewSettings = {
    Cockpit = {
        [1] = {
            CockpitLocalPoint      = { 0.70, 0.55, 0.0 },
            EyePoint               = { 0.0, 0.0, 0.0 },
            CameraViewAngleLimits  = { 20, 120 },
            CameraAngleRestriction = { false, 90, 0.5 },
            CameraAngleLimits      = { 170, -80, 90 },
            ShoulderSize           = 0.15,
            Allow360rotation       = false,
            limits_6DOF            = { x = { -0.08, 0.30 }, y = { -0.52, 0.08 }, z = { -0.20, 0.20 }, roll = 45 },
        },
    },
    Chase  = { LocalPoint = { -8.0, 2.0, 0.0 }, AnglesDefault = { 0, -5 } },
    Arcade = { LocalPoint = { -14.0, 4.0, 0.0 }, AnglesDefault = { 0, -8 } },
}

SnapViews = {
    [1] = {
        [13] = { viewAngle = 80, hAngle = 0, vAngle = -17, x_trans = 0, y_trans = 0, z_trans = 0, rollAngle = 0 },
    },
}
