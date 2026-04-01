#!/usr/bin/env python3
"""Process Poke creature PNGs: remove black background, crop to creature, resize to square."""

from PIL import Image
import os

RESOURCES_DIR = os.path.expanduser(
    "./Flowpoke/Resources"
)

ASSETS = [
    "poke-resting.png",
    "poke-lightfocus.png",
    "poke-deepflow.png",
    "poke-disturbed.png",
    "poke-brokenflow.png",
]

TARGET_SIZE = 512
DARK_THRESHOLD = 90      # RGB sum below this = fully transparent
SOFT_THRESHOLD = 150     # RGB sum between dark and soft = partial transparency

for name in ASSETS:
    path = os.path.join(RESOURCES_DIR, name)
    print(f"Processing {name}...")

    img = Image.open(path).convert("RGBA")
    pixels = img.load()
    w, h = img.size

    # Remove black background with soft edges
    for y in range(h):
        for x in range(w):
            r, g, b, a = pixels[x, y]
            rgb_sum = r + g + b

            if rgb_sum < DARK_THRESHOLD:
                pixels[x, y] = (r, g, b, 0)
            elif rgb_sum < SOFT_THRESHOLD:
                alpha = int((rgb_sum - DARK_THRESHOLD) / (SOFT_THRESHOLD - DARK_THRESHOLD) * 255)
                pixels[x, y] = (r, g, b, min(alpha, a))

    # Find bounding box of non-transparent pixels
    bbox = img.getbbox()
    if bbox is None:
        print(f"  WARNING: Image is fully transparent after processing!")
        continue

    # Add padding (5% of larger dimension)
    bx1, by1, bx2, by2 = bbox
    bw = bx2 - bx1
    bh = by2 - by1
    pad = int(max(bw, bh) * 0.05)
    bx1 = max(0, bx1 - pad)
    by1 = max(0, by1 - pad)
    bx2 = min(w, bx2 + pad)
    by2 = min(h, by2 + pad)

    # Crop
    img = img.crop((bx1, by1, bx2, by2))

    # Make square
    cw, ch = img.size
    max_dim = max(cw, ch)
    square = Image.new("RGBA", (max_dim, max_dim), (0, 0, 0, 0))
    paste_x = (max_dim - cw) // 2
    paste_y = (max_dim - ch) // 2
    square.paste(img, (paste_x, paste_y))

    # Resize to target
    square = square.resize((TARGET_SIZE, TARGET_SIZE), Image.LANCZOS)

    # Save
    square.save(path)
    print(f"  Saved {TARGET_SIZE}x{TARGET_SIZE} RGBA")

print("\nDone! All assets processed.")
