# Goldie website

A single static page, with no build step. Open it with any static web server, for example:

    python3 -m http.server 8000

- `index.html`, `style.css`: the page.
- `dog.js`: how Goldie moves, ported from `DogBrain.swift`.
- `page.js`: the meadow, the pretend Mac desktop and the download window.
- `art/`: pictures. All except the icon and the `popup-` ones are drawn by `tools/make_sunny.py <folder of the app> <art folder>`, which needs numpy and Pillow.

The download buttons in `index.html` point to version 1.3. Change both links for a new version.
