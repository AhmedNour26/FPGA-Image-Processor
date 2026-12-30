def _is_power_of_two(value):
    return value > 0 and (value & (value - 1)) == 0


def _copy_image(image):
    rows = [list(row) for row in image]
    if not rows or not rows[0]:
        raise ValueError("image must not be empty")

    width = len(rows[0])
    if any(len(row) != width for row in rows):
        raise ValueError("image rows must have the same width")

    height = len(rows)
    if not _is_power_of_two(width) or not _is_power_of_two(height):
        raise ValueError("image width and height must be powers of two")

    if any(pixel < 0 or pixel > 255 for row in rows for pixel in row):
        raise ValueError("pixel values must be between 0 and 255")

    return rows


def lfsr_keys(count, seed=0xACE1):
    if count < 0:
        raise ValueError("count must not be negative")
    if seed <= 0 or seed > 0xFFFF:
        raise ValueError("seed must be a nonzero 16-bit value")

    state = seed
    keys = []
    for _ in range(count):
        keys.append(state & 0xFF)
        feedback = ((state >> 15) ^ (state >> 13) ^ (state >> 12) ^ (state >> 10)) & 1
        state = ((state << 1) & 0xFFFF) | feedback
    return keys


def golden(cmd, param, image):
    pixels = _copy_image(image)
    height = len(pixels)
    width = len(pixels[0])
    count = width * height
    param &= 0xFF

    if cmd == 0x01:
        output = [[255 - pixel for pixel in row] for row in pixels]
    elif cmd == 0x02:
        offset = param if param < 128 else param - 256
        output = [[max(0, min(255, pixel + offset)) for pixel in row] for row in pixels]
    elif cmd == 0x03:
        output = [[255 if pixel >= param else 0 for pixel in row] for row in pixels]
    elif cmd == 0x04:
        mean = sum(sum(row) for row in pixels) >> (count.bit_length() - 1)
        output = [[255 if pixel >= mean else 0 for pixel in row] for row in pixels]
    elif cmd == 0x05:
        output = [[0 for _ in range(width)] for _ in range(height)]
        for row in range(height):
            for col in range(width):
                top = max(0, row - 1)
                bottom = min(height - 1, row + 1)
                left = max(0, col - 1)
                right = min(width - 1, col + 1)
                p0 = pixels[top][left]
                p1 = pixels[top][col]
                p2 = pixels[top][right]
                p3 = pixels[row][left]
                p5 = pixels[row][right]
                p6 = pixels[bottom][left]
                p7 = pixels[bottom][col]
                p8 = pixels[bottom][right]
                gx = (p2 + 2 * p5 + p8) - (p0 + 2 * p3 + p6)
                gy = (p6 + 2 * p7 + p8) - (p0 + 2 * p1 + p2)
                magnitude = min(255, abs(gx) + abs(gy))
                if param == 0:
                    output[row][col] = magnitude
                else:
                    output[row][col] = 255 if magnitude >= param else 0
    elif cmd == 0x06:
        output = [[0 for _ in range(width)] for _ in range(height)]
        for row in range(height):
            for col in range(width):
                top = max(0, row - 1)
                bottom = min(height - 1, row + 1)
                left = max(0, col - 1)
                right = min(width - 1, col + 1)
                total = (
                    pixels[top][left]
                    + pixels[top][col]
                    + pixels[top][right]
                    + pixels[row][left]
                    + pixels[row][right]
                    + pixels[bottom][left]
                    + pixels[bottom][col]
                    + pixels[bottom][right]
                )
                output[row][col] = total >> 3
    elif cmd == 0x07:
        keys = lfsr_keys(count)
        output = []
        key_index = 0
        for row in pixels:
            output_row = []
            for pixel in row:
                output_row.append(pixel ^ keys[key_index])
                key_index += 1
            output.append(output_row)
    else:
        output = [row[:] for row in pixels]

    histogram = [0] * 16
    for row in output:
        for pixel in row:
            histogram[pixel >> 4] += 1

    cycles = {
        0x04: 10 * count + 1,
        0x05: 15 * count + 1,
        0x06: 15 * count + 1,
    }.get(cmd, 7 * count + 1)
    return output, histogram, cycles
