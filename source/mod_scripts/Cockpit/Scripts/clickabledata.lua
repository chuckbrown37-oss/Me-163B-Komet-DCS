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

elements = {}
elements['PNT_THROTTLE']     = turn('Throttle (drag or mouse wheel)', click.THROTTLE, 1001)
elements['PNT_TRIM_WHEEL']   = turn('Trim wheel (drag or mouse wheel)', click.TRIM_WHEEL, 1002)
elements['PNT_SIGHT_DIMMER'] = turn('Gunsight brightness (drag or mouse wheel)', click.SIGHT_DIMMER, 1006)
elements['PNT_SIGHT_DIMMER'].gain = { 0.05 }              -- 20 mouse wheel steps from off to full
elements['PNT_SKID_LEVER']   = press('Skid up / down, drops the dolly', click.SKID_LEVER, 1003)
elements['PNT_DOLLY']        = press('Drop dolly', click.DOLLY, 1011)
elements['PNT_FLAP_LEVER']   = press('Landing flaps up / down', click.FLAP_LEVER, 1004)
elements['PNT_CANOPY_LEVER'] = press('Canopy open / close', click.CANOPY_LEVER, 1005)
elements['PNT_CANOPY_LEVER_ARM'] = press('Canopy open / close', click.CANOPY_LEVER, 1012)      -- the hub
elements['PNT_ENGINE_START'] = press('Engine start', click.ENGINE_START, 1007)
elements['PNT_ENGINE_STOP']  = press('Engine stop', click.ENGINE_STOP, 1008)
elements['PNT_STICK']        = press('Control stick: hide / show', click.STICK_VIEW, 1009)
elements['PNT_STICK_BASE']   = press('Control stick: hide / show', click.STICK_VIEW, 1010)
