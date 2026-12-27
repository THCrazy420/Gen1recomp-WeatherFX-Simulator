import ctypes,sys,os
from pathlib import Path
os.environ.setdefault("WEATHER_FX_SOURCE_ROOT",str(Path(__file__).resolve().parents[1]))
l=ctypes.CDLL('liblua5.4.so.0')
l.luaL_newstate.restype=ctypes.c_void_p
l.luaL_openlibs.argtypes=[ctypes.c_void_p]
l.luaL_dofile=l.luaL_dofile if hasattr(l,'luaL_dofile') else None
l.luaL_loadfilex.argtypes=[ctypes.c_void_p,ctypes.c_char_p,ctypes.c_char_p]
l.luaL_loadfilex.restype=ctypes.c_int
l.lua_pcallk.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_void_p]
l.lua_pcallk.restype=ctypes.c_int
l.lua_tolstring.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_void_p]
l.lua_tolstring.restype=ctypes.c_char_p
l.lua_close.argtypes=[ctypes.c_void_p]
L=l.luaL_newstate();l.luaL_openlibs(L)
try:
 for p in sys.argv[1:]:
  err=l.luaL_loadfilex(L,p.encode(),None) or l.lua_pcallk(L,0,0,0,0,None)
  if err:raise RuntimeError(l.lua_tolstring(L,-1,None).decode())
  print('Lua functional test PASS',p)
finally:l.lua_close(L)
