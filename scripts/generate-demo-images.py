#!/usr/bin/env python3
"""Regenerate Kemekem demo JPEG fixtures for MinIO seeding."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT_DIRS = [
    ROOT / "scripts" / "fixtures" / "images",
    ROOT / "backend" / "src" / "main" / "resources" / "demo-media",
]

SPECS = [
    ("haircut-low-fade.jpg", "LOW FADE", "Samuel · Dawit", (28, 24, 20), (212, 175, 55)),
    ("haircut-beard-trim.jpg", "BEARD TRIM", "Samuel · Abel", (22, 28, 34), (180, 140, 90)),
    ("haircut-vip-groom.jpg", "VIP GROOM", "Samuel · Yonatan", (18, 18, 28), (200, 160, 80)),
    ("style-low-fade-crop.jpg", "Low Fade + Crop", "Style catalog", (32, 28, 24), (212, 175, 55)),
    ("style-mid-fade.jpg", "Mid Fade Clean", "Style catalog", (30, 32, 38), (170, 190, 210)),
    ("style-taper-curly.jpg", "Taper + Curls", "Style catalog", (36, 26, 22), (190, 120, 80)),
    ("style-high-fade-quiff.jpg", "High Fade Quiff", "Style catalog", (24, 24, 32), (220, 180, 100)),
    ("style-skin-fade.jpg", "Skin Fade Lineup", "Style catalog", (20, 20, 20), (230, 200, 120)),
    ("style-buzz-taper.jpg", "Buzz + Taper", "Style catalog", (28, 30, 28), (140, 180, 140)),
    ("portfolio-dawit-1.jpg", "Dawit Abera", "Portfolio", (26, 22, 18), (212, 175, 55)),
    ("portfolio-dawit-2.jpg", "Dawit · Fade", "Portfolio", (30, 26, 20), (190, 150, 70)),
    ("portfolio-abel-1.jpg", "Abel Tadesse", "Portfolio", (22, 26, 30), (120, 160, 200)),
    ("receipt-telebirr.jpg", "TELEBIRR", "Receipt · 450 ETB", (245, 248, 250), (0, 120, 80)),
]


def draw_card(path: Path, title: str, subtitle: str, bg, accent, size=(900, 1100)) -> None:
    img = Image.new("RGB", size, bg)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, size[0], 18], fill=accent)
    d.rectangle([0, size[1] - 18, size[0], size[1]], fill=accent)
    d.rectangle([40, 60, size[0] - 40, size[1] - 60], outline=accent, width=3)
    cx, cy = size[0] // 2, size[1] // 2 - 40
    d.ellipse([cx - 180, cy - 180, cx + 180, cy + 180], outline=accent, width=4)
    d.ellipse([cx - 90, cy - 90, cx + 90, cy + 90], fill=accent)
    try:
        font_lg = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 48)
        font_sm = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 26)
    except OSError:
        font_lg = ImageFont.load_default()
        font_sm = font_lg
    title_color = accent if bg[0] < 100 else (20, 20, 20)
    sub_color = (200, 200, 200) if bg[0] < 100 else (80, 80, 80)
    bbox = d.textbbox((0, 0), title, font=font_lg)
    tw = bbox[2] - bbox[0]
    d.text(((size[0] - tw) / 2, size[1] - 160), title, fill=title_color, font=font_lg)
    bbox = d.textbbox((0, 0), subtitle, font=font_sm)
    sw = bbox[2] - bbox[0]
    d.text(((size[0] - sw) / 2, size[1] - 95), subtitle, fill=sub_color, font=font_sm)
    d.text((56, 80), "KEMEKEM", fill=accent, font=font_sm)
    img.save(path, "JPEG", quality=88)


def main() -> None:
    for directory in OUT_DIRS:
        directory.mkdir(parents=True, exist_ok=True)
        for name, title, subtitle, bg, accent in SPECS:
            draw_card(directory / name, title, subtitle, bg, accent)
        print(f"wrote {len(SPECS)} images -> {directory}")


if __name__ == "__main__":
    main()
