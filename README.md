# 🐾 CatPaw

A cat lives behind the edge of your screen. Now and then, when you
double-click, a paw comes out and bats at your cursor.

![A paw waving, batting at the cursor, chasing it, and making biscuits](docs/demo.gif)

The paw itself changes from visit to visit: chubby, jelly-beaned, mochi-round or
fluffy. Or pick your favorite and it stays that way.

It comes from behind the notch if your screen has one, and otherwise from the
nearest edge. If you are too far away to reach, it just waves. It follows the cursor while it plays, and it notices when you
[touch it](#touching-the-paw). No permissions needed, no Dock icon, and no CPU use while the cat
is hiding.

## Install

Needs an Apple silicon Mac with macOS 14 or later. Open `CatPaw-<version>.dmg`
from the [latest release](https://github.com/davidbudac/catpaw/releases/latest)
and drag CatPaw to Applications.

Or build it yourself with Xcode or its command line tools:

```sh
./scripts/make-app.sh
open build/CatPaw.app
```

Look for the paw print in the menu bar. If the icon is hidden behind the notch,
open the app a second time to get Settings.

## What it does

| Trick | |
| --- | --- |
| **Boop** | Sneaks up, hesitates, one soft tap |
| **Bap Bap Bap** | Two to four quick taps from alternating sides |
| **Chase the Cursor** | Follows you around for a few seconds, taking swipes |
| **Wave Hello** | Peeks out and waves with its toes spread |
| **Investigate** | Creeps over, feels around, loses interest |
| **Shy Peek** | Looks both ways, chickens out |
| **Just the Toes** | Did you see it? |
| **Make Biscuits** | Both paws, kneading |
| **Big Stretch** | Only when it feels like it |

A tap leaves a paw print that fades after a moment.

Every 4–9 minutes it may also do something small on its own, unless you have
been away from the computer. When you come back to a Mac that has been asleep for
five minutes or more, it waves hello.

### Touching the paw

- **Pet it.** Rub the cursor over a paw that is waving, kneading, stretching or
  showing its toes. It leans in, works its toes and stays for as long as you keep
  going. It also waits a moment before leaving if your cursor is close.
- **High five.** Click a waving paw and it claps back. The third click gets you
  swatted. These clicks don't reach whatever is under the paw.
- **Click any other paw** and it pulls back. The click goes through as usual.

## Settings

- **Coat:** Charcoal, Ginger, Peach, Tan, Lilac, Silver, Tuxedo, Snow, Siamese
  or Midnight.
- **Paw:** Chubby, Jelly Beans, Mochi or Fluffy, or a different one every visit.
- **Reacts to double-clicks:** how likely it is to come out (40% by default).
- **Temperament:** Gentle, Snappy or Bouncy.
- **Hides behind:** the notch if it can reach you from there, the top edge, or whichever edge
  is nearest.
- **Paw size, unprompted visits (hellos included), open at login.**

**Nap for an Hour** in the menu gives you some peace. With Reduce Motion turned
on in System Settings, the cat keeps to small moves by the edge.

## Development

```sh
swift run CatPaw                           # run from source
swift run CatPaw -coat ginger -chance 1    # override settings for one launch
swift run CatPaw play chase                # one trick at the cursor, then quit
swift run CatPaw play boop 900 400         # …or at a fixed point (y goes up)
swift run CatPaw render previews           # every coat, trick and touch as images
swift test
```

`render` is the quickest way to judge a change to the art or the motion: it draws
each trick as a strip of frames, along with some petting and poking.

### Releasing

```sh
CATPAW_NOTARY_PROFILE=<profile> ./scripts/release.sh 2.1
```

builds a signed and notarized `build/release/CatPaw-2.1.dmg` for Apple silicon. It
needs a Developer ID Application certificate and a login saved with
`xcrun notarytool store-credentials`.

### How it fits together

- **`Motion/`** — A `Move` is written as a list of `Beat`s ("hover near the
  cursor with the paw raised", "tap"). Beats only set targets; a spring simulation
  moves the paw toward them, so momentum carries from one beat to the next and the
  paw can follow a moving cursor. It is deterministic given a random seed.
- **`Stage/`** — `Perch` picks where the paw comes from. The window is
  click-through except right on a waving paw, sits above the menu bar, and exists
  only while a paw is out,
  drawing at the display's refresh rate.
- **`Art/`** — `PawArtist` turns a pose into flat vector shapes. The arm and paw
  share one centreline, so the wrist bends without a seam. `PawStyle` holds the
  proportions of each of the four paws. A raised paw grows
  slightly and its shadow softens, which is what makes a tap look like a tap.
- **`App/`** — `Cat` decides when to come out; the rest is menu and settings.
