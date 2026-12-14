"""Build the two static UI faces from the original OFL variable fonts."""
from pathlib import Path

from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

HERE = Path(__file__).resolve().parent
for name, weight in (("manrope", 560), ("cinzel", 500)):
    with TTFont(HERE / "fonts" / f"{name}.ttf", recalcTimestamp=False) as source:
        instance = instantiateVariableFont(source, {"wght": weight})
        # Preserve the original build's OpenType timestamp for reproducibility.
        instance["head"].modified = 3880018659
        instance.save(HERE.parents[1] / "game" / "ui" / f"{name}.ttf")
