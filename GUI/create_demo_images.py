import struct
from pathlib import Path


SIZE = 64
OUTPUT_DIR = Path(__file__).resolve().parent / "demo_images"


def make_pixels(kind):
    pixels = []
    for y in range(SIZE):
        row = []
        for x in range(SIZE):
            if kind == "horizontal_gradient":
                value = round(x * 255 / (SIZE - 1))
            elif kind == "vertical_gradient":
                value = round(y * 255 / (SIZE - 1))
            elif kind == "checkerboard":
                value = 255 if ((x // 8) + (y // 8)) % 2 else 0
            elif kind == "center_impulse":
                value = 255 if x == SIZE // 2 and y == SIZE // 2 else 0
            elif kind == "all_operations_test":
                if x < 32 and y < 32:
                    value = round(x * 255 / 31)
                elif x >= 32 and y < 32:
                    value = 235 if ((x // 4) + (y // 4)) % 2 else 25
                elif x < 32 and y >= 32:
                    value = 245 if (x - 16) ** 2 + (y - 48) ** 2 < 100 else 35
                    if x == 16 or y == 48:
                        value = 128
                else:
                    value = 220 if x >= y else 30
                    if x in (39, 47, 55) or y in (39, 47, 55):
                        value = 105
            else:
                value = 230 if x >= y else 20
                if x in (15, 16, 47, 48) or y in (15, 16, 47, 48):
                    value = 128
            row.append(value)
        pixels.append(row)
    return pixels


def write_bmp(path, pixels):
    palette = b"".join(bytes((value, value, value, 0)) for value in range(256))
    pixel_data = b"".join(bytes(row) for row in reversed(pixels))
    data_offset = 14 + 40 + len(palette)
    file_size = data_offset + len(pixel_data)
    file_header = struct.pack("<2sIHHI", b"BM", file_size, 0, 0, data_offset)
    info_header = struct.pack("<IiiHHIIiiII", 40, SIZE, SIZE, 1, 8, 0, len(pixel_data), 2835, 2835, 256, 256)
    path.write_bytes(file_header + info_header + palette + pixel_data)


def main():
    OUTPUT_DIR.mkdir(exist_ok=True)
    for name in ("horizontal_gradient", "vertical_gradient", "checkerboard", "center_impulse", "diagonal_edge", "all_operations_test"):
        write_bmp(OUTPUT_DIR / f"{name}.bmp", make_pixels(name))


if __name__ == "__main__":
    main()
