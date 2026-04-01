#!/usr/bin/env python3
"""Generate 5 Poke creature expression PNGs using Gemini multi-turn chat for character consistency."""

import os
import sys

# Load env
env_path = os.path.expanduser("~/.env")
if os.path.exists(env_path):
    with open(env_path) as f:
        for line in f:
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                key, val = line.split("=", 1)
                os.environ[key.strip()] = val.strip().strip('"').strip("'")

from google import genai
from google.genai import types
from PIL import Image

OUTPUT_DIR = os.path.expanduser(
    "./Flowpoke/Resources"
)
REFERENCE_IMAGE = os.path.expanduser(
    "./plans/poke-3.png"
)

client = genai.Client(api_key=os.environ["GEMINI_API_KEY"])

# Use multi-turn chat for character consistency
chat = client.chats.create(
    model="gemini-2.5-flash-image",
    config=types.GenerateContentConfig(
        response_modalities=["TEXT", "IMAGE"],
    ),
)

# Load the reference image
ref_img = Image.open(REFERENCE_IMAGE)

expressions = [
    (
        "poke-resting",
        "Looking at the reference image: I need you to draw JUST the creature (the white cloud blob character) WITHOUT any orb/bubble around it. Draw it on a SOLID BLACK background (#000000). The creature is in RESTING state: calm content expression, gentle smile, relaxed half-open eyes, soft rosy cheeks. Simple kawaii mofusand style. White/cream colored puffy cloud body. Centered. No other objects.",
    ),
    (
        "poke-lightfocus",
        "Same exact character as before, same style, same body shape. But now in LIGHT FOCUS state: happy alert expression, eyes wide open and bright, enthusiastic small smile, slightly perked up posture. On solid black background. Just the creature, no orb.",
    ),
    (
        "poke-deepflow",
        "Same exact character, same style. Now in DEEP FLOW state: eyes peacefully closed (curved crescent shapes), serene blissful expression, very gentle content smile, relaxed posture. On solid black background. Just the creature, no orb.",
    ),
    (
        "poke-disturbed",
        "Same exact character, same style. Now in DISTURBED state: worried expression, eyes wide with concern, slight frown or open mouth of surprise, eyebrows raised. On solid black background. Just the creature, no orb.",
    ),
    (
        "poke-brokenflow",
        "Same exact character, same style. Now in BROKEN FLOW state: distressed expression, very sad/upset eyes (maybe teary), hands/arms raised in worry, obvious frown, droopy posture. On solid black background. Just the creature, no orb.",
    ),
]

# First message includes the reference image
print(f"Generating {len(expressions)} Poke expressions...")
print(f"Output directory: {OUTPUT_DIR}")
print()

for i, (name, prompt) in enumerate(expressions):
    print(f"[{i+1}/{len(expressions)}] Generating {name}...")
    try:
        if i == 0:
            # First message: include reference image for style matching
            response = chat.send_message([prompt, ref_img])
        else:
            # Subsequent: chat context maintains character consistency
            response = chat.send_message(prompt)

        # Save the image
        saved = False
        for part in response.parts:
            if part.text:
                print(f"  Model says: {part.text[:100]}")
            elif part.inline_data:
                img = part.as_image()
                output_path = os.path.join(OUTPUT_DIR, f"{name}.png")
                img.save(output_path)
                print(f"  Saved: {output_path}")
                # Check dimensions
                print(f"  Size: {img.size[0]}x{img.size[1]}")
                saved = True

        if not saved:
            print(f"  WARNING: No image generated for {name}")

    except Exception as e:
        print(f"  ERROR: {e}")

print()
print("Done! Check the output files.")
