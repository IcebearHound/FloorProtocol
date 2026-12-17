"""Offline fitting for dev/bake_cast_detail.gd. No third-party runtime code."""
import json
from pathlib import Path
import sys

import numpy as np

from geometry import Fit
import groom
import portrait
import hood
import tailor


def bake(folder):
    sources = json.loads((folder / "models.json").read_text(encoding="utf-8"))
    here = Path(__file__).parent
    profiles = json.loads((here / "fits.json").read_text(encoding="utf-8"))
    with np.load(here / "anatomy.npz") as archive:
        heads = dict(archive)
    caps = {k: groom.Scalp(heads[k]) for k in "FM"}
    for key, src in sources.items():
        fit = Fit(key, profiles[key], src["joints"])
        parts = [tailor.body(fit, src, heads), portrait.face(fit, heads)]
        sex = 'F' if fit.female else 'M'
        if fit.params["style"] == "hood":
            parts.append(hood.hood(fit, parts[1]))
        elif fit.params["style"] != "bare":
            comb = groom.Comb(fit, caps[sex])
            comb.roots(heads[sex], parts[1])
            parts.append(comb.finish())
        with (folder / (key + ".bin")).open("wb") as out:
            # The two central vertices of the real upper and lower lip.
            seam = heads[sex + '_lips'][[0, 40]]
            parts[1].p[seam].mean(0).astype('<f4').tofile(out)
            for part in parts:
                part.write(out)


if __name__ == "__main__":
    bake(Path(sys.argv[1]))
