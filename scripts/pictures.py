#!/usr/bin/env python3
"""Cuts the pictures of a cat, and of its toys and gifts, into the pieces that the app moves.

    uv run --with numpy --with opencv-python-headless scripts/pictures.py <sources> [real|film|things ...]

<sources> holds, for each cat, the same head with its eyes open and closed, happy and
yawning, plus a paw and a tail (`real-open.png`, `real-paw.png`, ...), the hats and the things.
All with a transparent background. Writes to Sources/CatPaw/Pictures.

Lengths are in points at size 1x, in the app's own frames: the head's centre, the
palm's centre or the end of the tail's line at the origin, y down.
"""
import json, sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import cv2
import numpy as np

import wool

K = 4   # pixels per point; the largest cat on a Retina display needs 3.6
OUT = Path(__file__).resolve().parent.parent / "Sources/CatPaw/Pictures"

CATS = {
    "real": dict(
        # Where the nose is in the source, how far the head leans, pixels per point, and where the nose goes.
        head=dict(nose=(705, 762), tilt=-10.7, scale=6.13, at=(5, 18)), chin=78, mouth=(3.5, 27.5), blep=(31, 19),
        eyes=[dict(at=(-23, -4.3), iris=10.4, opening=[(-10.3, -1.2), (-9, -5.2), (-5.5, -8.3), (-.5, -9.4), (5, -7.7), (9, -3.7), (10.8, .8),
                                                       (11.6, 4.5), (10.5, 6.3), (7, 7.7), (3, 9.1), (-.5, 9.4), (-5, 7.9), (-8.5, 4.6)]),
              dict(at=(25, -3.7), iris=10.4, opening=[(-10.1, 3.7), (-10.1, .7), (-9, -4.3), (-6, -7.9), (-.5, -9.5), (5, -8.1), (8.5, -4.5),
                                                      (10.2, .2), (9.5, 4.2), (6.5, 7.9), (2, 9.6), (-2, 9.3), (-6.5, 7.1), (-9.2, 4.9)])],
        pupil=.6, seam=3, lids=(23, 19), ball=((.10, .085, .07), (.03, .025, .02)),
        glints=[([(-.06, -.46), (.18, -.6), (.46, -.44), (.37, -.2), (.0, -.21)], .97), ([(-.4, .3), (-.3, .26), (-.26, .38), (-.36, .42)], .5)],
        ears=[dict(at=(-54, -40), to=(-65, -84), r=(10, 34)), dict(at=(48, -38), to=(60, -84), r=(10, 34))], droop=.5,
        yawn=((6, 36), (52, 47)), hats=dict(santa=((2, -34), 84, -.1), witch=((3, -34), 122, -.09), party=((4, -36), 46, -.12)),
        paw=dict(at=(511, 1300), scale=3.36, toes=[(-33, 30, -.83), (-12, 45, -.26), (13, 45, .26), (34, 30, .83)], half=46),
        tail=dict(at=(512, 1440), scale=3.8, half=24), dark=.72, tongue=(.95, .50, .52), rim="2A1A12", print="9A6350"),
    "film": dict(
        head=dict(nose=(640, 672), tilt=0, scale=7.8, at=(2, 19)), chin=83, mouth=(2, 27), blep=(34, 19),
        eyes=[dict(at=(-28, 6.5), iris=14.6, opening=[(-17.5, 3), (-16.5, -2.5), (-13.5, -6.5), (-8.5, -9.7), (-2, -11.4), (3, -10.8), (8, -7.7),
                                                      (12, -2), (14.2, 3.5), (14.8, 8), (13, 10), (8, 11.3), (2, 11.9), (-5, 11.1), (-11, 8.9), (-15.5, 6)]),
              dict(at=(30, 6.5), iris=14.6, opening=[(16.9, 3), (16, -2.5), (13.5, -7), (8.5, -10.1), (2.5, -11.4), (-3, -10.5), (-8, -7.3),
                                                     (-12, -1.5), (-14.2, 3.5), (-14.8, 7.8), (-13, 9.8), (-8, 11.2), (-2, 11.9), (5, 11.2), (11, 9.1), (15, 6.3)])],
        pupil=.64, seam=4.5, lids=(26, 21), ball=((.80, .76, .74), (.38, .33, .32)),
        glints=[([(-.17, -.54), (.22, -.47), (.13, -.25), (-.28, -.29)], .95), ([(.47, -.22), (.62, 0), (.47, .02)], .5), ([(-.2, -.04), (-.15, -.06), (-.13, -.01), (-.18, .01)], .8)],
        ears=[dict(at=(-44, -25), to=(-55, -54), r=(5, 27)), dict(at=(46, -25), to=(55, -54), r=(5, 27))], droop=.42,
        yawn=((2, 38), (56, 50)), hats=dict(santa=((2, -30), 84, -.1), witch=((2, -30), 122, -.09), party=((3, -33), 46, -.12)),
        paw=dict(at=(509, 1303), scale=4.23, toes=[(-33, 28, -.87), (-11.6, 42.5, -.27), (11.6, 42.5, .27), (33, 28, .87)], half=48),
        tail=dict(at=(511, 1425), scale=5.2, half=25), dark=.74, tongue=(.86, .46, .52), rim="241C1E", print="7E6470"),
}


# Where the middle of each thing goes and how long its longer side is; the same as when it is drawn.
THINGS = {
    "fish": ((2.5, 0), 76), "heart": ((0, -1), 24),
    "gift-button": ((0, 0), 41), "gift-feather": ((1, -1), 54), "gift-leaf": ((0, 0), 52), "gift-shell": ((0, 0), 46),
    "gift-acorn": ((0, 0), 48), "gift-bottleCap": ((0, 0), 43), "gift-key": ((1, 2), 60), "gift-mouse": ((2, -1), 54),
}


# MARK: Tools. Images are floats, blue first, with premultiplied alpha.

def load(path):
    im = cv2.imread(str(path), cv2.IMREAD_UNCHANGED)
    if im is None: raise SystemExit(f"{path} is missing")
    im = im.astype(np.float32) / 255
    # "Opaque" comes out as 254 or so, and "empty" as 1.
    alpha = np.clip((im[..., 3] - .02) / .95, 0, 1)
    return np.dstack([im[..., :3] * alpha[..., None], alpha])


def pick(im, matrix, box, k=K):
    """What `matrix`, from source pixels to points, puts in the box."""
    x0, y0, x1, y1 = box
    fine = k * 2
    m = np.array([[fine, 0, -x0 * fine], [0, fine, -y0 * fine], [0, 0, 1.]]) @ matrix
    big = cv2.warpAffine(im, m[:2].astype(np.float32), (round((x1 - x0) * fine), round((y1 - y0) * fine)), flags=cv2.INTER_CUBIC)
    return cap(cv2.resize(big, None, fx=.5, fy=.5, interpolation=cv2.INTER_AREA))


def cap(im):
    im = np.clip(im, 0, 1)
    im[..., :3] = np.minimum(im[..., :3], im[..., 3:])
    return im


def similarity(source, target, scale, tilt=0):
    t = np.radians(tilt)
    turn = np.array([[np.cos(t), np.sin(t)], [-np.sin(t), np.cos(t)]]) / scale
    m = np.eye(3)
    m[:2, :2], m[:2, 2] = turn, np.array(target, float) - turn @ np.array(source, float)
    return m


def points(box, k=K):
    x0, y0, x1, y1 = box
    return np.meshgrid(x0 + (np.arange(round((x1 - x0) * k)) + .5) / k, y0 + (np.arange(round((y1 - y0) * k)) + .5) / k)


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def bend(im, box, x, y, k=K):
    """Every point shows what was at (x, y)."""
    return cap(cv2.remap(im, ((x - box[0]) * k - .5).astype(np.float32), ((y - box[1]) * k - .5).astype(np.float32), cv2.INTER_CUBIC))


def crop(im, box, part, k=K):
    x, y = round((part[0] - box[0]) * k), round((part[1] - box[1]) * k)
    return im[y:y + round((part[3] - part[1]) * k), x:x + round((part[2] - part[0]) * k)]


def over(top, bottom): return top + bottom * (1 - top[..., 3:])


def oval(box, at, radii, feather):
    """1 inside, fading to 0 at the edge."""
    x, y = points(box)
    r = np.hypot((x - at[0]) / radii[0], (y - at[1]) / radii[1])
    return smooth((1 - r) * min(radii) / feather)[..., None]


def polygon(size, corners, blur=0):
    """Corners from -1 to 1. Drawn large, for a clean edge."""
    big = np.zeros((size * 4, size * 4), np.float32)
    cv2.fillPoly(big, [np.round((np.array(corners) + 1) * size * 2).astype(np.int32)], 1.)
    small = cv2.resize(big, (size, size), interpolation=cv2.INTER_AREA)
    return cv2.GaussianBlur(small, (0, 0), blur) if blur else small


def tinted(alpha, rgb): return np.dstack([alpha * rgb[2], alpha * rgb[1], alpha * rgb[0], alpha])


def align(im, to, ignore):
    """Moves an edited head to where the original is, going by what should not have changed."""
    grey = [cv2.GaussianBlur(cv2.cvtColor(np.clip(i[..., :3] + .5 * (1 - i[..., 3:]), 0, 1), cv2.COLOR_BGR2GRAY), (0, 0), 2) for i in (to, im)]
    mask = np.where(ignore, 0, 255).astype(np.uint8)
    stop = (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 60, 1e-6)
    score, m = cv2.findTransformECC(grey[0], grey[1], np.eye(2, 3, dtype=np.float32), cv2.MOTION_AFFINE, stop, mask, 5)
    h, w = to.shape[:2]
    return cv2.warpAffine(im, m, (w, h), flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP), score


class Kit:
    """Collects pieces and writes them down."""
    def __init__(self, name):
        self.folder, self.pieces, self.name = OUT / name, {}, name
        self.folder.mkdir(parents=True, exist_ok=True)
        for old in self.folder.glob("*.webp"): old.unlink()

    def write_rig(self, **more):
        (self.folder / "rig.json").write_text(json.dumps(dict(pieces=self.pieces, **more), indent=1, default=float))

    def add(self, key, box, *frames):
        sheet = np.hstack(frames)
        # Where it is empty, the colour of what is nearby, or compression would give it a dark edge.
        near = cv2.GaussianBlur(sheet, (0, 0), 6)
        full = np.where(sheet[..., 3:] > .03, sheet, near)
        straight = np.dstack([full[..., :3] / np.maximum(full[..., 3:], 1e-4), sheet[..., 3]])
        cv2.imwrite(str(self.folder / f"{key}.webp"), np.round(np.clip(straight, 0, 1) * 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 90])
        self.pieces[key] = dict(x=box[0], y=box[1], width=box[2] - box[0], height=box[3] - box[1], frames=len(frames))


# MARK: Pieces

def make_eyes(kit, cat, head, box):
    n, half = 128, 1.
    unit = (-1, -1, 1, 1)
    eye = cat["eyes"][1]
    # The iris, unrolled around the pupil and put back with a smaller hole.
    k = n / 2
    src = crop(head, box, (eye["at"][0] - eye["iris"] * 1.25, eye["at"][1] - eye["iris"] * 1.25, eye["at"][0] + eye["iris"] * 1.25, eye["at"][1] + eye["iris"] * 1.25))
    side = src.shape[0]
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    x, y = (x + .5) / k - 1, (y + .5) / k - 1
    r, a = np.hypot(x, y), np.arctan2(y, x)
    inner = cat["hole"]
    # Only the lower half is free of lids and reflections; the rest is its mirror image.
    low = np.where(np.sin(a) > .12, a, -a + .24)
    deep = inner + (np.clip(r, .25, 1) - .25) / .75 * (cat["edge"] - inner)
    to = lambda v: ((v * eye["iris"] / (eye["iris"] * 1.25) + 1) * side / 2 - .5).astype(np.float32)
    iris = cv2.remap(src, to(deep * np.cos(low)), to(deep * np.sin(low)), cv2.INTER_CUBIC)[..., :3]
    # Light gathers at the bottom, and the edge is dark.
    iris = np.clip(iris * (.62 + .5 * smooth((y + .9) / 1.7))[..., None], 0, 1) * (1 - .75 * smooth((r - .84) / .16))[..., None]
    alpha = smooth((1 - r) * k / 1.5).astype(np.float32)
    kit.add("iris", unit, np.dstack([iris * alpha[..., None], alpha]))
    kit.add("pupil", unit, tinted(smooth((1 - r) * k / 5).astype(np.float32), (.03, .025, .035)))
    centre, edge = (np.array(c[::-1], np.float32) for c in cat["ball"])
    t = smooth((r - .7) / .6)[..., None]
    kit.add("eyeball", (-1.4, -1.4, 1.4, 1.4), np.dstack([centre * (1 - t) + edge * t, np.ones_like(r)]).astype(np.float32))
    glint = np.zeros((n, n), np.float32)
    for corners, strength in cat["glints"]: glint = np.maximum(glint, polygon(n, corners, 1.1) * strength)
    kit.add("glint", unit, tinted(glint, (.97, .98, 1)))
    # What the upper lid throws on the eye.
    kit.add("shade", unit, tinted((.62 * (1 - smooth((y + 1) / .75)) ** 1.5).astype(np.float32), (.05, .03, .03)))


def make_ears(kit, cat, head, box):
    """Each ear turns about its base in a few steps. Around it nothing moves, so the pieces fit."""
    frames, face = 13, head.copy()
    x, y = points(box)
    for ear, name, out in zip(cat["ears"], ("ear-left", "ear-right"), (-1, 1)):
        at, axis = np.array(ear["at"], float), np.array(ear["to"], float) - ear["at"]
        axis /= np.hypot(*axis)
        side = np.array([-axis[1], axis[0]])
        if side[0] * out < 0: side = -side
        px, py = x - at[0], y - at[1]
        r, a = np.hypot(px, py), np.arctan2(px * side[0] + py * side[1], px * axis[0] + py * axis[1])
        # Short of the other ear, and of the forehead between them.
        weight = smooth((r - ear["r"][0]) / (ear["r"][1] - ear["r"][0])) * (1 - smooth((r - 58) / 26)) * (1 - smooth((np.abs(a) - .5) / np.where(a < 0, .9, 1.15)))
        def turned(droop):
            b, far = a - cat["droop"] * droop * weight, r * (1 + .14 * droop * weight)
            u, v = far * np.cos(b), far * np.sin(b)
            return at[0] + u * axis[0] + v * side[0], at[1] + u * axis[1] + v * side[1]
        fx, fy = turned(1)
        moved = (np.hypot(fx - x, fy - y) > .12).astype(np.uint8)
        # Only what belongs to this side of the head, and isn't empty in every frame.
        wide = cv2.dilate(moved, np.ones((2 * K + 1, 2 * K + 1), np.uint8)).astype(np.float32)[..., None]
        turns = [bend(head, box, *turned(i / (frames - 1))) * wide for i in range(frames)]
        used = np.max([t[..., 3] for t in turns], 0) > .01
        ys, xs = np.where(used)
        part = (box[0] + xs.min() // K, box[1] + ys.min() // K, box[0] + xs.max() // K + 1, box[1] + ys.max() // K + 1)
        kit.add(name, tuple(int(v) for v in part), *[crop(t, box, part) for t in turns])
        face *= 1 - moved.astype(np.float32)[..., None]
    return face


def turn_over(im, box):
    """The back of a paw, for which there is no picture: fur from the arm above it goes over the beans."""
    x, y = points(box)
    h, w = x.shape
    paw = crop(im, (box[0], box[1] - 96, box[2], box[3]), box)
    alpha = paw[..., 3]
    b, g, r = (paw[..., i] for i in range(3))
    beans = cv2.dilate(((r - g) - (g - b) > .11).astype(np.uint8) * (y > -26), np.ones((5 * K, 5 * K), np.uint8)).astype(np.float32)
    # The light on the paw, going by the fur around the beans.
    known = (alpha * (1 - beans))[..., None]
    soft = lambda v, s: cv2.GaussianBlur(v, (0, 0), s * K).reshape(h, w, -1)
    light = soft(paw[..., :3] * known, 9) / np.maximum(soft(known, 9), 1e-3)
    # The hairs are those of the arm, which is narrower.
    wide = cv2.remap(im, ((x * .62 - box[0]) * K).astype(np.float32), ((y + 40) * .9 * K).astype(np.float32), cv2.INTER_CUBIC)[..., :3]
    fur = light * 1.02 + (wide - soft(wide, 3)) * 1.1
    # Its own hairs stay along the edge.
    deep = cv2.distanceTransform((np.pad(alpha, 1) > .9).astype(np.uint8), cv2.DIST_L2, 5)[1:-1, 1:-1] / K
    cover = np.maximum(smooth((deep - 1) / 5), beans * smooth(deep / 2)) * smooth((y + 34) / 12)
    # Toes are round, with a fold between them, where the fur looks deeper in colour.
    r, a = np.hypot(x, y), np.arctan2(x, y)
    shade = np.ones_like(x)
    for at, start in ((-.56, 20), (0, 22), (.56, 20)):
        across, along = (a - at) * r, smooth((r - start) / 18) * (np.abs(a - at) < 1)
        shade *= 1 - along * (.3 * np.exp(-(across / 1.2) ** 2) + .2 * np.exp(-(across / 4.5) ** 2))
    fur = np.clip(fur, 0, 1) * alpha[..., None]
    out = np.dstack([(paw[..., :3] * (1 - cover[..., None]) + fur * cover[..., None]) * shade[..., None] ** np.array([1.3, 1.05, .8]), alpha])
    return cap(out.astype(np.float32))


def make_paw(kit, cat, sources):
    paw = cat["paw"]
    im, m = load(sources / f"{kit.name}-paw.png"), similarity(paw["at"], (0, 0), paw["scale"])
    h = paw["half"]
    # Down to the middle of the palm; the paw covers its end.
    top = -min(np.floor(paw["at"][1] / paw["scale"] / 12) * 12, 324) + 4
    kit.add("arm", (-h, int(top), h, -8), pick(im, m, (-h, int(top), h, -8)))
    box = (-h - 6, -40, h + 6, 56)
    whole, (x, y) = pick(im, m, box), points(box)
    r, a = np.hypot(x, y), np.arctan2(x, y)
    # The toes fan out from the middle of the palm.
    weight = smooth((r - 10) / 18) * (1 - smooth((np.abs(a) - 1.25) / .8))
    fade = smooth((y + 36) / 16)[..., None].astype(np.float32)
    def splayed(whole, s):
        b, far = a / (1 + .13 * s * weight), r - 3.2 * s * weight
        return bend(whole, box, far * np.sin(b), far * np.cos(b)) * fade
    back = turn_over(pick(im, m, (box[0], box[1] - 96, box[2], box[3])), box)
    for key, side in (("paw", whole), ("paw-back", back)): kit.add(key, box, *[splayed(side, -1.2 + 2.5 * i / 8) for i in range(9)])

    # A claw, with its root at the top: ivory, darker where it leaves the toe.
    n = 96
    curve = [(-.42, -1), (.42, -1), (.44, -.3), (.36, .3), (.2, .7), (.05, .97), (-.03, .95), (-.12, .6), (-.32, .1), (-.42, -.4)]
    y, x = np.mgrid[0:n, 0:n] / (n / 2) - 1
    shade = (.80 + .2 * smooth((y + .9) / 1.2)) * (1 - .22 * smooth((x + .1) / .5))
    shape = polygon(n, curve, .8)
    kit.add("claw", (-9, -11, 9, 7), np.dstack([shape * shade * c for c in (.84, .92, .96)] + [shape]).astype(np.float32))

    # The neck is the same fur, seen in the shadow of the head.
    fur = pick(im, m, (-h, int(top), h, int(top) + 200))
    neck = np.dstack([fur[..., :3] * cat["dark"], fur[..., 3]])
    width = (fur[:, :, 3].mean(0) > .5).sum() / K
    size = (round(2 * h * 84 / width * K), 184 * K)
    kit.add("neck", (-size[0] / K / 2, -192, size[0] / K / 2, -8), cv2.resize(neck, size, interpolation=cv2.INTER_AREA))


def make_tail(kit, cat, sources):
    tail = cat["tail"]
    im, m, h = load(sources / f"{kit.name}-tail.png"), similarity(tail["at"], (0, 0), tail["scale"]), tail["half"]
    top = -min(int(tail["at"][1] / tail["scale"] / 12) * 12, 264)
    kit.add("tail", (-h, top, h, 24), pick(im, m, (-h, top, h, 24)))


def morph(a, b, steps):
    """From a to b, both ends included: what is in both moves, the rest fades."""
    grey = [np.round(255 * np.clip(cv2.cvtColor(i[..., :3], cv2.COLOR_BGR2GRAY), 0, 1)).astype(np.uint8) for i in (a, b)]
    seek = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    there, back = (cv2.GaussianBlur(seek.calc(*g, None), (0, 0), 5) for g in (grey, grey[::-1]))
    y, x = np.mgrid[0:a.shape[0], 0:a.shape[1]].astype(np.float32)
    def shift(im, flow, t): return cv2.remap(im, x - flow[..., 0] * t, y - flow[..., 1] * t, cv2.INTER_CUBIC)
    for i in range(steps):
        t = i / (steps - 1)
        yield cap(shift(a, there, t) * (1 - t) + shift(b, back, 1 - t) * t)


def make_mouth(kit, cat, heads, box):
    at, radii = cat["yawn"]
    part = tuple(int(v) for v in (at[0] - radii[0], at[1] - radii[1], at[0] + radii[0], min(at[1] + radii[1], box[3])))
    shape = oval(box, at, radii, 12)
    for eye in cat["eyes"]: shape = shape * (1 - oval(box, eye["at"], cat["lids"], 7))
    # A third of the way is a third of a yawn.
    frames = [*morph(heads["closed"], heads["yawn-half"], 5), *list(morph(heads["yawn-half"], heads["yawn"], 7))[1:]]
    kit.add("yawn", part, *[crop(f * shape, box, part) for f in frames])
    if "happy" in heads:
        (x, y), (rx, ry) = cat["mouth"], cat["blep"]
        part = tuple(int(v) for v in (x - rx, y - ry, x + rx, y + ry))
        kit.add("blep", part, crop(heads["happy"] * oval(box, (x, y), (rx, ry), 7), box, part))


def make_outfits(kit, cat, sources):
    for name, (at, width, tilt) in cat["hats"].items():
        im = load(sources / f"hat-{name}.png")
        ys, xs = np.where(im[..., 3] > .5)
        low = xs[ys > ys.max() - .2 * np.ptp(ys)]    # the band or the brim, without what hangs beside it
        m = similarity(((low.min() + low.max()) / 2, ys.max()), at, np.ptp(low) / width, np.degrees(tilt))
        corners = np.array([[x, y, 1] for x in (xs.min(), xs.max()) for y in (ys.min(), ys.max())]) @ m[:2].T
        box = tuple(int(v) for v in (*np.floor(corners.min(0)) - 1, *np.ceil(corners.max(0)) + 1))
        kit.add(f"hat-{name}", box, pick(im, m, box))
    # The sleeve ends above the wrist.
    box = (-42, -316, 42, -64)
    kit.add("sleeve", box, pick(load(sources / "sleeve-santa.png"), similarity((504, 1531), (0, box[3]), 4.65), box))


def make_tongue(kit, cat):
    """For washing: root at the origin, 13 wide and 27 long."""
    box = (-9, -4, 9, 28)
    x, y = points(box)
    half = 5.4 + 1.2 * smooth((y - 4) / 14)
    end = np.where(y > 20, np.sqrt(np.clip(1 - ((y - 20) / 6.6) ** 2, 0, 1)), 1)
    alpha = smooth((half * end - np.abs(x)) * 1.4 + .3) * smooth((y + 3) / 4) * (y < 26.8)
    light = 1 - .20 * np.exp(-(x / 1.1) ** 2) * smooth((22 - y) / 10) - .22 * smooth((np.abs(x) - 3) / 4) - .25 * smooth((5 - y) / 7)
    shine = .16 * np.exp(-((x + 2.6) / 1.5) ** 2 - ((y - 17) / 5) ** 2)
    kit.add("tongue", box, np.dstack([np.clip(c * light + shine, 0, 1) * alpha for c in cat["tongue"][::-1]] + [alpha]).astype(np.float32))


def make(name, sources):
    cat, kit = dict(CATS[name]), Kit(name)
    cat["hole"], cat["edge"] = {"real": (.46, .93), "film": (.66, .95)}[name]
    h = cat["head"]
    m = similarity(h["nose"], h["at"], h["scale"], h["tilt"])
    box = (-88, -108, 88, 92)
    sx, sy = np.meshgrid(np.arange(1254), np.arange(1254))
    px, py = (m[i, 0] * sx + m[i, 1] * sy + m[i, 2] for i in (0, 1))
    around_eyes = np.zeros_like(px, bool)
    for eye in cat["eyes"]: around_eyes |= np.hypot((px - eye["at"][0]) / cat["lids"][0], (py - eye["at"][1]) / cat["lids"][1]) < 1.1
    around_mouth = (py > 8) & (np.abs(px) < 70)

    original = load(sources / f"{name}-open.png")
    head = pick(original, m, box)
    heads, scores = {}, {}
    for key in ("closed", "happy", "yawn-half", "yawn"):
        if not (sources / f"{name}-{key}.png").exists(): continue
        im, scores[key] = align(load(sources / f"{name}-{key}.png"), original, around_eyes if key == "closed" else around_eyes | around_mouth)
        heads[key] = pick(im, m, box)
    print(name, "alignment", {k: round(v, 4) for k, v in scores.items()})

    kit.add("portrait", box, cv2.resize(head, None, fx=.5, fy=.5, interpolation=cv2.INTER_AREA))
    make_eyes(kit, cat, head, box)
    kit.add("face", box, make_ears(kit, cat, head, box))
    for i, (eye, side) in enumerate(zip(cat["eyes"], ("left", "right"))):
        (rx, ry), (ex, ey) = cat["lids"], eye["at"]
        part = tuple(int(v) for v in (np.floor(ex - rx) - 1, np.floor(ey - ry) - 1, np.ceil(ex + rx) + 1, np.ceil(ey + ry) + 1))
        for key, piece in (("closed", "shut"), ("happy", "content")):
            kit.add(f"{piece}-{side}", part, crop(heads.get(key, heads["closed"]) * oval(box, eye["at"], cat["lids"], 7), box, part))
    make_mouth(kit, cat, heads, box)
    make_outfits(kit, cat, sources)
    make_paw(kit, cat, sources)
    make_tail(kit, cat, sources)
    make_tongue(kit, cat)

    del kit.pieces["portrait"]    # Settings shows it before anything else is loaded
    kit.write_rig(mouth=cat["mouth"], chin=cat["chin"], rim=cat["rim"], print=cat["print"],
                  eyes=[dict(x=e["at"][0], y=e["at"][1], iris=e["iris"], pupil=cat["pupil"], seam=cat["seam"], opening=round_off(e["opening"])) for e in cat["eyes"]],
                  toes=[dict(x=x, y=y, angle=a) for x, y, a in cat["paw"]["toes"]])


def make_things(sources):
    kit, k = Kit("things"), 6    # a gift grows a little when it is taken
    for name, (at, length) in THINGS.items():
        im = load(sources / f"{name}.png")
        ys, xs = np.where(im[..., 3] > .5)
        w, h = np.ptp(xs) + 1, np.ptp(ys) + 1
        scale = max(w, h) / length
        half = [int(np.ceil(side / scale / 2)) + 2 for side in (w, h)]
        box = tuple(int(v) for v in (at[0] // 1 - half[0], at[1] // 1 - half[1], at[0] // 1 + half[0], at[1] // 1 + half[1]))
        kit.add(name, box, pick(im, similarity((xs.min() + w / 2, ys.min() + h / 2), at, scale), box, k))

    # A dot from a cheap laser: white in the middle, and it sparkles.
    box = (-20, -20, 20, 20)
    x, y = points(box, k)
    r = np.hypot(x, y)
    grain = cv2.GaussianBlur(np.random.default_rng(5).random(r.shape), (0, 0), 2.2)
    grain = 1 + (grain - grain.mean()) / grain.std() * .3 * smooth((r - 2) / 4)
    glow = np.clip((.6 * np.exp(-(r / 5.5) ** 2) + .34 * np.exp(-r / 6)) * grain, 0, 1) * smooth((20 - r) / 6)
    alpha, white = np.maximum(glow, smooth((6.4 - r) / 2.2)), smooth((4.6 - r) / 3.6)
    kit.add("laser", box, np.dstack([alpha * (.10 + .84 * white), alpha * (.14 + .80 * white), alpha, alpha]).astype(np.float32))
    cv2.imwrite(str(kit.folder / "wool.webp"), np.round(np.clip(wool.sheet(), 0, 1) * 255).astype(np.uint8), [cv2.IMWRITE_WEBP_QUALITY, 101])
    kit.write_rig()


def round_off(corners, steps=4):
    """A smooth curve through the corners."""
    p, out = np.array(corners, float), []
    for i in range(len(p)):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % len(p)], p[(i + 2) % len(p)]
        for s in range(steps):
            t = s / steps
            q = .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - 3 * c + d - a) * t ** 3)
            out.append([round(float(v), 2) for v in q])
    return out


if __name__ == "__main__":
    if len(sys.argv) < 2: raise SystemExit(__doc__)
    sources, names = Path(sys.argv[1]), sys.argv[2:] or [*CATS, "things"]
    with ProcessPoolExecutor(3) as pool:
        for job in [pool.submit(*([make_things] if name == "things" else [make, name]), sources) for name in names]: job.result()
