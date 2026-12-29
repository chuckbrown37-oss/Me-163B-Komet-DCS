-- The one place through which the cockpit scripts put a text on the screen. Loaded with dofile by each script that has something to say.
-- Switch: Options > Special > Me 163B > Hints. On unless it was switched off: a missing value counts as on.
--   hints.show(text, seconds)    follows the switch
--   hints.always(text, seconds)  only for a fault of the mod itself, which the pilot should report
-- Only the screen text depends on it. Whatever the scripts do, and every line in dcs.log, stays the same.
hints = { on = true }
if pcall and get_plugin_option_value then
    local good, value = pcall(get_plugin_option_value, 'Me-163B', 'hints', 'local')
    if good and (value == false or value == 0) then hints.on = false end
end
function hints.always(text, seconds) if print_message_to_user then print_message_to_user(text, seconds) end end
function hints.show(text, seconds) if hints.on then hints.always(text, seconds) end end
