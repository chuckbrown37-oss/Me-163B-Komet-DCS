-- What the mouse can use in the cockpit. The names are the click points in the cockpit model.
-- Clicks go to Systems/controls.lua, which sends the same commands as the keys. The levers themselves are moved
-- by the flight model's answer (mainpanel_init.lua), so arguments 1001 and up are only placeholders with nothing on them.
dofile(LockOn_Options.script_path .. 'devices.lua')
dofile(LockOn_Options.script_path .. 'click_commands.lua')

cursor_mode = { CUMODE_CLICKABLE = 0, CUMODE_CLICKABLE_AND_CAMERA = 1, CUMODE_CAMERA = 2 }
clickable_mode_initial_status = cursor_mode.CUMODE_CLICKABLE
use_pointer_name = true

local function press(hint, command, spare)
    return { class = { class_type.BTN }, hint = hint, device = devices.CONTROLS,
             action = { command }, stop_action = { command }, use_release_message = { true },
             arg = { spare }, arg_value = { 1 }, arg_lim = { { 0, 1 } }, updatable = true, use_OBB = true }
end
-- Drag or mouse wheel. Sends how far it was turned, not a position.
local function turn(hint, command, spare)
    return { class = { class_type.LEV }, hint = hint, device = devices.CONTROLS,
             action = { command }, arg = { spare }, arg_value = { 0 }, arg_lim = { { 0, 1 } },
             relative = { true }, cycle = true, gain = { 0.1 }, updatable = true, use_OBB = true }
end

-- Hints in the language of the lettering: the tick box under Options > Special > Me 163B
local ok, german = false
if pcall then ok, german = pcall(function() return get_plugin_option_value('Me-163B', 'germanCockpit', 'local') end) end      -- without pcall or the option: English
german = ok and (german == true or german == 1)
local function say(english, deutsch) return german and deutsch or english end

elements = {}
elements['PNT_THROTTLE']     = turn(say('Throttle (drag or mouse wheel)', 'Schubhebel (ziehen oder Mausrad)'), click.THROTTLE, 1001)
elements['PNT_TRIM_WHEEL']   = turn(say('Trim wheel (drag or mouse wheel)', 'Trimmrad (ziehen oder Mausrad)'), click.TRIM_WHEEL, 1002)
elements['PNT_SIGHT_DIMMER'] = turn(say('Gunsight brightness (drag or mouse wheel)', 'Helligkeit des Reflexvisiers (ziehen oder Mausrad)'), click.SIGHT_DIMMER, 1006)
elements['PNT_SIGHT_DIMMER'].gain = { 0.05 }              -- 20 mouse wheel steps from off to full
elements['PNT_SKID_LEVER']   = press(say('Skid up / down, drops the dolly; goes back to HOLD by itself', 'Kufe ein / aus, wirft das Fahrwerk ab; geht selbst in Ruhe zurück'), click.SKID_LEVER, 1003)
elements['PNT_DOLLY']        = press(say('Dolly emergency release (compressed air)', 'Fahrwerk-Notabwurf (Pressluft)'), click.DOLLY, 1011)
elements['PNT_FLAP_LEVER']   = press(say('Landing flaps up / down', 'Landeklappen ein / aus'), click.FLAP_LEVER, 1004)
elements['PNT_CANOPY_LEVER'] = press(say('Canopy open / close', 'Haube auf / zu'), click.CANOPY_LEVER, 1005)          -- the round knob
elements['PNT_CANOPY_LEVER_ARM'] = press(say('Canopy open / close', 'Haube auf / zu'), click.CANOPY_LEVER, 1012)      -- the short arms
elements['PNT_CANOPY_EMERGENCY'] = press(say('CANOPY JETTISON: hold for two seconds', 'NOTWURF HAUBE: zwei Sekunden halten'), click.CANOPY_EMERGENCY, 1013)      -- the long red handle
elements['PNT_ENGINE_START'] = press(say('Engine start', 'Triebwerk anlassen'), click.ENGINE_START, 1007)
elements['PNT_ENGINE_STOP']  = press(say('Throttle to zero: stops the engine (only from idle)', 'Schubhebel auf Null: Triebwerk aus (nur aus Leerlauf)'), click.ENGINE_STOP, 1008)
elements['PNT_STICK']        = press(say('Control stick: hide / show', 'Steuerknüppel zeigen / ausblenden'), click.STICK_VIEW, 1009)
elements['PNT_STICK_BASE']   = press(say('Control stick: hide / show', 'Steuerknüppel zeigen / ausblenden'), click.STICK_VIEW, 1010)
elements['PNT_INDICATOR']    = press(say('Skid and dolly lamps on / off', 'Fahrgestell-Anzeige ein / aus'), click.INDICATOR, 1014)
elements['PNT_CUTOFF']       = press(say('Main cut-off switch: network off / on', 'Netzausschalter: Bordnetz aus / ein'), power_commands.BATTERY, 1015)
elements['PNT_CUTOFF'].device = devices.ELECTRIC
elements['PNT_CREW']         = press(say('Helmet plug: call the ground crew / send them away', 'Helmstecker: Bodenmannschaft rufen / wegschicken'), crew_commands.CALL, 1016)
elements['PNT_CREW'].device  = devices.CREW
