import argparse
import queue
import re
import subprocess
import threading
import time
from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_ALTERA = Path(r"C:\altera\13.0sp1")
DEFAULT_ELF = ROOT / "software" / "Median" / "Median.elf"
HEX_BYTE = re.compile(r"^[0-9a-fA-F]{2}$")
HEX_LINE = re.compile(r"^[0-9a-fA-F]+$")


def parse_args():
    parser = argparse.ArgumentParser(
        description="Send an image to the Nios II median app over JTAG UART and rebuild the output image."
    )
    parser.add_argument("input_image", help="Input image path")
    parser.add_argument("output_image", help="Output filtered image path")
    parser.add_argument("--width", type=int, default=None, help="Optional resize width")
    parser.add_argument("--height", type=int, default=None, help="Optional resize height")
    parser.add_argument("--altera-root", default=str(DEFAULT_ALTERA), help="Quartus/Nios II root")
    parser.add_argument("--elf", default=str(DEFAULT_ELF), help="Nios II ELF to download")
    parser.add_argument("--no-download", action="store_true", help="Do not run nios2-download first")
    parser.add_argument("--log", default=str(ROOT / "console_log.txt"), help="Console log output path")
    parser.add_argument("--stream-out", default=str(ROOT / "nios_input_stream.txt"), help="Saved stream file")
    parser.add_argument("--timeout", type=float, default=900.0, help="Seconds to wait for END_HEX")
    parser.add_argument("--startup-wait", type=float, default=5.0, help="Seconds to wait for SRAM_OK before sending input")
    parser.add_argument("--chunk-size", type=int, default=512, help="Flush terminal input after this many lines")
    parser.add_argument("--send-delay", type=float, default=0.01, help="Seconds to wait after each flushed input chunk")
    parser.add_argument("--input-line-bytes", type=int, default=64, help="Input bytes packed into each hex line")
    return parser.parse_args()


def tool_path(altera_root, *parts):
    path = Path(altera_root).joinpath(*parts)
    return str(path)


def require_file(path, description):
    path = Path(path)
    if not path.exists():
        raise SystemExit(f"Cannot find {description}: {path}")
    return str(path)


def windows_mixed_path(path):
    return str(Path(path).resolve()).replace("\\", "/")


def command_shell_path(altera_root):
    return require_file(
        Path(altera_root) / "nios2eds" / "Nios II Command Shell.bat",
        "Nios II Command Shell",
    )


def load_image(path, width, height):
    image = Image.open(path).convert("L")
    if width is not None or height is not None:
        if width is None or height is None:
            raise SystemExit("Use both --width and --height when resizing.")
        image = image.resize((width, height), Image.Resampling.LANCZOS)
    return image


def build_stream(image, input_line_bytes):
    if input_line_bytes <= 0:
        raise SystemExit("--input-line-bytes must be positive.")

    width, height = image.size
    pixels = list(image.getdata())
    lines = [f"WIDTH {width}", f"HEIGHT {height}", "BEGIN_INPUT"]
    for start in range(0, len(pixels), input_line_bytes):
        chunk = pixels[start : start + input_line_bytes]
        lines.append("".join(f"{p:02x}" for p in chunk))
    lines.append("END_INPUT")
    return width, height, lines


def reader_thread(proc, out_queue):
    for line in proc.stdout:
        out_queue.put(line)
    out_queue.put(None)


def maybe_download_elf(args):
    if args.no_download:
        return

    shell_bat = command_shell_path(args.altera_root)
    elf = require_file(args.elf, "Nios II ELF")
    print(f"Downloading ELF: {args.elf}")
    subprocess.check_call(
        ["cmd.exe", "/c", shell_bat, "nios2-download", "-g", windows_mixed_path(elf)],
        cwd=str(ROOT),
    )


def collect_available(out_queue, log_lines, echo=True):
    saw_lines = []
    while True:
        try:
            line = out_queue.get_nowait()
        except queue.Empty:
            return saw_lines

        if line is None:
            return saw_lines

        log_lines.append(line)
        saw_lines.append(line)
        stripped = line.strip()
        if echo and stripped:
            print(stripped)


def wait_for_startup(proc, out_queue, log_lines, args):
    startup_deadline = time.time() + args.startup_wait
    while time.time() < startup_deadline:
        collect_available(out_queue, log_lines)
        if any("SRAM_OK" in line for line in log_lines):
            return
        if proc.poll() is not None:
            collect_available(out_queue, log_lines)
            raise SystemExit(
                "nios2-terminal exited before input could be sent.\n"
                + "".join(log_lines[-20:])
            )
        time.sleep(0.05)

    print("Did not see SRAM_OK yet; sending input anyway.")


def send_stream(proc, out_queue, log_lines, args, stream_lines):
    total = len(stream_lines)
    print(f"Sending input stream: {total} lines")

    try:
        for start in range(0, total, args.chunk_size):
            if proc.poll() is not None:
                collect_available(out_queue, log_lines)
                raise SystemExit(
                    "nios2-terminal exited while input was being sent.\n"
                    + "".join(log_lines[-20:])
                )

            end = min(start + args.chunk_size, total)
            proc.stdin.write("".join(line + "\n" for line in stream_lines[start:end]))
            proc.stdin.flush()
            collect_available(out_queue, log_lines)

            if end == total or end <= args.chunk_size or end % (args.chunk_size * 10) == 0:
                print(f"Sent {end}/{total} input lines")

            if args.send_delay > 0.0:
                time.sleep(args.send_delay)
    except OSError as exc:
        collect_available(out_queue, log_lines)
        raise SystemExit(
            f"Could not write to nios2-terminal stdin: {exc}\n"
            "The terminal process probably exited early. Last console lines:\n"
            + "".join(log_lines[-20:])
        ) from exc


def run_terminal(args, stream_lines):
    shell_bat = command_shell_path(args.altera_root)
    proc = subprocess.Popen(
        ["cmd.exe", "/c", shell_bat, "nios2-terminal", "-q", "--persistent"],
        cwd=str(ROOT),
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        bufsize=1,
    )

    out_queue = queue.Queue()
    thread = threading.Thread(target=reader_thread, args=(proc, out_queue), daemon=True)
    thread.start()

    log_lines = []
    wait_for_startup(proc, out_queue, log_lines, args)
    send_stream(proc, out_queue, log_lines, args, stream_lines)

    pixel_lines = 0
    next_report = 10000
    end_seen = False
    deadline = time.time() + args.timeout

    while time.time() < deadline:
        try:
            line = out_queue.get(timeout=0.2)
        except queue.Empty:
            if proc.poll() is not None:
                break
            continue

        if line is None:
            break

        log_lines.append(line)
        stripped = line.strip()
        if HEX_LINE.match(stripped) and len(stripped) % 2 == 0:
            pixel_lines += len(stripped) // 2
            while pixel_lines >= next_report:
                print(f"Received {next_report} output pixels...")
                next_report += 10000
        else:
            print(stripped)

        if stripped.startswith("END_HEX"):
            end_seen = True
            break

    try:
        proc.terminate()
    except Exception:
        pass

    if not end_seen:
        raise SystemExit("Did not see END_HEX before timeout. Check board, ELF, and JTAG UART.")

    return "".join(log_lines)


def extract_pixels(log_text):
    pixels = []
    in_hex = False

    for raw in log_text.splitlines():
        line = raw.strip()
        if line == "BEGIN_HEX":
            in_hex = True
            continue
        if line.startswith("END_HEX"):
            break
        if in_hex and HEX_LINE.match(line) and len(line) % 2 == 0:
            pixels.extend(int(line[i : i + 2], 16) for i in range(0, len(line), 2))

    return pixels


def save_output_image(pixels, width, height, output_path):
    output_path = Path(output_path)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    total = width * height
    if len(pixels) > total:
        print(f"Warning: trimming {len(pixels)} pixels to {total}")
        pixels = pixels[:total]
    elif len(pixels) < total:
        print(f"Warning: padding {len(pixels)} pixels to {total}")
        pixels.extend([0] * (total - len(pixels)))

    arr = np.array(pixels, dtype=np.uint8).reshape((height, width))
    Image.fromarray(arr).save(output_path)


def main():
    args = parse_args()
    image = load_image(args.input_image, args.width, args.height)
    width, height, stream_lines = build_stream(image, args.input_line_bytes)

    stream_path = Path(args.stream_out)
    stream_path.parent.mkdir(parents=True, exist_ok=True)
    stream_path.write_text("\n".join(stream_lines) + "\n", encoding="ascii")
    print(f"Prepared stream: {width}x{height}, {width * height} pixels")
    print(f"Saved stream: {args.stream_out}")

    maybe_download_elf(args)

    log_text = run_terminal(args, stream_lines)
    log_path = Path(args.log)
    log_path.parent.mkdir(parents=True, exist_ok=True)
    log_path.write_text(log_text, encoding="utf-8", errors="ignore")
    print(f"Saved console log: {args.log}")

    pixels = extract_pixels(log_text)
    save_output_image(pixels, width, height, args.output_image)
    print(f"Saved output image: {args.output_image}")


if __name__ == "__main__":
    main()
