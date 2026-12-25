-- Me 163B outside engine sound. DCS runs this when Me-163B.lua has sounderName = 'Aircraft/Planes/Me-163B'.
-- Plane.lua is DCS's own base class; the layout is the one the installed A-4E-C and F-8E mods use.
dofile("Aircraft/Planes/Plane.lua")

ME163_Plane = plane:new()

dofile("Aircraft/Engines/HWK109_509A.lua")

function ME163_Plane:createEngines()
	self.engines[1] = ME163_HWK509A:new()
	self.engines[1]:init(1, host)
end

ME163_Plane:createEngines()

function onUpdate(params)
	ME163_Plane:onUpdate(params)
end
