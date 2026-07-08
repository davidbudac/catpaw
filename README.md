# 🐾 CatPaw

A tiny macOS proof-of-concept: a cat paw lives *behind* the notch. Runs as a
menu-bar background agent (no Dock icon). When you **double-click anywhere**,
there's a **~40% chance** the paw lunges out and snatches at your cursor, then
retreats. The rest of the time it stays hidden — so it's a little surprise, not
a nuisance. A short cooldown stops rapid clicks from retriggering it.

## Run

```sh
swift run
```

- Look for the **🐾** in the menu bar.
- **Test snatch now** (menu, or ⌘-independent) fires a snatch on demand at your
  cursor — handy for testing without waiting on the 40% roll.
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
- **The snatch** — a keyframed timeline (peek → lunge → grab → retreat) with
  eased motion (`outBack` pop on the lunge, `inOutCubic` retreat) and
  area-preserving squash-and-stretch. It aims the arm directly at the cursor via
  `atan2`, clamped to a downward reach.
- **Art** — pure vector drawing, no image assets: gradient-shaded fur, pink
  jelly beans, cream claws that extend only on the grab.
- **Agent** — `setActivationPolicy(.accessory)` → menu-bar only, no Dock icon.

### Notch geometry
`NSScreen.safeAreaInsets` + `auxiliaryTopLeft/RightArea`. Falls back to a faked
notch on non-notch Macs so it demos anywhere.

## Dev

Render the paw poses to a PNG without launching the GUI (art check):

```sh
CATPAW_SNAPSHOT=1 swift run    # writes paw_poses.png
```

## Not done yet (natural phase 2)

- **Snatch real UI elements** instead of just the cursor point — needs the
  **Accessibility API** (`AXUIElement`) + user permission.
- Sound, more paw poses / personalities, a settings UI for the chance & cooldown.
