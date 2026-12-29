-- Radio menu: DCS's standard airplane menu, without the tanker, carrier and radar entries.
local standard = utils.verifyChunk(utils.loadfileIn('Scripts/UI/RadioCommandDialogPanel/Config/LockOnAirplane.lua', getfenv()))
standard({ fighter = true, radar = false, naval = false, refueling = false })

-- Our ground crew in every mission: two more entries under F8 Ground Crew and, on the ground, under F10 Other.
-- They give the cockpit the same order as the helmet plug (Systems/controls.lua, device 4). The crew answers as always, so the Hints switch counts here too.
-- Everything of ours runs inside pcall: if something goes wrong, DCS's own menu stays as it is.
local base = data.base
if not (base and base.pcall) then return end               -- another DCS than we know: standard menu only
local CONTROLS = 4                                        -- device number in Cockpit/Scripts/devices.lua
local MOST = 10                                           -- F11 and F12 belong to DCS: Previous Menu and Exit
local function note(text)
    base.pcall(function() base.log.write('ME163 CREW MENU', base.log.INFO, text) end)
end
local function entry(name, order)
    return { name = name, command = { perform = function()
        local good, why = base.pcall(function() base.GetDevice(CONTROLS):performClickableAction(order, 1, false) end)
        note('radio menu: ' .. name .. (good and ', order ' .. order .. ' given' or ', FAILED: ' .. base.tostring(why)))
    end } }
end
local OURS = { entry('Request ground crew', 3031), entry('Disconnect ground crew', 3032) }
local function add(items)                                 -- behind what is there; not twice, and only if both fit
    if #items + #OURS > MOST then return false end
    for _, old in pairs(items) do for _, new in pairs(OURS) do if old.name == new.name then return false end end end
    for i = 1, #OURS do items[#items + 1] = OURS[i] end
    return true
end

local f8 = false
base.pcall(function() f8 = add(data.menus['Ground Crew'].items) end)
-- F10: DCS makes the main menu new each time it opens. Ours is a copy of the mission's list with the two entries behind it; the mission's own list is never touched.
local f10 = base.pcall(function()
    local dcs_menu = data.rootItem.getSubmenu
    data.rootItem.getSubmenu = function(self)
        local main = dcs_menu(self)
        base.pcall(function()
            if not data.pUnit or not data.pUnit:isExist() or data.pUnit:inAir() then return end
            local copy = {}
            for i, item in pairs(data.menuOther.submenu.items) do copy[i] = item end
            if add(copy) then main.items[10] = { name = data.menuOther.name, submenu = { name = data.menuOther.submenu.name, items = copy } } end
        end)
        return main
    end
end)
note('radio menu ready: F8 ' .. (f8 and 'yes' or 'NO') .. ', F10 ' .. (f10 and 'yes' or 'NO'))
