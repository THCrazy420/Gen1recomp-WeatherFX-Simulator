import ctypes,sys,pathlib
lib=ctypes.CDLL('liblua5.4.so.0')
lib.luaL_newstate.restype=ctypes.c_void_p
lib.luaL_loadbufferx.argtypes=[ctypes.c_void_p,ctypes.c_char_p,ctypes.c_size_t,ctypes.c_char_p,ctypes.c_char_p]
lib.luaL_loadbufferx.restype=ctypes.c_int
lib.lua_tolstring.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.POINTER(ctypes.c_size_t)]
lib.lua_tolstring.restype=ctypes.c_char_p
lib.lua_close.argtypes=[ctypes.c_void_p]
for filename in sys.argv[1:]:
 state=lib.luaL_newstate()
 data=pathlib.Path(filename).read_bytes()
 status=lib.luaL_loadbufferx(state,data,len(data),filename.encode(),None)
 if status:
  msg=lib.lua_tolstring(state,-1,None)
  print('FAIL',filename, msg)
  sys.exit(1)
 print('PASS',filename,len(data),'bytes')
 lib.lua_close(state)
