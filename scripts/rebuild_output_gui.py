from pathlib import Path
import re
import tkinter as tk
from tkinter import filedialog, messagebox, simpledialog

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
OUTPUTS_DIR = ROOT / "outputs"
META_PATH = ROOT / "nios_image_meta.txt"
HEX_LINE = re.compile(r"^[0-9a-fA-F]+$")


def read_meta():
    meta = {}
    if META_PATH.exists():
        for raw in META_PATH.read_text(encoding="ascii", errors="ignore").splitlines():
            if "=" in raw:
                key, value = raw.split("=", 1)
                meta[key.strip()] = value.strip()
    return meta


def extract_pixels(text):
    pixels = []
    in_hex = False
    end_seen = False

    for raw_line in text.splitlines():
        line = raw_line.strip()
        if line == "BEGIN_HEX":
            in_hex = True
            continue
        if line.startswith("END_HEX"):
            end_seen = True
            break
        if in_hex and HEX_LINE.match(line) and len(line) % 2 == 0:
            pixels.extend(int(line[i : i + 2], 16) for i in range(0, len(line), 2))

    return pixels, end_seen


def ask_dimension(root, name, default_text):
    value = simpledialog.askinteger(
        "Thong so anh",
        f"Nhap {name}:",
        initialvalue=int(default_text) if default_text else None,
        minvalue=1,
        parent=root,
    )
    if value is None:
        raise RuntimeError("Da huy thao tac.")
    return value


def main():
    root = tk.Tk()
    root.withdraw()
    OUTPUTS_DIR.mkdir(exist_ok=True)

    meta = read_meta()
    log_path = filedialog.askopenfilename(
        title="Chon file console log da copy tu Nios II",
        initialdir=str(ROOT),
        initialfile="console_log.txt",
        filetypes=[("Text files", "*.txt;*.log"), ("All files", "*.*")],
    )
    if not log_path:
        return

    try:
        width = ask_dimension(root, "WIDTH", meta.get("WIDTH", ""))
        height = ask_dimension(root, "HEIGHT", meta.get("HEIGHT", ""))
        input_stem = Path(meta.get("INPUT_IMAGE", "filtered")).stem
        output_path = filedialog.asksaveasfilename(
            title="Luu anh output",
            initialdir=str(OUTPUTS_DIR),
            initialfile=f"{input_stem}_filtered.png",
            defaultextension=".png",
            filetypes=[("PNG image", "*.png"), ("All files", "*.*")],
        )
        if not output_path:
            return

        text = Path(log_path).read_text(encoding="utf-8", errors="ignore")
        pixels, end_seen = extract_pixels(text)
        total = width * height
        note = ""
        if len(pixels) > total:
            note = f"\nCanh bao: cat {len(pixels)} pixels xuong {total}."
            pixels = pixels[:total]
        elif len(pixels) < total:
            note = f"\nCanh bao: them 0 tu {len(pixels)} pixels len {total}."
            pixels.extend([0] * (total - len(pixels)))
        if not end_seen:
            note += "\nCanh bao: khong thay END_HEX trong log."

        image_data = np.array(pixels, dtype=np.uint8).reshape((height, width))
        Image.fromarray(image_data, mode="L").save(output_path)
        messagebox.showinfo("Da tao anh", f"Da luu: {output_path}{note}")
    except Exception as exc:
        messagebox.showerror("Loi", str(exc))


if __name__ == "__main__":
    main()
