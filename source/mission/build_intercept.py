# Builds and checks Missions\Me163 Bomber Intercept.miz or, with C-130, Me163 Transport Intercept.miz.   python build_intercept.py <work folder> [C-130]
import ctypes as C, os, sys, zipfile
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); T = os.path.join(P, "Source", "intercept"); A = os.path.join(P, "Source", "testflight"); W = sys.argv[1]; q = lambda s: s.replace("\\", "/")
D = r"C:\Program Files\Eagle Dynamics\DCS World"; KIND = sys.argv[2] if len(sys.argv) > 2 else "B-17G"; NAME = {"B-17G": "Me163 Bomber Intercept.miz", "C-130": "Me163 Transport Intercept.miz"}[KIND]; os.makedirs(W, exist_ok=True)
script = open(os.path.join(T, "Me163Intercept.lua"), encoding="utf-8").read()
if KIND == "C-130":
    a, b = script.index("-- TARGET\n"), script.index("-- TARGET END"); script = script[:a] + """-- TARGET
local TARGET = { type = 'C-130', one = 'C-130', many = 'C-130s', word = 'transport', count = 'Six', livery = 'US Air Force', speed = 110, task = 'Transport', fuel = 12000, gun = 100, shoots = false,
    missing = 'The C-130 should be part of DCS: please report this.', range = 300,
    box = { { 0, 0, 0 }, { 70, 75, 0 }, { 70, -75, 0 },  { 330, 260, 90 }, { 400, 335, 90 }, { 400, 185, 90 } } }
""" + script[b:]
open(os.path.join(W, "Me163Intercept.lua"), "w", encoding="utf-8", newline="\n").write(script)
base = zipfile.ZipFile(os.path.join(P, "Missions", "Me163 Test 4 - New Flight Model Runway Start.miz"))
os.makedirs(os.path.join(W, "template"), exist_ok=True); open(os.path.join(W, "template", "mission"), "wb").write(base.read("mission"))
os.add_dll_directory(D + r"\bin"); L = C.CDLL(D + r"\bin\lua.dll"); V, I, S = C.c_void_p, C.c_int, C.c_char_p
L.luaL_newstate.restype = V; L.lua_tolstring.restype = S; L.luaL_openlibs.argtypes = [V]; L.luaL_loadstring.argtypes = [V, S]; L.lua_pcall.argtypes = [V, I, I, I]; L.lua_tolstring.argtypes = [V, I, V]
def lua(file, **g):
    s = L.luaL_newstate(); L.luaL_openlibs(s); c = "".join(f"{k}={q(v)!r}; " for k, v in g.items()) + f"assert(loadfile({q(file)!r}))(); io.stdout:flush()"
    if L.luaL_loadstring(s, c.encode()) or L.lua_pcall(s, 0, 0, 0): sys.exit("LUA ERROR " + str(L.lua_tolstring(s, -1, None)))
lua(os.path.join(T, "make_tables.lua"), TEMPLATE=os.path.join(W, "template"), OUT=W, LIB=os.path.join(P, "Source", "build_missions.lua"), KIND=KIND)
# the options without the list of modules on this PC and without its sound device IDs: many of DCS's own missions have both empty
import re; options = base.read("options").decode("utf-8"); a = options.index('["plugins"]'); e = options.index('-- end of ["plugins"]', a)
options = options[:a] + '["plugins"] = \n\t{\n\t}, ' + options[e:]; options = re.sub(r'= "\{[0-9A-Fa-f.\-]+\}\.\{[0-9A-Fa-f\-]+\}"', '= ""', options); assert "{0.0." not in options
out = os.path.join(P, "Missions", NAME)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    z.write(os.path.join(W, "mission"), "mission"); z.writestr("options", options); z.writestr("warehouses", base.read("warehouses")); z.writestr("theatre", "Caucasus")
    z.write(os.path.join(W, "dictionary"), "l10n/DEFAULT/dictionary"); z.write(os.path.join(W, "mapResource"), "l10n/DEFAULT/mapResource"); z.write(os.path.join(W, "Me163Intercept.lua"), "l10n/DEFAULT/Me163Intercept.lua")
    for f in ("Me163_briefing.jpg",): z.write(os.path.join(T, f), "l10n/DEFAULT/" + f)
with zipfile.ZipFile(out) as z: assert z.testzip() is None and set(base.namelist()) <= set(z.namelist()); print("MISSION", os.path.getsize(out), "bytes", z.namelist()); z.extractall(os.path.join(W, "readback"))
print("warehouses knows airfield 28:", b"[28]" in base.read("warehouses"))
lua(os.path.join(T, "check_intercept.lua"), DIR=os.path.join(W, "readback"), DCS=D, HERE=T, KIND=KIND)
