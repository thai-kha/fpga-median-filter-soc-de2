import sys
from PIL import Image
import numpy as np

def to_hex(img_path, hex_path):
    img = Image.open(img_path).convert('L') # Convert to grayscale
    pixels = np.array(img).flatten()
    with open(hex_path, 'w') as f:
        for p in pixels:
            f.write(f"{p:02x}\n")
    print(f"Converted {img_path} to {hex_path} ({len(pixels)} pixels)")

def from_hex(hex_path, img_path, width, height):
    with open(hex_path, 'r') as f:
        hex_data = f.readlines()
    
    pixels = [int(line.strip(), 16) for line in hex_data if line.strip()]
    
    # Trim or pad if necessary (Verilog might produce slightly more pixels due to pipeline flush)
    total_pixels = width * height
    if len(pixels) > total_pixels:
        print(f"Warning: trimming {len(pixels)} pixels to {total_pixels}")
        pixels = pixels[:total_pixels]
    elif len(pixels) < total_pixels:
        print(f"Warning: padding {len(pixels)} pixels to {total_pixels}")
        pixels += [0] * (total_pixels - len(pixels))
        
    img_data = np.array(pixels, dtype=np.uint8).reshape((height, width))
    img = Image.fromarray(img_data)
    img.save(img_path)
    print(f"Saved {img_path} from {hex_path}")

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python image_processing.py to_hex <img_path> <hex_path>")
        print("       python image_processing.py from_hex <hex_path> <img_path> <width> <height>")
    else:
        mode = sys.argv[1]
        if mode == "to_hex":
            to_hex(sys.argv[2], sys.argv[3])
        elif mode == "from_hex":
            from_hex(sys.argv[2], sys.argv[3], int(sys.argv[4]), int(sys.argv[5]))
