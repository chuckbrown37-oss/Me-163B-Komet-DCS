dofile(LockOn_Options.common_script_path .. 'elements_defs.lua')
SetScale(MILLYRADIANS)
local LEVEL = 8
local k = 1 / GetScale()

-- The sight glass itself, in metres from the pilot's eye: right, up, forward. The reticle shows only inside it.
local glass = CreateElement 'ceMeshPoly'
glass.name            = 'ME163_SIGHT_GLASS'
glass.primitivetype   = 'triangles'
glass.vertices        = { { -0.0330 * k, -0.0345 * k, 0.4338 * k }, { 0.0330 * k, -0.0345 * k, 0.4338 * k },
                          {  0.0330 * k,  0.0295 * k, 0.3762 * k }, { -0.0330 * k, 0.0295 * k, 0.3762 * k } }
glass.indices         = default_box_indices
glass.material        = MakeMaterial(nil, { 255, 255, 255, 255 })
glass.controllers     = { { 'set_origin_to_cockpit_shape' } }
glass.h_clip_relation = h_clip_relations.REWRITE_LEVEL
glass.level           = LEVEL
glass.isvisible       = false
glass.change_opacity  = false
glass.collimated      = false
Add(glass)

local ink = MakeMaterial(nil, { 255, 150, 50, 255 })
local function light(name, vertices, indices)
    local e = CreateElement 'ceMeshPoly'
    e.name, e.primitivetype, e.material = name, 'triangles', ink
    e.vertices, e.indices = vertices, indices
    e.collimated, e.additive_alpha, e.isvisible = true, true, true
    e.h_clip_relation, e.level = h_clip_relations.COMPARE, LEVEL
    e.element_params = { 'ME163C_SIGHT' }
    e.controllers    = { { 'opacity_using_parameter', 0 } }
    Add(e)
end
local function bar(name, x0, y0, x1, y1) light(name, { { x0, y0 }, { x1, y0 }, { x1, y1 }, { x0, y1 } }, default_box_indices) end

-- Circle 100 thousandths wide, centre dot and side marks. Straight ahead along the aircraft axis.
local ring = {}
set_circle(ring, 50.7, 49.3, 360, 72)
light('ME163_RING', ring.vertices, ring.indices)
local dot = {}
set_circle(dot, 1.3, 0.0001, 360, 16)
light('ME163_DOT', dot.vertices, dot.indices)
bar('ME163_LEFT',  -50, -0.5, -20, 0.5)
bar('ME163_RIGHT',  20, -0.5,  50, 0.5)
bar('ME163_DOWN', -0.5, -50,  0.5, -20)
bar('ME163_UP',   -0.5,  38,  0.5,  50)
