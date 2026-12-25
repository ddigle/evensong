"""Which village this run makes: the oak village of R92 (every world made before R106 holds its cells), or with --near the one whose houses stand
round the square (near.py). In the environment, so that bake.py's worker processes know it too. Import it before the others."""
import os, sys

if "--near" in sys.argv: os.environ["EVENSONG_VILLAGE"] = "near"
NEAR = os.environ.get("EVENSONG_VILLAGE") == "near"
PRE = "near/"       # its own solids' names in the game: what is the same model at the same turn is the oak village's
