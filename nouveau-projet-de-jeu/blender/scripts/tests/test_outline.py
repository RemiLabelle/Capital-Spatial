import unittest

import numpy as np

from settlement_kit.outline import halved, outlined

INK = (0.08, 0.09, 0.11)


def picture(height, width):
    return np.zeros((height, width, 4), dtype=np.float32)


def disc(radius):
    return {(dy, dx) for dy in range(-radius, radius + 1) for dx in range(-radius, radius + 1)
            if dx * dx + dy * dy <= radius * radius + radius / 2}


class OutlineTest(unittest.TestCase):
    def test_the_outline_is_a_disc_round_a_point(self):
        image = picture(33, 33)
        image[16, 16] = (1, 1, 1, 1)
        out = outlined(image, 4, INK)
        painted = {(int(y) - 16, int(x) - 16) for y, x in zip(*np.nonzero(out[..., 3] > 0))}
        self.assertEqual(painted, disc(4))
        for dy, dx in disc(4) - {(0, 0)}:
            np.testing.assert_allclose(out[16 + dy, 16 + dx], (*INK, 1.0), atol=1e-6)
        np.testing.assert_allclose(out[16, 16], (1, 1, 1, 1), atol=1e-6)

    def test_a_half_transparent_pixel_keeps_its_softness(self):
        image = picture(9, 9)
        image[4, 4] = (1, 1, 1, 0.5)
        out = outlined(image, 2, INK)
        np.testing.assert_allclose(out[4, 5], (*INK, 0.5), atol=1e-6)
        mixed = [(1 * 0.5 + c * 0.25) / 0.75 for c in INK]
        np.testing.assert_allclose(out[4, 4], (*mixed, 0.75), atol=1e-6)

    def test_the_outline_leaves_its_picture_alone(self):
        image = picture(9, 9)
        image[4, 4] = (1, 1, 1, 1)
        outlined(image, 2, INK)
        self.assertEqual(int(np.count_nonzero(image[..., 3])), 1)

    def test_halving_leaves_no_fringe(self):
        image = picture(2, 2)
        image[0, 0] = (1, 1, 1, 1)
        np.testing.assert_allclose(halved(image), [[(1, 1, 1, 0.25)]], atol=1e-6)

    def test_halving_averages_each_square_on_its_own(self):
        image = picture(4, 4)
        image[0:2, 0:2] = (0.2, 0.4, 0.6, 1.0)
        image[2:4, 2:4] = (1.0, 0.0, 0.5, 0.5)
        out = halved(image)
        self.assertEqual(out.shape, (2, 2, 4))
        np.testing.assert_allclose(out[0, 0], (0.2, 0.4, 0.6, 1.0), atol=1e-6)
        np.testing.assert_allclose(out[1, 1], (1.0, 0.0, 0.5, 0.5), atol=1e-6)
        np.testing.assert_allclose(out[0, 1], (0, 0, 0, 0), atol=1e-6)

    def test_halving_refuses_an_odd_side(self):
        with self.assertRaisesRegex(ValueError, "4 x 3 pixels cannot be halved"):
            halved(picture(3, 4))
        with self.assertRaisesRegex(ValueError, "3 x 4 pixels cannot be halved"):
            halved(picture(4, 3))


if __name__ == "__main__":
    unittest.main()
