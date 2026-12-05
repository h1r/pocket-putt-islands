# Pocket Putt Islands

A 3-hole 3D floating-island mini-golf diorama built with **Blender 5.3** and **Godot 4.7** (GL Compatibility / WebGL2-ready) for families playing together on desktop or mobile browsers.

## Quick Start (Play Locally)
- **Fastest:** Double-click `play.bat` to launch directly into the game.
- **In Godot Editor:** Open Godot 4.7 → **Import** → select `project.godot` → press **F5**.

## Controls (Mouse or Touch)
- **Putt:** Drag back from near your ball (slingshot-style) and release. Drag back onto the ball to cancel a shot.
- **Orbit Camera:** Drag away from the ball, right-click drag, or tap the big **◀ / ▶** corner buttons.
- **Zoom (Desktop):** Scroll wheel.
- **Top-Right Buttons:** Switch **Day / Sunset / Starry Night**, restart current turn, or return to the Family Roster menu.
- **Fence Button (HUD & Menu):** Toggle **Bumper Mode** per player (pops up golden safety guardrails and enables a forgiving magnetic cup for younger players).

## Included Blender Source Kit
- `blender/pocket_putt_kit.blend` contains all 17 sculpted diorama models (Duck, Frog, Dino, toadstool bumper, bowling pin, golden star, windmill + blades, lighthouse, trees, flowers, sailboat, clouds, rocks, flag, floating island cliff).
- Re-run `blender/generate_assets.py` via Blender headless anytime to regenerate or customize models.

## Hosting on a Website (Mobile & Desktop)
1. In Godot 4.7, open **Project → Export → Add... → Web**.
2. Keep **Thread Support** disabled (single-threaded export) so it runs on any static host (GitHub Pages, Netlify, Cloudflare Pages, itch.io) without custom `COOP`/`COEP` headers.
3. Export `index.html` into a folder and upload it to your site.
