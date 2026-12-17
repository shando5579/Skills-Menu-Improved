"""Runs one offline simulation against the mod scripts (no game needed).
Usage: python run_sim.py <pydeps with lupa> <Scripts dir> <sim file.lua>
The sim file stubs the UE4SS globals it needs and requires the mod's modules."""
import sys
sys.path.insert(0, sys.argv[1])
from lupa.lua54 import LuaRuntime
lua = LuaRuntime()
scripts = sys.argv[2].replace("\\", "/")
lua.execute('package.path = "%s/?.lua;" .. package.path' % scripts)
lua.execute(open(sys.argv[3], encoding="utf-8").read())
