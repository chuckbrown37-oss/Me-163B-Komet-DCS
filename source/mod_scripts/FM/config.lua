-- Me 163B flight model configuration, read by DCS and passed to Me163FM.dll.
-- Body axes: x forward, y up, z right, metres from the model origin.
-- Spring and damper values are first estimates and have to be tuned in DCS.

local function dolly_wheel(side, shell, arg_rotation)
	return {
		mass                                 = 30,
		pos                                  = {0.27, -0.725, side * 0.4875},
		damage_element                       = side < 0 and 84 or 85,   -- WHEEL_L, WHEEL_R in DCS's part list
		wheel_axle_offset                    = 0.0,
		self_attitude                        = false,
		yaw_limit                            = 0.0,
		damper_coeff                         = 100.0,
		allowable_hard_contact_length        = 0.15,

		amortizer_min_length                 = 0.0,
		amortizer_max_length                 = 0.12,
		amortizer_basic_length               = 0.12,
		amortizer_reduce_length              = 0.12,
		amortizer_spring_force_factor        = 350000.0,
		amortizer_spring_force_factor_rate   = 1,
		amortizer_static_force               = 6000.0,
		amortizer_direct_damper_force_factor = 14000.0,
		amortizer_back_damper_force_factor   = 14000.0,

		wheel_radius                         = 0.35,
		wheel_static_friction_factor         = 0.65,
		wheel_side_friction_factor           = 0.65,
		wheel_roll_friction_factor           = 0.03,
		wheel_glide_friction_factor          = 0.30,
		wheel_damage_force_factor            = 450.0,
		wheel_damage_speed                   = 150,
		wheel_moment_of_inertia              = 0.9,
		wheel_brake_moment_max               = 0.0,
		anti_skid_installed                  = false,

		arg_post                             = 5,
		arg_amortizer                        = -1,
		arg_wheel_rotation                   = arg_rotation,
		arg_wheel_yaw                        = -1,
		collision_shell_name                 = shell,
	}
end

FM = {
	center_of_mass    = {0.0, 0.0, 0.0},
	moment_of_inertia = {2841, 6839, 4524, 0},   -- Ix, Iy, Iz, Ixy, aircraft with pilot, estimated (2700, 6500, 4300 at 1,905 kg, grown with the weight)

	suspension = {
		{ -- tail wheel, steered with the rudder while the dolly is attached
			mass                                 = 12,
			pos                                  = {-3.195, -0.760, 0},
			damage_element                       = 83,       -- WHEEL_F in DCS's part list
			wheel_axle_offset                    = 0.06,
			self_attitude                        = false,
			yaw_limit                            = math.rad(30.0),
			damper_coeff                         = 100.0,
			allowable_hard_contact_length        = 0.10,

			amortizer_min_length                 = 0.0,
			amortizer_max_length                 = 0.10,
			amortizer_basic_length               = 0.10,
			amortizer_reduce_length              = 0.10,
			amortizer_spring_force_factor        = 120000.0,
			amortizer_spring_force_factor_rate   = 1,
			amortizer_static_force               = 1500.0,
			amortizer_direct_damper_force_factor = 5000.0,
			amortizer_back_damper_force_factor   = 5000.0,

			wheel_radius                         = 0.134,
			wheel_static_friction_factor         = 0.65,
			wheel_side_friction_factor           = 0.65,
			wheel_roll_friction_factor           = 0.04,
			wheel_glide_friction_factor          = 0.30,
			wheel_damage_force_factor            = 450.0,
			wheel_damage_speed                   = 150,
			wheel_moment_of_inertia              = 0.05,
			wheel_brake_moment_max               = 0.0,
			anti_skid_installed                  = false,

			arg_post                             = 0,
			arg_amortizer                        = -1,
			arg_wheel_rotation                   = 101,
			arg_wheel_yaw                        = 2,
			collision_shell_name                 = "WHEEL_F",
		},
		dolly_wheel(-1, "WHEEL_L", 103),
		dolly_wheel( 1, "WHEEL_R", 102),
	},
	-- The landing skid is not listed here: Me163FM.dll computes its ground contact itself.

	disable_built_in_oxygen_system = true,
	minor_shake_ampl = 0.21,
	major_shake_ampl = 0.50,
}
