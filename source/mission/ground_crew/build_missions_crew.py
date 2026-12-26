# F10 menu in both missions, and a third one with the engine off. Reads 0.3.17's missions, writes to Work_CT4/Missions.  python -I
import ctypes as C, os, sys, zipfile, difflib
R = "PROJECT/"; H = R + "Work_CT4/Source/"; B = R + "Base_0317/Me-163B/Missions/quickStart/"; LIB = R + "Base_0317/Source/build_missions.lua"; D = "C:/Program Files/Eagle Dynamics/DCS World"
os.add_dll_directory(D + "/bin"); L = C.CDLL(D + "/bin/lua.dll"); V, I, S = C.c_void_p, C.c_int, C.c_char_p
L.luaL_newstate.restype = V; L.lua_tolstring.restype = S; L.luaL_openlibs.argtypes = [V]; L.luaL_loadstring.argtypes = [V, S]; L.lua_pcall.argtypes = [V, I, I, I]; L.lua_tolstring.argtypes = [V, I, V]
def lua(f, **g):
    t = L.luaL_newstate(); L.luaL_openlibs(t); c = "".join(f"{k}={v!r}; " for k, v in g.items()) + f"assert(loadfile({f!r}))(); io.stdout:flush()"
    if L.luaL_loadstring(t, c.encode()) or L.lua_pcall(t, 0, 0, 0): sys.exit("LUA ERROR " + str(L.lua_tolstring(t, -1, None)))
def cold(s):
    def rep(a, b):
        nonlocal s; assert s.count(a) == 1, (s.count(a), a); s = s.replace(a, b)
    a = s.index("      text = '1. ' .. BIG"); b = s.index("    { id = 2,")
    s = s[:a] + "      text = '1. GROUND CREW\\nRadio menu (\\\\), F10 Other: Request ground crew.\\nWait for \"Clear to start\", then start the engine:\\nRight Shift + Home.' },\n" + s[b:]
    rep("ready or s.t > 25 or", "ready or engine and s.t > 12 or")
    rep("'2. TAKE-OFF, WHEN YOU ARE READY\\n'", "'2. TAKE-OFF, WHEN YOU ARE READY\\nF10 Other: Disconnect ground crew.\\n'")
    return s
for kind, src, name in (("C-130", "Me163 Transport Intercept.miz", "Me163 Transport Intercept.miz"), ("B-17G", "Me163 Bomber Intercept.miz", "Me163 Bomber Intercept.miz"), ("cold", "Me163 Transport Intercept.miz", "Me163 Ground Crew Start.miz")):
    W = R + "Work_CT4/tmp/" + kind; z0 = zipfile.ZipFile(B + src); z0.extractall(W + "/in"); lua(H + "crew_tables.lua", IN=W + "/in", OUT=W, LIB=LIB, KIND=kind)
    new = {n: z0.read(n) for n in z0.namelist()}; k = "l10n/DEFAULT/"
    for n, p in (("mission", "mission"), (k + "mapResource", "mapResource")) + (((k + "dictionary", "dictionary"), ("warehouses", "warehouses")) if kind == "cold" else ()): new[n] = open(f"{W}/{p}", "rb").read()
    new[k + "Me163CrewMenu.lua"] = open(H + "Me163CrewMenu.lua", "rb").read()
    if kind == "cold": new[k + "Me163Intercept.lua"] = cold(new[k + "Me163Intercept.lua"].decode()).encode()
    out = R + "Work_CT4/Missions/" + name
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for n, b in new.items(): z.writestr(n, b)
    with zipfile.ZipFile(out) as z: assert z.testzip() is None and {n: z.read(n) for n in z.namelist()} == new; z.extractall(W + "/back")
    print("==", name, os.path.getsize(out), "bytes; parts changed:", [n for n in new if n not in z0.namelist() or z0.read(n) != new[n]])
    for n in ("mission", "warehouses"):
        a, b = z0.read(n).decode().replace("\r", "").split("\n"), new[n].decode().replace("\r", "").split("\n"); print("  lines of", n, "removed or altered:", [x[2:].strip() for x in difflib.ndiff(a, b) if x.startswith("- ")][:12] if a != b else [])
    lua(H + "check_missions_crew.lua", DIR=W + "/back", LIB=LIB, KIND=kind)
    lua(R + ("Base_0317/Source/intercept/check_intercept.lua" if kind != "cold" else "Work_CT4/Source/check_cold.lua"), DIR=W + "/back", DCS=D, HERE=R + "Base_0317/Source/intercept", KIND="C-130" if kind == "cold" else kind)
