# 🐾 CatPaw

A cat lives behind the edge of your screen. Now and then, when you
double-click, a paw comes out and bats at your cursor. Or a face, to see what
you're up to.

![A sneak attack on the cursor, a paw batting a ball of yarn, bringing a key and stealing a fish, then a happy face, a cat washing its ears, and a calico being petted](docs/demo.gif)

The paw itself changes from visit to visit: chubby, jelly-beaned, mochi-round or
fluffy. Or pick your favorite and it stays that way.

It comes from behind the notch if your screen has one, and otherwise from the
nearest edge. Its legs are only so long: if you are too far away to reach, it mostly just watches you, or waves. It follows the cursor while it plays, and it notices when you
[touch it](#touching-the-cat). No permissions needed, no Dock icon, and no CPU use while the cat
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
| **Sneak Attack** | Stares, wiggles, ducks, pounces. Pet it in time and it forgets why it came |
| **Wash Up** | Licks a paw, does behind the ears, notices you looking |
| **Peekaboo** | The whole face, watching your cursor. A slow blink means it likes you |
| **Big Yawn** | What a face turns into after eleven at night |
| **Sneeze** | Bless you |
| **Swish Tail** | Please don't pull it |

A tap leaves a paw print that fades after a moment.

Every 4–9 minutes it may also do something small on its own, unless you have
been away from the computer. When you come back to a Mac that has been asleep for
five minutes or more, it waves hello.

### Toys

All three are in the menu.

- **Give a Treat** drops a fish at your cursor, or as close as the paw can get. It won't be there for long.
- **Ball of Yarn** rolls out on its thread. Grab it and throw it. If it goes too far,
  the cat reels it back in. It plays in short bursts and soon takes the ball home; throwing
  it buys you a few more seconds.
- **Laser Pointer** turns the cursor into a red dot for a few seconds. Click to switch
  it off.

### Gifts

Every few hours a paw pushes something out from behind the edge near you: a button, a feather,
somebody's key. **Click it to keep it.** The paw leaves it there for a few seconds, then comes
back for it. There are eight to find, and they come sooner the more you pet, feed and play with
the cat. Your collection is in the Diary. With Reduce Motion on, they only come after
you have been petting.

### Touching the cat

- **Pet it.** Rub the cursor over its face, or over a paw that is waving, kneading,
  stretching or showing its toes. It leans in, works its toes and stays for as long as you keep
  going. It also waits a moment before leaving if your cursor is close.
- **High five.** Click a waving paw and it claps back. The third click gets you
  swatted. These clicks don't reach whatever is under the paw.
- **Boop its nose.** Twice is fine.
- **Pull its tail** and you'll have to explain yourself.
- **Click any other paw** and it pulls back. The click goes through as usual.

It writes the important things down in its **Diary**, in the menu.

## Settings

- **Name:** whatever it will answer to. Nothing, probably.
- **Look:** Drawn, or one of two cats made of pictures: **Real Kitten**, a fluffy ginger you could mistake for a photo,
  and **Film Star**, a round grey with amber eyes, straight out of an animated film. They do everything the drawn cat
  does, and play with real things: their fish, yarn, laser dot, hearts and gifts look the part too.
- **Coat** (of the drawn cat): Charcoal, Ginger, Peach, Tan, Lilac, Silver, Tuxedo, Snow, Siamese,
  Midnight, Marmalade or Calico.
- **Dresses up for the holidays:** in December, at Halloween, at New Year, and
  once a year on the day it moved in.
- **Paw** (of the drawn cat): Chubby, Jelly Beans, Mochi or Fluffy, or a different one every visit.
- **Reacts to double-clicks:** how likely it is to come out (40% by default).
- **Temperament:** Gentle, Snappy or Bouncy.
- **Hides behind:** the notch if it can reach you from there, the top edge, or whichever edge
  is nearest.
- **Purrs through the trackpad** while you pet it, if yours has haptic feedback.
- **Paw size, unprompted visits (hellos included), open at login.**

**Nap for an Hour** in the menu gives you some peace. Wake it early and it yawns at you. With Reduce Motion turned
on in System Settings, the cat keeps to small moves by the edge.

## Development

```sh
swift run CatPaw                           # run from source
swift run CatPaw -coat ginger -chance 1    # override settings for one launch
swift run CatPaw play peekaboo -design film   # or real; the drawn ones being tried out work too
swift run CatPaw play chase                # one trick at the cursor, then quit
swift run CatPaw play boop 900 400         # …or at a fixed point (y goes up)
swift run CatPaw play peekaboo             # also: hunt, wash, yawn, sneeze, tail, treat, yarn, laser, gift
swift run CatPaw render previews           # every coat, trick and touch as images
swift run CatPaw render-designs previews   # the same for the other looks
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
  paw can follow a moving cursor. It is deterministic given a random seed. The
  face, the tail and the toys work the same way; each is a `Visitor`, and an `Act`
  names everything that can happen.
- **`Stage/`** — `Perch` picks where the paw comes from. The window is
  click-through except right on a face, a tail, a waving paw, a gift or the yarn. It sits above the
  menu bar and exists only while the cat is out, drawing at the display's refresh
  rate.
- **`Art/`** — `PawArtist` turns a pose into flat vector shapes. The arm and paw
  share one centreline, so the wrist bends without a seam. `PawStyle` holds the
  proportions of each of the four paws. A raised paw grows
  slightly and its shadow softens, which is what makes a tap look like a tap.
  Costumes are passed in, so nothing that draws depends on the date.
- **`Art/Pictures/`** — The Real Kitten and the Film Star. An arm or a tail is one long picture, cut into short
  strips that follow the same centreline as the drawn one. Ears, toes and yawns go through a few frames that were made
  beforehand; eyes are put together on the spot, so they can look anywhere. The two share their toys and gifts
  (`PictureThings`). Their yarn is a ball that really rolls: `Wool` lights and dyes it anew for every frame, from a map
  of the wound wool that `scripts/wool.py` works out. The pieces are in `Pictures/`.
  `scripts/pictures.py` cuts them out of the original artwork, which was generated by an AI image model and is too large to keep
  here: `uv run --with numpy --with opencv-python-headless scripts/pictures.py build/mockups/artwork`.
- **`App/`** — `Cat` decides when to come out; the rest is menu and settings.
