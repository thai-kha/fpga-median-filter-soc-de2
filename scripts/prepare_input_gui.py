from pathlib import Path
import tkinter as tk
from tkinter import filedialog, messagebox, simpledialog

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
IMAGES_DIR = ROOT / "images"
STREAM_PATH = ROOT / "nios_input_stream.txt"
META_PATH = ROOT / "nios_image_meta.txt"
MAX_PIXELS = 0x40000
BYTES_PER_LINE = 64


def parse_resize(value):
    value = value.strip().lower()
    if not value:
        return None
    if "x" not in value:
        raise ValueError("Nhap dang WIDTHxHEIGHT, vi du 225x225.")
    w_text, h_text = value.split("x", 1)
    width = int(w_text.strip())
    height = int(h_text.strip())
    if width <= 0 or height <= 0:
        raise ValueError("WIDTH va HEIGHT phai lon hon 0.")
    return width, height


def build_stream(image):
    width, height = image.size
    pixels = list(image.getdata())
    lines = [f"WIDTH {width}", f"HEIGHT {height}", "BEGIN_INPUT"]
    for start in range(0, len(pixels), BYTES_PER_LINE):
        chunk = pixels[start : start + BYTES_PER_LINE]
        lines.append("".join(f"{p:02x}" for p in chunk))
    lines.append("END_INPUT")
    return width, height, pixels, lines


def main():
    root = tk.Tk()
    root.withdraw()

    image_path = filedialog.askopenfilename(
        title="Chon anh trong folder images",
        initialdir=str(IMAGES_DIR),
        filetypes=[
            ("Image files", "*.png;*.jpg;*.jpeg;*.bmp;*.tif;*.tiff"),
            ("All files", "*.*"),
        ],
    )
    if not image_path:
        return

    resize_text = simpledialog.askstring(
        "Resize tuy chon",
        "Nhap WIDTHxHEIGHT neu muon resize, de trong neu giu kich thuoc goc:",
        initialvalue="",
    )
    if resize_text is None:
        return

    try:
        resize_to = parse_resize(resize_text)
        image = Image.open(image_path).convert("L")
        if resize_to is not None:
            image = image.resize(resize_to, Image.Resampling.LANCZOS)

        width, height, pixels, lines = build_stream(image)
        total = width * height
        if total > MAX_PIXELS:
            messagebox.showerror(
                "Anh qua lon",
                f"Anh {width}x{height} = {total} pixels, vuot gioi han {MAX_PIXELS}.",
            )
            return

        stream_text = "\n".join(lines) + "\n"
        STREAM_PATH.write_text(stream_text, encoding="ascii")
        META_PATH.write_text(
            "\n".join(
                [
                    f"INPUT_IMAGE={Path(image_path).name}",
                    f"WIDTH={width}",
                    f"HEIGHT={height}",
                    f"PIXELS={len(pixels)}",
                ]
            )
            + "\n",
            encoding="ascii",
        )

        copied = True
        try:
            root.clipboard_clear()
            root.clipboard_append(stream_text)
            root.update()
        except Exception:
            copied = False

        msg = (
            f"Da tao stream: {width}x{height}, {len(pixels)} pixels\n"
            f"File: {STREAM_PATH}\n"
            f"Meta: {META_PATH}\n\n"
        )
        msg += "Da copy stream vao clipboard. Sang Nios II Console va Paste." if copied else "Khong copy duoc vao clipboard. Hay mo file stream va copy tay."
        messagebox.showinfo("San sang paste vao Nios II", msg)
    except Exception as exc:
        messagebox.showerror("Loi", str(exc))


if __name__ == "__main__":
    main()
