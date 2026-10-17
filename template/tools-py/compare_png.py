#!/usr/bin/env python3
"""Compare au pixel pres (en RVB) les PNG de meme nom de deux dossiers (scripts/fige.sh).
Usage : compare_png.py reference autre"""
import glob
import os
import sys

import numpy as np
from PIL import Image

total = 0
for f in sorted(glob.glob(os.path.join(sys.argv[1], "*.png"))):
    a = np.array(Image.open(f).convert("RGB"))
    b = np.array(Image.open(os.path.join(sys.argv[2], os.path.basename(f))).convert("RGB"))
    d = int((a != b).any(-1).sum())
    total += d
    if d:
        print(os.path.basename(f), d)
print("pixels differents au total :", total)
