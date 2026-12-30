"""Deterministic completion command for the Vim regression tests."""

import sys
import time

text = sys.stdin.read()
time.sleep(float(sys.argv[1]))
if sys.argv[2] == "context":
  sys.stdout.write(text)
else:
  sys.stdout.write(sys.argv[2])
sys.stdout.flush()
sys.exit(int(sys.argv[3]))
