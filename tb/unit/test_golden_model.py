import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "gui"))

from golden_model import golden, lfsr_keys


class GoldenModelTests(unittest.TestCase):
    def setUp(self):
        self.ramp = [[row * 8 + col for col in range(8)] for row in range(8)]

    def test_invert_and_histogram(self):
        output, histogram, cycles = golden(0x01, 0, self.ramp)
        self.assertEqual(output[0], list(range(255, 247, -1)))
        self.assertEqual(sum(histogram), 64)
        self.assertEqual(cycles, 449)

    def test_brightness_saturates_both_directions(self):
        image = [[0, 1, 100, 200, 254, 255, 128, 127]] * 8
        bright, _, _ = golden(0x02, 0x32, image)
        dark, _, _ = golden(0x02, 0x9C, image)
        self.assertEqual(bright[0], [50, 51, 150, 250, 255, 255, 178, 177])
        self.assertEqual(dark[0], [0, 0, 0, 100, 154, 155, 28, 27])

    def test_threshold_includes_equal_pixel(self):
        image = [[127, 128, 129, 0, 255, 127, 128, 1]] * 8
        output, _, _ = golden(0x03, 128, image)
        self.assertEqual(output[0], [0, 255, 255, 0, 255, 0, 255, 0])

    def test_flat_image_has_zero_sobel_and_same_blur(self):
        image = [[77] * 8 for _ in range(8)]
        sobel, _, sobel_cycles = golden(0x05, 0, image)
        blur, _, blur_cycles = golden(0x06, 0, image)
        self.assertEqual(sobel, [[0] * 8 for _ in range(8)])
        self.assertEqual(blur, image)
        self.assertEqual(sobel_cycles, 961)
        self.assertEqual(blur_cycles, 961)

    def test_lfsr_restarts_at_seed_for_each_frame(self):
        keys = lfsr_keys(3)
        self.assertEqual(keys, [0xE1, 0xC3, 0x87])
        scrambled, _, _ = golden(0x07, 0, self.ramp)
        restored, _, _ = golden(0x07, 0, scrambled)
        self.assertEqual(restored, self.ramp)

    def test_unknown_opcode_copies_image(self):
        output, histogram, cycles = golden(0x55, 0, self.ramp)
        self.assertEqual(output, self.ramp)
        self.assertEqual(sum(histogram), 64)
        self.assertEqual(cycles, 449)

    def test_rejects_non_power_of_two_dimensions(self):
        with self.assertRaises(ValueError):
            golden(0x01, 0, [[0] * 6 for _ in range(8)])


if __name__ == "__main__":
    unittest.main()
