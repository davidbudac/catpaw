# The website

`public/` is the site: static files, no build step. Put it on any host that serves `.wasm` as
`application/wasm` and compresses it (4.1 MB on disk, 1.5 MB compressed).

The cat on the page is the app's own. `engine/` compiles the app's `Motion`, `Art` and `Perch.swift`
to WebAssembly without changing them, and `public/cat.js` paints what comes out. When the cat in the app
learns something, `engine/build.sh` teaches it to the page.

## Before selling

- **Price and checkout:** for now the app is free, and the button on the certificate downloads it. To charge, change
  `SHOP` at the top of `public/app.js`, and the price, the words next to it and the button's `href` and `download` in
  `index.html`.
- **The name:** replace `Tommi` in the pages in `public/`, change `NAME` in `public/app.js`, then render the
  film again with the new name.
- **The address:** `og:url` and `og:image` in `index.html`, and `server_name` in `deploy/nginx.conf`.
- **The small print:** a shop needs an imprint. And whatever sees something of a visitor or a customer has to be in
  `privacy.html`: a checkout, statistics, a new host.

## The film

    cd film && npm install
    node render.mjs --name Tommi     # film.mp4, its poster and share.jpg, in public/media
    node render.mjs --quick          # four frames a second, in film/.work, to check a change
    node render.mjs --only yarn,bed  # just the frames of those scenes

The scenes are a list at the top of `film.js`. The music and noises are in `sound.mjs`, made from scratch, so
there is nothing to license. Needs Chrome.

## Looking at it

    node serve.mjs

## Where it lives

    deploy/deploy.sh                 # public/ to /var/www/catpaw on the server

Deploying also fetches the newest release's disk image to `public/CatPaw.dmg` (needs `gh`), so deploy again after a
release. Until then new owners get the older one, which updates itself.

https://catpaw.davidbudac.com, behind nginx (`deploy/nginx.conf`) and the Cloudflare tunnel.

Cloudflare has browsers keep scripts for four hours, but `index.html` and `cat.wasm` are always new. When
`cat.js` and `cat.wasm` change together, count up the number after `app.js?` in `index.html` and `cat.js?` in `app.js`, or
somebody who was just here gets the old script with the new cat.

The name and email address in `privacy.html` are in `/var/www/catpaw-contact.html` on the server, and not in this
repository, which everybody can read. `deploy/contact.example.html` shows what goes in it.
