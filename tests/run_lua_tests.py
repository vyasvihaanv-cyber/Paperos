import ctypes
import glob
import os
import sys

LUA_DLL_PATH = r"C:\Program Files\obs-studio\bin\64bit\lua51.dll"
PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
PLUGIN_DIR = os.path.join(PROJECT_ROOT, "paperos.koplugin").replace("\\", "/")
TESTS_DIR = os.path.join(PROJECT_ROOT, "tests").replace("\\", "/")


def init_lua():
    lua = ctypes.CDLL(LUA_DLL_PATH)
    lua.luaL_newstate.restype = ctypes.c_void_p
    lua.luaL_openlibs.argtypes = [ctypes.c_void_p]
    lua.luaL_loadfile.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
    lua.luaL_loadfile.restype = ctypes.c_int
    lua.luaL_loadstring.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
    lua.luaL_loadstring.restype = ctypes.c_int
    lua.lua_pcall.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int]
    lua.lua_pcall.restype = ctypes.c_int
    lua.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
    lua.lua_tolstring.restype = ctypes.c_char_p
    lua.lua_settop.argtypes = [ctypes.c_void_p, ctypes.c_int]
    lua.lua_close.argtypes = [ctypes.c_void_p]
    return lua


def pop_err(lua, L):
    msg = lua.lua_tolstring(L, -1, None)
    lua.lua_settop(L, -2)
    return msg.decode("utf-8", errors="replace") if msg else "<unknown lua error>"


def test_compile_all_lua(lua):
    lua_files = sorted(glob.glob(os.path.join(PROJECT_ROOT, "paperos.koplugin", "**", "*.lua"), recursive=True))
    assert lua_files, "No .lua files found under paperos.koplugin/"
    L = lua.luaL_newstate()
    lua.luaL_openlibs(L)
    try:
        for path in lua_files:
            rc = lua.luaL_loadfile(L, path.encode("utf-8"))
            if rc != 0:
                raise RuntimeError(f"Compile error in {path}: {pop_err(lua, L)}")
            lua.lua_settop(L, -2)
            rel = os.path.relpath(path, PROJECT_ROOT).replace("\\", "/")
            print(f"  [OK] compiled {rel}")
    finally:
        lua.lua_close(L)
    return len(lua_files)


def test_integration(lua):
    L = lua.luaL_newstate()
    lua.luaL_openlibs(L)
    try:
        script = (
            f'local mock = dofile("{TESTS_DIR}/koreader_mock.lua")\n'
            f'mock.run("{PLUGIN_DIR}")\n'
        )
        rc = lua.luaL_loadstring(L, script.encode("utf-8"))
        if rc != 0:
            raise RuntimeError(f"Load error: {pop_err(lua, L)}")
        rc2 = lua.lua_pcall(L, 0, 0, 0)
        if rc2 != 0:
            raise RuntimeError(f"Runtime error: {pop_err(lua, L)}")
    finally:
        lua.lua_close(L)


def main():
    if not os.path.exists(LUA_DLL_PATH):
        print(f"Missing Lua 5.1 DLL at {LUA_DLL_PATH}", file=sys.stderr)
        sys.exit(1)

    lua = init_lua()
    print("1. Compiling all paperos.koplugin Lua files...")
    count = test_compile_all_lua(lua)
    print(f"Compiled {count} Lua files cleanly.\n")

    print("2. Running KOReader widget invariant & integration tests...")
    test_integration(lua)


if __name__ == "__main__":
    main()
