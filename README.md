# 🐾 CatPaw

A tiny macOS proof-of-concept: a cat paw lives *behind* the notch. Runs as a
menu-bar background agent (no Dock icon). When you **double-click anywhere**,
there's a **~40% chance** the paw reacts — and it has moods:

- **Snatch** (~30%) — winds up, lunges with claws out, clenches, and *yoinks*
  back behind the notch.
- **Blitz** (~15%) — no wind-up at all; out and back in a third of a second.
- **Sneak** (~20%) — creeps out slowly like it thinks you can't see it,
  freezes… then either explodes into a pounce or slinks back, never mind.
- **Double bap** (~20%) — soft paw, no claws; bats at your cursor twice like
  it's a toy.
- **Shy peek** (~8%) — pokes out partway, sways curiously… and chickens out.
- **Hint** (~7%) — just the toes tip out of the notch for a moment. Did you
  see it? Maybe not.

Every move also plays at a randomized tempo, so no two ever look quite the
same.

## Styles & flavors

Pick the cat's look and motion personality with env vars:

```sh
CATPAW_STYLE=socks CATPAW_FLAVOR=feline swift run
```

- `CATPAW_STYLE` — **socks** (default; charcoal arm, white paw — tuxedo
  vibes), **lilac** (warm lilac-gray tabby), **ginger** (creamsicle tabby).
- `CATPAW_FLAVOR` — **feline** (default; lazy wind-ups, lightning strikes,
  supple bowing limb), **arcade** (crisp video-game timing), **toon**
  (rubber-hose cartoon: huge stretch, wild overshoot).

The rest of the time it stays hidden — so it's a little surprise, not a
nuisance. A short cooldown stops rapid clicks from retriggering it. And every
few minutes (4–9 min, randomized) the paw does a slow sleepy stretch on its
own, because cats do what they want. Disable that with `CATPAW_IDLE=0`.

## Run

```sh
swift run
```

- Look for the **🐾** in the menu bar.
- **Test pounce now** (menu) fires a random move on demand at your cursor —
  handy for testing without waiting on the 40% roll.
- **Quit** from the same menu.

Want a guaranteed snatch on every double-click while trying it out:

```sh
CATPAW_CHANCE=1 swift run     # 0.0–1.0; default 0.4
```

## How it works

- **The illusion** — the notch is an opaque hardware cutout, so nothing renders
  there. A transparent, click-through window floats *above* the menu bar; the
  paw's shoulder is tucked up inside the notch region (hidden), and only the
  reaching arm + paw emerge below it.
- **Double-click anywhere** — `NSEvent.addGlobalMonitorForEvents(.leftMouseDown)`
  with `clickCount == 2`. Global **mouse** monitoring needs **no** Accessibility
  or Input-Monitoring permission (only *key* monitoring does), so this is
  permission-free.
- **The moves** — each move is a list of `(pose, duration, ease)` keyframe
  segments played back by a tiny interpolator: anticipation wind-up before the
  lunge (`outBack` pop), a fast accelerating "yoink" retreat (`inCubic`), and
  area-preserving squash-and-stretch throughout. The arm aims directly at the
  cursor via `atan2`, clamped to a downward reach, with a little random
  overshoot each time so no two snatches look identical.
- **The limb** — the arm is a ribbon swept along a cubic-bezier spine, tapered
  shoulder→wrist, with an animated `bow` (it coils before a strike, goes taut
  during it, and slinks back curved) and a `wrist` joint so the paw cocks and
  flicks with follow-through instead of moving like a stick.
- **Art** — pure vector drawing, no image assets: gradient-shaded fur with a
  plush dark outline, tabby rings that ride the curved spine, a fluffy
  scalloped wrist cuff, a heart-shaped center bean with a sparkle, and claws
  that slide out over the toes only on the grab.
- **Agent** — `setActivationPolicy(.accessory)` → menu-bar only, no Dock icon.

### Notch geometry
`NSScreen.safeAreaInsets` + `auxiliaryTopLeft/RightArea`. Falls back to a faked
notch on non-notch Macs so it demos anywhere.

## Dev

Render the paw poses to a PNG without launching the GUI (art check):

```sh
CATPAW_SNAPSHOT=1 swift run              # writes paw_poses.png to $TMPDIR
CATPAW_SNAPSHOT=/path/out.png swift run  # or to an explicit path
```

## Not done yet (natural phase 2)

- **Snatch real UI elements** instead of just the cursor point — needs the
  **Accessibility API** (`AXUIElement`) + user permission.
- Sound, more paw personalities (angry flurry? slow creep?), a settings UI for
  the chance & cooldown.
