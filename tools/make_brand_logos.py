#!/usr/bin/env python3
"""Gera as variantes da logo aprovada em todos os temas sem distorção.

A fonte WebP RGBA compacta, incluída neste repositório, deriva da arte
aprovada pelo projeto R36SPORTSBR STORE. Não altera logos de desenvolvedor.
Executado pelo build e pela publicação de temas Force Nexus.
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "tools" / "brand" / "logo_oficial_cloud.webp"

def fit(src, width, height, padding=0, vertical_offset=0):
    """Letterbox RGBA com reamostragem de qualidade; preserva proporções."""
    canvas = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    image = src.copy()
    avail_w = max(1, width - 2 * padding)
    avail_h = max(1, height - 2 * padding)
    image.thumbnail((avail_w, avail_h), Image.Resampling.LANCZOS)
    x = (width - image.width) // 2
    y = (height - image.height) // 2 + vertical_offset
    y = min(max(0, y), height - image.height)
    canvas.alpha_composite(image, (x, y))
    return canvas

def build(root=ROOT):
    p = root / "tools" / "brand" / "logo_oficial_cloud.webp"
    if not p.is_file():
        raise FileNotFoundError("Falta o arquivo-fonte da logo aprovada: " + str(p))
    logo = Image.open(p).convert("RGBA")
    if logo.width < 400 or logo.height < 100:
        raise ValueError("Imagem-fonte muito pequena")
    # A pequena marca do cabeçalho usa o ícone: o lettering completo é ilegível
    # em 46x32 na tela 640x480. O nome aparece ao lado no cabeçalho.
    icon = logo.crop((0, 0, int(logo.width * 0.31), logo.height))
    variants = {
        "logo_header.png": fit(icon, 46, 32, padding=0),
        "logo_menu.png": fit(logo, 218, 74, padding=2),
        "logo_about.png": fit(logo, 132, 62, padding=1),
        "logo_splash.png": fit(logo, 252, 170, padding=2),
    }
    theme_folders = [root / "game" / "themes" / n for n in
                     ("default", "neongrid", "wiiblue", "pastel", "forcejedi")]
    theme_folders += [root / "theme_packages" / n for n in ("forcejedi", "forcesith")]
    theme_folders += [root / "game" / "assets" / "logo"]
    for folder in theme_folders:
        folder.mkdir(parents=True, exist_ok=True)
        for name, image in variants.items():
            image.save(folder / name, "PNG", optimize=True)
    icon_large = fit(icon, 128, 128, padding=1)
    icon_large.save(root / "r36sportsbrstore" / "logo.png", "PNG", optimize=True)
    print("Logo aprovada: todas as variantes PNG RGBA geradas em",
          len(theme_folders), "diretorios, sem substituir a logo do desenvolvedor")
    return variants

def main():
    build()

if __name__ == "__main__":
    main()

