-- Walter HWK 109-509A, outside sound. A historically informed reconstruction, not a recording of the real motor.
--
-- DCS calls update() with what Me163FM.dll reports. Only the relative rpm is used, because it is the one value the
-- working mods show to be 0..1. The flight model builds it so that it also carries the chamber pressure:
--     burning:      rpm = 0.55 + 0.45 * chamber     (chamber 0.07 at idle, 1 at full thrust)
--     not burning:  rpm = 0.55 * turbine            (never above 0.55)
-- Loudness therefore follows the thrust the motor really makes, not the lever.
-- Position, distance and direction are in the sdef files. Doppler is left to DCS: no pitch here depends on speed.

local PREFIX = "Aircrafts/Me-163B/me163_ext_"
local TURBINE_SHARE = 0.55
local LIT = 0.552             -- just above the 0.55 the turbine alone can give
local MIN_CHAMBER = 0.004

local function clamp(x, a, b) return math.max(a, math.min(b, x)) end
local function ramp(x, a, b) local t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) end

ME163_HWK509A = { number = 0 }

function ME163_HWK509A:new()
	local o = {}
	setmetatable(o, self)
	self.__index = self
	o.number = 1
	return o
end

-- chamber 0..1 and turbine 0..1 out of the relative rpm
function ME163_HWK509A.split(rpm)
	rpm = clamp(tonumber(rpm) or 0, 0, 1)
	if rpm > LIT then return clamp((rpm - TURBINE_SHARE) / (1 - TURBINE_SHARE), 0, 1), 1 end
	return 0, clamp(rpm / TURBINE_SHARE, 0, 1)
end

-- Three roars, blended so that the summed power stays even between two neighbours.
function ME163_HWK509A.blend(c)
	if c < MIN_CHAMBER then return 0, 0, 0 end
	local level = 0.45 + 0.55 * c ^ 0.7          -- overall loudness: quieter when throttled back
	if c < 0.5 then
		local a = ramp(c, 0.07, 0.5) * math.pi / 2
		return level * math.cos(a), level * math.sin(a), 0
	end
	local a = ramp(c, 0.5, 1) * math.pi / 2
	return 0, level * math.cos(a), level * math.sin(a)
end

function ME163_HWK509A:init(number_, host)
	self.number = number_
	self.src = {}
	for _, name in ipairs({ "low", "medium", "full", "turbopump", "far", "prestart", "ignition", "shutdown", "hiss" }) do
		self.src[name] = ED_AudioAPI.createSource(host, PREFIX .. name)
	end
end

-- The cockpit sound is made by Cockpit/Scripts/Systems/sound.lua, so these stay empty.
function ME163_HWK509A:initCptNames() end
function ME163_HWK509A:createSoundsCpt(hostCpt) end
function ME163_HWK509A:destroySoundsCpt() end
function ME163_HWK509A:DBGstop()              -- DCS's switch for silencing engines
	for _, s in pairs(self.src) do
		if ED_AudioAPI.isSourcePlaying(s) then ED_AudioAPI.stopSource(s) end
	end
end

function ME163_HWK509A:loop(name, gain, pitch)
	local s = self.src[name]
	if s == nil then return end
	if gain < 0.01 then
		if ED_AudioAPI.isSourcePlaying(s) then ED_AudioAPI.stopSource(s) end
		return
	end
	ED_AudioAPI.setSourcePitch(s, pitch)
	ED_AudioAPI.setSourceGain(s, gain)
	if not ED_AudioAPI.isSourcePlaying(s) then ED_AudioAPI.playSourceLooped(s) end
end

function ME163_HWK509A:once(name, gain)
	local s = self.src[name]
	if s == nil then return end
	if ED_AudioAPI.isSourcePlaying(s) then ED_AudioAPI.stopSource(s) end
	ED_AudioAPI.setSourcePitch(s, 1)
	ED_AudioAPI.setSourceGain(s, gain)
	ED_AudioAPI.playSourceOnce(s)
end

function ME163_HWK509A:cut(name)
	local s = self.src[name]
	if s ~= nil and ED_AudioAPI.isSourcePlaying(s) then ED_AudioAPI.stopSource(s) end
end

function ME163_HWK509A:update(coreRPM, fanRPM, turbPower, thrust, flame, vTrue)
	local chamber, turbine = self.split(fanRPM)
	local lit = chamber > 0
	local last = self.turbine

	if last ~= nil then                          -- nothing is played for the state found when the sounder starts
		if lit and not self.lit then
			self:cut("prestart"); self:cut("shutdown"); self:cut("hiss")
			self:once("ignition", 1)
		elseif self.lit and not lit then
			self:cut("ignition")
			self:once("shutdown", 0.45 + 0.55 * self.chamber)
			self:once("hiss", 1)
		elseif not lit and turbine > last + 1e-5 and not self.rising then
			self:once("prestart", 1)               -- turbine begins to run up: a start, on the ground or in the air
		elseif not lit and turbine < last - 1e-5 and self.rising then
			self:cut("prestart")                   -- start given up
		end
	end
	if last ~= nil and turbine ~= last then self.rising = not lit and turbine > last end
	if lit then self.rising = false end
	self.lit, self.chamber, self.turbine = lit, chamber, turbine

	local low, medium, full = self.blend(chamber)
	self:loop("low", low, 1)
	self:loop("medium", medium, 1)
	self:loop("full", full, 1)
	-- Heard from far away and in a fly-by; grows with thrust. DCS adds the Doppler shift.
	self:loop("far", lit and 0.35 + 0.65 * chamber or 0, 1)
	-- The pump runs up before the motor lights and runs down after it stops.
	local speed = lit and 0.80 + 0.20 * chamber or 0.80 * turbine
	self:loop("turbopump", ramp(turbine, 0.03, 0.5) * (lit and 0.65 + 0.35 * chamber or 0.6), 0.35 + 0.65 * speed)
end
