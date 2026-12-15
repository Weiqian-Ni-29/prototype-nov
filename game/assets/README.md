# Asset sources — MVP 0.2.0

All third-party artwork admitted in this upgrade is CC0: modification, commercial games and public source redistribution are allowed. Original notices and full CC0 text are in `licenses/`. Exact archive hashes, versions, selected files and adaptations are in `characters/sources.json` and `nature/sources.json`. Preparation tools enforce the reviewed input hashes. No paid Extra/Source tier, subscription, Mixamo or Quaternius assets are included.

| Runtime assets | Author and reviewed free version | Adaptation |
| --- | --- | --- |
| Six humanoid GLBs, weapons | Kay Lousberg, Adventurers Free 2.0 | 23 standardized bones, palette/identity accessories, 19 selected clips per model |
| Human animation data | Kay Lousberg, Character Animations Free 1.1, Rig_Medium | Five categories; matched same-author rest poses; horizontal root motion removed |
| `wolf.glb` base mesh | crownjoshua, OpenGameArt `Wolf_1.zip` | Repaired legacy bind space, mirror, normalized top-four weights, clean FK rig; all 13 clips and collar/face details authored here |
| Thirteen `nature/` models and atlas | Kay Lousberg, Forest Nature Pack Free 1.0 | Original geometry and atlas unchanged; runtime scale/orientation and muted palette shader |

Source pages: [Adventurers](https://kaylousberg.itch.io/kaykit-adventurers), [Animations](https://kaylousberg.itch.io/kaykit-character-animations), [Forest Nature](https://kaylousberg.itch.io/kaykit-forest), [Wolf](https://opengameart.org/content/wolf-low-poly-rigged).

`boar.glb`, `lurker.glb`, `spider.glb` and `swarm.glb` are original project meshes, skins, rigs and 13 clips per family, reproducible with `tools/build_creature_assets.py`. Hex geometry, soil/surface shaders, ruins, reeds, ocean, palette shaders and PCM audio are project code. No third-party scripts or external sound samples were introduced.

`portraits/` contains original illustrations generated with the built-in image_gen tool. The title illustration and two additional profession portraits were generated on 2026-11-05. Art direction is recorded in `portrait-prompts.md`. Noto Sans SC is from [google/fonts](https://github.com/google/fonts/tree/main/ofl/notosanssc), under `fonts/OFL.txt`.

`story/` contains original widescreen scene illustrations generated with the built-in image_gen tool. The three `opening-*.png` images paint the protagonist into each opening scene. Other images provide locations and terrain backdrops for the game's character portraits.

`ui/inventory-items.png` contains original item icons generated with the built-in image_gen tool. The inventory uses shared icons for the three equipment slots and for relics.

`portraits/mattes/` contains grayscale opacity masks derived from the existing portraits using U²-NetP and refined around clothing and props. The dialogue shader uses the original portrait colors and samples these masks for opacity only.

## Card and story art refresh

The four chapter paintings, cover, shutters, compass board, six walking frames, four battle poses, painted titles and ink swatches are original ImageGen artwork. [Generation prompts](atlas/prompts.json) accompany the PNGs. The chapter paintings illustrate encounters and provide the distant scenery and local palette for the 3D maps. The earlier [single-map paintings](story/map-prompts.json) remain in the source tree.

The 33 new Sculta meshes for the four extended districts are original geometry. [atlas_sculta.mjs](../../tools/atlas_sculta.mjs) defines the buildings, mechanical parts, vehicles and bridges. [atlas_diorama.gd](../scripts/presentation/atlas_diorama.gd) assembles and animates each district.

The three 1K diffuse JPEGs in `atlas/surfaces/` come from [Poly Haven under CC0](https://polyhaven.com/license). [Weathered Planks](https://polyhaven.com/a/weathered_planks) by Dario Barresi and Dimitrios Savva covers the shipyard decks. [Cobblestone Floor 001](https://polyhaven.com/a/cobblestone_floor_001) by Rob Tuytel covers the garden paths. The mine and the clock district use [Stone Floor](https://polyhaven.com/a/stone_floor) by Dimitrios Savva. The original scans are stored unchanged. The [street shader](../scripts/presentation/atlas_road.gdshader) tints them at runtime with the corresponding chapter painting.

The larger districts add nine original landmark components from [outposts_sculta.mjs](../../tools/outposts_sculta.mjs) and twelve patrols from [district_sculta.mjs](../../tools/district_sculta.mjs). The engine renders their enemy card portraits from the animated GLB files using [render_patrols.gd](../../tools/render_patrols.gd).

The interactive maps and battle boards use original meshes in [sculta](sculta/). The [build scripts and asset notes](../../docs/sculta.md) describe how Sculta 0.4.6 generates meshes and instance transforms, how the animation tracks are packed into GLB, and how the game projects route controls and tiles. The game loads those assets directly.

The folding glider, deck dispenser, ratchet, chain rails, lamp posts, finial and brass-edged card are original Sculta meshes. The card uses the existing illustrated faces, lettering and lantern back. Godot prints the card details onto the front surface at runtime. The paper and landing sounds are synthesized in `scripts/presentation/sound.gd`.

The menu title uses `atlas/lettering.png`, with chapter lettering in `atlas/districts.png` and three brush strokes in `atlas/ink.png`. Live text uses [LXGW WenKai Medium](https://github.com/lxgw/LxgwWenKai) for dialogue and controls, [Ma Shan Zheng](https://github.com/google/fonts/tree/main/ofl/mashanzheng) for calligraphic headings and Noto Sans SC for compact combat numbers and additional glyphs. The unmodified fonts ship with [LXGW's license](fonts/LXGWWenKai-OFL.txt), [Ma Shan Zheng's license](fonts/MaShanZheng-OFL.txt) and [Noto's license](fonts/OFL.txt).

The [courier carrying a lantern](portraits/harvest/courier.png) was generated with the built-in ImageGen tool using the original hero and the [Mend illustration](ui/item-icons/spell_mend.png) as references. The journey screen uses the transparent portrait for encounters without a named speaker. Godot applies the chosen coat dye, animates the light and draws the swinging house number over the dock painting.

The nine `audio/atlas_*.wav` files use locally synthesized PCM audio. Run `python tools/build_atlas_audio.py` with NumPy installed to rebuild them. Godot loops the water, wind, rain and forge recordings. The other cues play on footsteps, valve releases, bells, ticks and gate closures.

The new card faces in `ui/card-art/` and the repainted story scenes, portraits, expression sheets and card back were made with the built-in ImageGen tool. The original [Mend illustration](ui/item-icons/spell_mend.png) was the paint reference. The shared prompt asked for broad angular value masses, opaque gouache strokes, dry-brush grain, colored shadows, and concentrated accent light. Repaints used the existing assets to retain character identity, scene framing, alpha cutouts, and sprite positions. New spell and defense illustrations use each card's action as the subject and prioritize readability at thumbnail size.

Godot and its components retain their notices in `licenses/`. Standard export templates are used. No editor, Blender, original download archive, access token or paid source pack is shipped.
