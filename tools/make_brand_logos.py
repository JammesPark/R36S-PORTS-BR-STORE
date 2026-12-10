#!/usr/bin/env python3
"""Gera as imagens da loja a partir do WebP oficial transparente."""
from pathlib import Path
from shutil import copyfile

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE_REL = Path("tools/brand/logo_principal_aprovada.webp")
VARIANTS = {
    "logo_header.png": (140, 40, 2),
    "logo_menu.png": (218, 74, 4),
    "logo_about.png": (132, 86, 2),
    "logo_splash.png": (252, 170, 5),
    "logo_profile.png": (120, 120, 2),
    "logo_splash_hd.png": (756, 510, 12),
}
THEME_LOGOS = ("logo_header.png", "logo_menu.png", "logo_about.png", "logo_splash.png")
FORCE = ("forcejedi", "forcesith")
LEGACY = ("default", "neongrid", "wiiblue", "pastel")
LAUNCHER = {"logo.png": (128, 128, 5), "cover.png": (640, 480, 8), "fanart.png": (640, 480, 28)}


def official_art(root=ROOT):
    with Image.open(root / SOURCE_REL) as source:
        if source.mode != "RGBA" or source.size != (1448, 1086):
            raise ValueError("Fonte RGBA aprovada ausente ou inválida")
        # Enquadramento das seis prévias aprovadas. O limiar só localiza a
        # marca no canvas original. Os pixels e o alfa vêm da própria fonte.
        bounds = source.getchannel("A").point(lambda a: 255 if a > 32 else 0).getbbox()
        if not bounds:
            raise ValueError("Logo oficial vazia")
        left, top, right, bottom = bounds
        return source.crop((max(0, left-3), max(0, top-3),
                            min(source.width, right+3), min(source.height, bottom+3)))


def fit(source, width, height, padding):
    image = source.copy()
    image.thumbnail((width - 2*padding, height - 2*padding), Image.Resampling.LANCZOS, reducing_gap=None)
    canvas = Image.new("RGBA", (width, height))
    canvas.alpha_composite(image, ((width-image.width)//2, (height-image.height)//2))
    return canvas


def build(root=ROOT):
    art = official_art(root)
    shared = root / "src/assets/logo"
    shared.mkdir(parents=True, exist_ok=True)
    for name, dimensions in VARIANTS.items():
        fit(art, *dimensions).save(shared / name, optimize=True)

    folders = [root / "src/themes" / name for name in ("voltage", *FORCE)]
    folders += [root / "src/theme_updates" / name for name in LEGACY]
    folders += [root / "tools/theme_packages" / name for name in (*FORCE, *LEGACY)]
    for folder in folders:
        if (folder / "theme.json").is_file():
            for name in THEME_LOGOS:
                copyfile(shared / name, folder / name)

    launcher = root / "port/r36sportsbrstore"
    if not launcher.is_dir():
        raise ValueError("Diretório oficial ausente; não gerar imagens em outro canal")
    launcher.mkdir(parents=True, exist_ok=True)
    for name, dimensions in LAUNCHER.items():
        fit(art, *dimensions).save(launcher / name, optimize=True)


def main():
    build()


if __name__ == "__main__":
    main()
