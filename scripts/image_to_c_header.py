import argparse
from pathlib import Path

from PIL import Image


def parse_args():
    parser = argparse.ArgumentParser(
        description="Convert an image to a C header for the Nios II median demo."
    )
    parser.add_argument("input_image", help="Input image path")
    parser.add_argument("output_header", help="Output generated_image.h path")
    parser.add_argument("--width", type=int, default=None, help="Optional resize width")
    parser.add_argument("--height", type=int, default=None, help="Optional resize height")
    return parser.parse_args()


def format_array(values, per_line=16):
    lines = []
    for i in range(0, len(values), per_line):
        chunk = values[i : i + per_line]
        lines.append("    " + ", ".join(f"0x{v:02x}" for v in chunk))
    return ",\n".join(lines)


def main():
    args = parse_args()
    image = Image.open(args.input_image).convert("L")

    if args.width is not None or args.height is not None:
        if args.width is None or args.height is None:
            raise SystemExit("Use both --width and --height when resizing.")
        image = image.resize((args.width, args.height), Image.Resampling.LANCZOS)

    width, height = image.size
    pixels = list(image.getdata())

    header = f"""#ifndef GENERATED_IMAGE_H
#define GENERATED_IMAGE_H

#define GENERATED_IMAGE_WIDTH {width}u
#define GENERATED_IMAGE_HEIGHT {height}u
#define GENERATED_IMAGE_PIXELS {len(pixels)}u

static const unsigned char generated_image[GENERATED_IMAGE_PIXELS] = {{
{format_array(pixels)}
}};

#endif
"""

    output = Path(args.output_header)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(header, encoding="ascii")
    print(f"Wrote {output} ({width}x{height}, {len(pixels)} pixels)")


if __name__ == "__main__":
    main()
