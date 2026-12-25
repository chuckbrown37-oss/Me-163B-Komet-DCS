-- Reflector sight in the style of the Revi 16: a picture focused far away, seen only through the sight glass.
dofile(LockOn_Options.common_script_path .. 'devices_defs.lua')
indicator_type = indicator_types.COLLIMATOR
purposes       = { render_purpose.GENERAL, render_purpose.HUD_ONLY_VIEW }
init_pageID    = 1
page_subsets   = { [1] = LockOn_Options.script_path .. 'Sight/page.lua' }
pages          = { { 1 } }
collimator_default_distance_factor = { 0.405, 0, 0 }
