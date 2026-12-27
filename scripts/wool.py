"""The surface of a ball of yarn, for `pictures.py`.

Bundles of twisted strands, wound around a ball one over the other. The app turns the ball and
lights it as it rolls (`Wool.swift`), so what is worked out here is its shape: which way every
spot faces, and how much light gets down to it.
"""
import cv2
import numpy as np

STRAND = .112    # as wide as this, on a ball with a radius of 1
SIZE = 192       # of each side of the cube that it is unfolded onto


def unit(v): return v / np.linalg.norm(v, axis=-1, keepdims=True)


def bundles(count=34):
    """From the bottom up. Their directions are spread evenly, so that there is no bald spot."""
    rng = np.random.default_rng(7)
    for k in rng.permutation(count):
        z, turn = (k + .5) / count, k * np.pi * (3 - 5 ** .5)
        r = (1 - z * z) ** .5
        axis = unit(np.array([r * np.cos(turn), r * np.sin(turn), z]) + rng.normal(0, .12, 3))
        across = unit(np.cross(axis, [0, 0, 1.] if abs(axis[2]) < .9 else [1., 0, 0]))
        yield axis, across, np.cross(axis, across), rng.uniform(-.42, .42), rng.integers(5, 8), rng.uniform(0, 9)


BUNDLES = list(bundles())
fibres = cv2.GaussianBlur(np.tile(np.random.default_rng(1).random((256, 256)), (3, 3)), (0, 0), sigmaX=7, sigmaY=.8)[256:512, 256:512]
fibres = (fibres - fibres.mean()) / fibres.std()


def surface(d):
    """Height and brightness in the directions d."""
    shape = d.shape[:-1]
    height, shade, near, taken = np.full(shape, -.5), np.full(shape, .45), np.ones(shape), np.zeros(shape, bool)
    for k in reversed(range(len(BUNDLES))):
        axis, u, v, middle, count, phase = BUNDLES[k]
        angle = np.arctan2(d @ v, d @ u)
        # Strands waver a little.
        s = np.arcsin(np.clip(d @ axis, -1, 1)) - middle + .012 * np.sin(angle * 3 + phase)
        half = count * STRAND / 2
        inside = np.abs(s) < half
        strand = np.floor((s + half) / STRAND)
        t = ((s + half) / STRAND - strand) * 2 - 1
        arch = np.sqrt(np.clip(1 - t * t, 0, 1))
        # A whole number of twists, so that a strand meets its own end.
        twist = angle / (2 * np.pi) * round(2 * np.pi * np.cos(middle) / (STRAND * 1.15)) + t * .33 + strand * .37 + phase
        ply = np.abs(np.sin(np.pi * twist)) ** .6
        fibre = fibres[(t * 40 + strand * 17 + twist * 90).astype(int) % 256, (twist * 30).astype(int) % 256]
        new = inside & ~taken
        height[new] = (STRAND * .62 * arch * (.72 + .28 * ply) + .022 * (1 - (s / half) ** 2) + .0012 * k)[new]
        shade[new] = ((.62 + .38 * ply) * (.55 + .45 * arch) * (1 + .07 * fibre) * (1 + .06 * np.sin(strand * 2.4 + phase * 3)) * near)[new]
        # What lies on top darkens what is beside it.
        near = np.where(taken, near, near * (1 - .62 * np.exp(-np.clip(np.abs(s) - half, 0, 9) / .05)))
        taken |= inside
    return height, shade


def sheet(finer=2):
    """The six sides of the cube, +x -x +y -y +z -z, two rows of three: directions on top,
    brightness below. Blue first, like everything in OpenCV."""
    a = (np.arange(SIZE * finer) + .5) / (SIZE * finer) * 2 - 1
    x, y = np.meshgrid(a, a)
    o = np.ones_like(x)
    d = np.stack([unit(np.stack(side, -1)) for side in ((o, x, y), (-o, x, y), (x, o, y), (x, -o, y), (x, y, o), (x, y, -o))])
    step = .006
    a = unit(np.cross(d, np.where(np.abs(d[..., 2:]) < .9, [0, 0, 1.], [1., 0, 0])))
    b = np.cross(d, a)
    height, shade = surface(d)
    slope = [np.clip((surface(unit(d + way * step))[0] - height) / step, -2.2, 2.2)[..., None] * .8 for way in (a, b)]
    facing = unit(d - a * slope[0] - b * slope[1])

    def down(sides): return np.stack([cv2.resize(s.astype(np.float32), (SIZE, SIZE), interpolation=cv2.INTER_AREA) for s in sides])
    def unfold(sides): return np.vstack([np.hstack(sides[:3]), np.hstack(sides[3:])])
    return np.vstack([unfold(unit(down(facing)))[..., ::-1] / 2 + .5, np.repeat(unfold(down(shade))[..., None], 3, 2) / 1.25])
