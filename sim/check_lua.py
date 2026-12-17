"""Syntax-checks every mod script. Usage: python check_lua.py <pydeps with lupa> <Scripts dir>"""
import sys, glob, os
sys.path.insert(0, sys.argv[1])
from lupa.lua54 import LuaRuntime
lua = LuaRuntime()
check = lua.eval("function(src, name) local f, err = load(src, name) return err end")
bad = 0
for f in sorted(glob.glob(os.path.join(sys.argv[2], "*.lua"))):
    err = check(open(f, encoding="utf-8").read(), os.path.basename(f))
    if err:
        bad += 1
        print("FAIL " + str(err))
    else:
        print("OK   " + os.path.basename(f))
sys.exit(1 if bad else 0)
