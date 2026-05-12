import argparse
import re
from pathlib import Path

import numpy as np
from PIL import Image


HEX_LINE = re.compile(r"^[0-9a-fA-F]+$")


def parse_args():
    parser = argparse.ArgumentParser(
        description="Convert Nios II console hex output to a grayscale image."
    )
    parser.add_argument("console_log", help="Text log copied from the Nios II console")
    parser.add_argument("output_image", help="Output image path")
    parser.add_argument("width", type=int, help="Image width")
    parser.add_argument("height", type=int, help="Image height")
    return parser.parse_args()


def extract_pixels(text):
    pixels = []
    in_hex = False

    for raw_line in text.splitlines():
        line = raw_line.strip()

        if line == "BEGIN_HEX":
            in_hex = True
            continue
        if line.startswith("END_HEX"):
            break
        if not in_hex:
            continue

        if HEX_LINE.match(line) and len(line) % 2 == 0:
            pixels.extend(int(line[i : i + 2], 16) for i in range(0, len(line), 2))

    return pixels


def main():
    args = parse_args()
    total = args.width * args.height
    text = Path(args.console_log).read_text(encoding="utf-8", errors="ignore")
    pixels = extract_pixels(text)

    if len(pixels) > total:
        print(f"Warning: trimming {len(pixels)} pixels to {total}")
        pixels = pixels[:total]
    elif len(pixels) < total:
        print(f"Warning: padding {len(pixels)} pixels to {total}")
        pixels.extend([0] * (total - len(pixels)))

    image_data = np.array(pixels, dtype=np.uint8).reshape((args.height, args.width))
    Image.fromarray(image_data, mode="L").save(args.output_image)
    print(f"Saved {args.output_image}")


if __name__ == "__main__":
    main()
