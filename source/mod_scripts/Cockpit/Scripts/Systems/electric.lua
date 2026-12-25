-- Battery and wind-driven generator: simply always on in this test build.
local electric = GetSelf()
make_default_activity(0.5)

function post_initialize()
    electric:DC_Battery_on(true)
    electric:AC_Generator_1_on(true)
end

function update()
end

need_to_be_closed = false
