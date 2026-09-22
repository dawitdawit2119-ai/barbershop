#!/usr/bin/env python3
"""Download real high-resolution barbershop photos from Unsplash for Kemekem demo fixtures."""
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT_DIRS = [
    ROOT / "scripts" / "fixtures" / "images",
    ROOT / "backend" / "src" / "main" / "resources" / "demo-media",
]

IMAGE_URLS = {
    "haircut-low-fade.jpg": "https://images.unsplash.com/photo-1622286342621-4bd786c2447c?auto=format&fit=crop&w=800&q=80",
    "haircut-beard-trim.jpg": "https://images.unsplash.com/photo-1621605815971-fbc98d665033?auto=format&fit=crop&w=800&q=80",
    "haircut-vip-groom.jpg": "https://images.unsplash.com/photo-1585747860715-2ba37e788b70?auto=format&fit=crop&w=800&q=80",
    "style-low-fade-crop.jpg": "https://images.unsplash.com/photo-1622286342621-4bd786c2447c?auto=format&fit=crop&w=800&q=80",
    "style-mid-fade.jpg": "https://images.unsplash.com/photo-1605497788044-5a32c7078486?auto=format&fit=crop&w=800&q=80",
    "style-taper-curly.jpg": "https://images.unsplash.com/photo-1519085360753-af0119f7cbe7?auto=format&fit=crop&w=800&q=80",
    "style-high-fade-quiff.jpg": "https://images.unsplash.com/photo-1599351431202-1e0f0137899a?auto=format&fit=crop&w=800&q=80",
    "style-skin-fade.jpg": "https://images.unsplash.com/photo-1605497788044-5a32c7078486?auto=format&fit=crop&w=800&q=80",
    "style-buzz-taper.jpg": "https://images.unsplash.com/photo-1567894340315-735d7c361db0?auto=format&fit=crop&w=800&q=80",
    "portfolio-dawit-1.jpg": "https://images.unsplash.com/photo-1585747860715-2ba37e788b70?auto=format&fit=crop&w=800&q=80",
    "portfolio-dawit-2.jpg": "https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=800&q=80",
    "portfolio-abel-1.jpg": "https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=800&q=80",
    "receipt-telebirr.jpg": "https://images.unsplash.com/photo-1556742049-0a67daf40954?auto=format&fit=crop&w=800&q=80",
}


def download_image(name: str, url: str) -> bytes:
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36"},
    )
    with urllib.request.urlopen(req, timeout=15) as response:
        return response.read()


def main() -> None:
    print("Downloading real barbershop photos from Unsplash...")
    downloaded = {}
    for filename, url in IMAGE_URLS.items():
        try:
            data = download_image(filename, url)
            downloaded[filename] = data
            print(f"  ✓ Downloaded {filename} ({len(data)} bytes)")
        except Exception as e:
            print(f"  ✗ Failed to download {filename}: {e}")

    for directory in OUT_DIRS:
        directory.mkdir(parents=True, exist_ok=True)
        for filename, data in downloaded.items():
            dest = directory / filename
            dest.write_bytes(data)
            print(f"  -> Saved {filename} to {dest}")


if __name__ == "__main__":
    main()
