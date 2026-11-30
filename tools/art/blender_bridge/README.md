# IMPERATHEN GitHub → Blender

Isolated data inbox, derived from the Continuum KI Blender Bridge v0.2.0
method. The original extension and `device-ai` inbox remain unchanged.
The original ZIP SHA256 is
`5e566485bbf401e100f63847d67d72597988d507daa4690c963cce9c60d9e139`.
Original source: `Ullmann27/device-ai`, branch
`chatgpt/blender-bridge-20261114`, `blender_bridge/`.

`imperathen_blender_bridge` is GPL-3.0-or-later, matching the original
extension manifest. The schema validator derives from its `bridge_protocol.py`.
Only project `IMPERATHEN` is accepted. Supported inbox shapes are cube, sphere,
ico, cylinder, cone, torus, plane and text; the original sci-fi macros and
OpenRouter pathway are deliberately absent from this project adapter.

The limits remain 100,000 bytes, 40 entries and 12 lights. JSON never executes
Python, reads local files or contains access keys. TLS verification stays on.
Automatic polling is opt-in, every 30 seconds. A repeated ID with identical
bytes creates nothing; changed bytes require a new ID. Existing objects,
the current camera and render settings remain intact.

Build the extension using Blender's extension build command inside the addon
directory. Install the resulting ZIP through Preferences → Extensions →
Install from Disk. Allow Blender network access, open the 3D View sidebar,
IMPERATHEN, and choose **ChatGPT-Auftrag laden**. No API key is required.
The fixed inbox is `jobs/current.json` on
`feature/imperathen-blender-production-20261130` in `Ullmann27/Imperathen`.
Changes to the source branch require a deliberate endpoint update and rebuild.

The table in the inbox is a connection fixture, not a completed game asset.
Production uses the separately reviewed Blender-Python authoring tools.
Desktop verification does not establish connectivity to an Android Blender
installation or acceptance of a model inside the Android game.
