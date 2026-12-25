-- Radio menu: DCS's standard airplane menu, without the tanker, carrier and radar entries.
local standard = utils.verifyChunk(utils.loadfileIn('Scripts/UI/RadioCommandDialogPanel/Config/LockOnAirplane.lua', getfenv()))
standard({ fighter = true, radar = false, naval = false, refueling = false })
