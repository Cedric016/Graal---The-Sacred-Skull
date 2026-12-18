"""Icône Windows du jeu, à partir de graal_icon.png.

Recadre le crâne au carré (l'image a de larges bords vides), efface le voile presque
transparent autour, et écrit graal_icon.ico avec toutes les tailles utilisées par Windows.

Utilisation : python tools/preparer_icone.py
"""

from pathlib import Path

from PIL import Image

LOGOS = Path(__file__).resolve().parent.parent / "assets/images/logos"
TAILLES = [16, 24, 32, 48, 64, 128, 256]
MARGE = 0.03

im = Image.open(LOGOS / "graal_icon.png").convert("RGBA")
im.putalpha(im.getchannel("A").point(lambda v: 0 if v < 41 else 255 if v > 230 else v))
crane = im.crop(im.getchannel("A").getbbox())
cote = round(max(crane.size) * (1 + 2 * MARGE))
carre = Image.new("RGBA", (cote, cote))
carre.paste(crane, ((cote - crane.width) // 2, (cote - crane.height) // 2))
versions = [carre.resize((t, t), Image.LANCZOS) for t in TAILLES]
versions[-1].save(LOGOS / "graal_icon.ico", sizes=[(t, t) for t in TAILLES], append_images=versions[:-1])
print("OK : graal_icon.ico", TAILLES)
