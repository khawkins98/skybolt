# Art direction

Built-in Imagegen, December 2026. Images used in the lobby and as icons. No numeric teaching content. Renderers for the browser edition live in `src`; the Godot 4.8 desktop renderers live in `godot/world.gd`, `godot/actors.gd`, `godot/actors/` and `godot/bosses.gd`. The blue courier and block chasers are original to this project.

## public/art/hero.webp

Create a stunning polished original AAA kids adventure game KEY ART wallpaper, full bleed 16:9 landscape, absolutely NO TEXT, NO LOGOS, NO HUD. Premium cinematic stylised 3D render with gorgeous volumetric light, brilliant cobalt and cyan blue sky, lime green blocky floating grass islands and huge puffy ivory sunlit clouds, vibrant saturated arcade palette. Feeling of flight, sunshine and sky-high speed. A vast sky world of floating cubic islands connected by wood bridges above the clouds, voxel blocky waterfalls, tufts of square grass and red and white little block flowers, stone brick medieval fort turrets with blue pennants on cliff islands, layered aerial perspective. Like hand-crafted detailed 3D toy diorama come alive with glossy bevelled edges, cartoon proportions, movie-quality materials, ambient occlusion and powerful golden rim lighting, sparks and gold square particles flying through the air. No outlines. Sunny rich contrast.
Composition strictly designed for game menu backdrop: concentrate ALL the action on the RIGHT 58% of the image. Keep the left 42% tranquil mostly rich blue sky with a few clouds, faint distant blue silhouettes of floating islands lower left, negative space. On the RIGHT at x=70%, a single absolutely iconic large adorable original blue racing robot hero with HUGE softly bevelled cubic blue helmet head, tiny yellow lightning decal on side, chunky round ear pieces, wide reflective almost black dark navy visor with two glowing cyan friendly vertical oval eyes, no mouth, a fluttering golden yellow scarf, small athletic cuboid blue body, white and navy details, oversized chunky block gauntlets and chunky blue boots. Dramatic close-up foreshortening, fully visible from head to toe, the hero fills 63% height, helmet centre at about 68% across and 39% down. It's mid sprint LEAPING toward camera to the left off a grassy voxel ledge, one fist punching forward toward viewer, knees bent, other hand triumphantly carrying a long flagpole with a LARGE beautiful bright scarlet red waving fabric flag fluttering behind him high at top right with a white lightning bolt emblem, readable silhouette against the sky. Dynamic low-angle view. Farther behind him to the right a couple of MUCH smaller funny cute lime green cubic zombie creatures with purple shirts in playful pursuit on the grassy cliff top. Some chunky shiny golden coins with embossed stars tumbling in air along the trajectory near the lower midground. Foreground at lower right is a sunny lush chunky block-built grass cliff edge with individual green blades and dirt cubes breaking away into sky. One beautiful landmark castle on island with a blue banner in middle distance at x=48%, centre left behind hero. Epic, bright, playful, very legible and crisp. No existing franchises, no writing or letters, no watermark, no frame.

## public/art/logo.webp

Create a single ultra high quality clean TYPOGRAPHIC LOGO for an original high-energy kids 3D platformer game, isolated on transparent background. Wide landscape lockup about 2.65:1. Fill entire width. Text exactly "SKYBOLT" on top, "ISLAND RUSH" below. The main word SKYBOLT is on ONE line, huge thick very chunky, dynamic forward-italic bevelled, cartoon 3D capital letters with strong dark midnight-blue outline and deep navy 3D extrusion below, slightly arching, like the beautiful readable custom lettering on a premium console action racing game cover. SKY letters are glossy WHITE and pale ice blue at bottom with rich ocean blue sides. BOLT letters are shiny bright golden YELLOW with orange gradient bottoms and amber sides. Incorporate a sharp electric gold lightning bolt as an accent between Y and B that juts up above and a little below without ever obscuring letters. Just below is a single smaller second line with the exact words "ISLAND RUSH" in highly legible crisp white uppercase thick italic block lettering with some tracking inside a slim midnight navy blue angular sporty ribbon with bright cyan edge trim, small gold four-point sparkle on each side. The two rows form one tightly integrated title. Very polished, cool cartoon style, professional toy-like clean lines and bright crisp edge highlights, energetic fun motion. NO extra graphics, NO icons besides lightning and sparkles, NO illustration behind, NO scene, NO other words. Transparent outside logo.

## public/art/icons.webp

Create a game icon sprite atlas. Isolated transparent background. Square canvas divided into exactly FOUR equal parts (2 columns 2 rows). Render 4 different UI sticker-like 3D icons from this illustrated videogame floating on TRANSPARENT EMPTY background. Every icon is absolutely separate, centered in its own quarter with ample transparent padding around. Single icons, no frames, no enclosing shapes. Each icon fills 80% of its own cell equally. Professional studio-lit polished toy-like colourful 3D objects, slight exaggerated perspective, rounded bevels, simple high-contrast shapes that read at tiny size, same bright style as reference image.
TOP LEFT = a pair of fluttering crossed red and blue little race flags on short crossed silver poles with gold finials, red flag on left with white lightning bolt emblem, blue flag on right. TOP RIGHT = just the goofy adorable slightly tilted voxel green zombie head from reference with wide mouth and two white eyes. BOTTOM LEFT = just the cute blue robot helmet head with yellow lightning bolt, blue glowing eyes and hint of yellow scarf, facing viewer, happy. BOTTOM RIGHT = a single shiny gold coin with raised golden star in the middle, slight 3/4 view. No text. Transparent outside. No other objects or scenery.

## Skybolt visual style guide & Gemini (Nano Banana) workflow

Original lobby key art, logo and UI icons above were made with built-in Imagegen (December 2026). The app icon (`public/art/app-icon.webp`, `godot/assets/app-icon.png`, `godot/assets/icon.icns`) and squad portrait atlas (`public/art/avatars.webp`) were generated in a Gemini session using the `image-generator` subagent (Nano Banana).

### Visual style lock

- **Aesthetic:** Glossy Pixar-meets-voxel 3D toy render: softly bevelled cubic silhouettes, rich studio lighting, warm sunlight with golden rim light, soft knit scarf texture, zero ink outlines, zero text/letters/watermarks.
- **Core palette:**
  - Cobalt Blue `#0960f4` (hero & squad armour)
  - Electric Cyan `#57faff` (Lucian/Pip eyes, visor glow, UI accents)
  - Sunny Gold `#ffbf16` (lightning bolt decal, Lucian's scarf, Sky Jail padlock & rim glow)
  - Deep Navy `#061944` (reflective visors, UI backing, shadows)
  - Mint Green `#79ff9e` (Jet's visor eyes, Science/boost highlights)
- **Always pass references:** Attach `public/art/hero.webp` and `public/art/icons.webp` to every Wave 1 brief so new assets share the same bevels, materials, lighting and proportions.

### Two-wave consistent character-state workflow

1. **Wave 1 (base portraits & icon):** Generate 1:1 edge-to-edge renders in parallel (`Lucian`, `Pip`, `Nova`, `Jet`, and the app icon), giving each teammate one distinct silhouette cue (Lucian: white brow plate + gold bolt + yellow scarf; Pip: twin white/cyan antennae + cyan eyes; Nova: silver-white gold-lensed brow goggles + gold eyes; Jet: cyan-tipped aero fin crest + mint eyes). Inspect every output before moving on.
2. **Wave 2 (state variants):** Pass each character's exact Wave 1 image as the sole primary visual reference to generate matching state variants (e.g., Sky Jail). Lock helmet, accessories, scarf and proportions; swap mood/backdrop/props (warm golden-amber cell glow, chunky metallic bars, robot hands gripping bars, golden padlock, worried puppy-dog eyes).
3. **Note on `image-generator` output:** The tool writes timestamped `.jpg` files directly into the conversation artifact directory; copy/pack them afterward with Python PIL instead of asking the artist subagent to move files.

### Packing & syncing

- **Squad portrait atlas (`public/art/avatars.webp`):** `2304 × 512` RGBA WebP (quality 92), 9 columns × 2 rows of `256 × 256` tiles with 4× supersampled anti-aliased rounded corners (`radius = 36`).
  - Columns `0..5`: Player 1 skins (`Sky`, `Ranger`, `Solar`, `Star`, `Blaze`, `Frost`)
  - Columns `6..8`: Teammates (`Pip`, `Nova`, `Jet`)
  - Row 0 (`y = 0`) = `OK`; Row 1 (`y = 256`) = `JAILED` (matching the selected skin's helmet, hands and eyes!)
- **3D squad & zombie archetypes ([kit.gd](../godot/actors/kit.gd), [actors.gd](../godot/actors.gd)):**
  - Blue Team: Lucian (white brow plate + gold bolt, classic twin jetpack, chosen skin & scarf), Pip (nimble turquoise-mint scout, tall twin antennae + lime bulbs, lime scarf, round explorer dome pack), Nova (tall electric-violet tech specialist, oversized silver-white gold-lensed goggles, berry-pink scarf, golden star-radar pack), Jet (broad pearl-white & cobalt rocket ace, swept cobalt aero fin crest, cobalt ears/trim, orange scarf, twin swept rocket wings with mint wingtip thrusters).
  - Red Team (Capture the Flag): distinct red/crimson/coral/orange-red palettes sharing the same four headgear variants.
  - Zombies (Zombie Run): Classic Moss Shambler (moss patches, lime/violet), Traffic-Cone Chomper (tilted striped cone, olive/slate), Pirate Bandana Runner (scarlet bandana + eye patch, mint/plum), Miner Bruiser (yellow hard hat + glowing cyan headlamp, aqua/indigo).
- **App icon:**
  - `public/art/app-icon.webp`: `512 × 512` RGBA rounded squircle WebP (`radius = 112`).
  - `godot/assets/app-icon.png`: `512 × 512` RGBA PNG referenced by `config/icon` in `godot/project.godot`.
  - `godot/assets/icon.icns`: Apple HIG ~82% inner rounded squircle (`840 × 840`, `radius = 188`) with soft navy drop shadow on a `1024 × 1024` transparent canvas, exported as `16/32/128/256/512` + `@2x` into a temp `.iconset` and compiled with `/usr/bin/iconutil -c icns -o godot/assets/icon.icns Skybolt.iconset`. Referenced by `config/macos_native_icon` in `godot/project.godot`.
- **Sync mirrors:** Run `npm run bank:sync` after adding or changing any `.webp` in `public/art/` so `godot/assets/` stays in sync, then verify with `npm run bank:check`.

## public/art/app-icon.webp (and godot/assets/app-icon.png, icon.icns)

Iconic polished AAA kids adventure game app icon filling the entire 1:1 square canvas edge-to-edge (no rounded mask, no border frame). Close-up dynamic 3/4 view of the heroic cobalt-blue Skybolt racing robot helmet (`icons.webp` bottom-left, `hero.webp`): softly bevelled cubic cobalt-blue (`#0960f4`) helmet, white brow plate, golden-yellow (`#ffbf16`) lightning bolt decal, chunky round white-and-blue ear pods, deep midnight navy (`#061944`) glossy visor with glowing cyan (`#57faff`) vertical oval eyes, fluttering golden-yellow scarf, and a bold glowing golden lightning bolt rising diagonally against a bright sunlit cobalt-to-cyan sky with puffy clouds and floating lime-green voxel grass islands. Bold silhouette readable at 32×32. No text, no logo, no watermark, no border.

## public/art/avatars.webp

9×2 atlas (`2304 × 512`) of 1:1 glossy Pixar-meets-voxel 3D toy-render portrait busts:

- **Player 1 skin columns (`0..5`, OK & Sky Jail):** `Sky` (cobalt/cyan), `Ranger` (emerald/lemon), `Solar` (amber-orange/cyan), `Star` (violet/cyan), `Blaze` (crimson-orange/lemon), `Frost` (pearl ice-white/sapphire), keeping Lucian's exact helmet, white brow plate, lightning decal and scarf. (`Ranger`, `Solar`, `Star`, `Blaze`, and `Frost` were derived deterministically from the Nano Banana `Sky` OK and Sky Jail masters via PBR-preserving HSV/luminance recolouring to lock lighting, speculars, scarf, lightning bolt, jail bars, and golden padlock; regenerate individually with Nano Banana whenever desired.)
- **Teammate columns (`6..8`, OK & Sky Jail):** Pip (turquoise-mint scout, twin antennae, cyan eyes, lime scarf), Nova (electric-violet tech specialist, silver-white gold-lensed goggles, gold eyes, berry-pink scarf), Jet (pearl-white & cobalt rocket ace, cobalt aero fin crest, mint eyes, electric orange scarf).
- **Sky Jail row (generated directly from each character's own OK portrait):** Warm golden-amber cell glow, chunky glossy metallic silver-and-navy vertical jail bars with bottom crossbar, matching-colour robot hands gripping two bars, cute glowing golden padlock clipped near the bottom right, and worried/puppy-dog glowing eyes peeking through the bars. Bright playful kids-adventure tone, zero text, zero outer frame.

## Outfit Store, subject cards and lesson artwork (Nano Banana atlases)

All four atlases below are stored in `public/art/` and mirrored to `godot/assets/` via `npm run bank:sync`. Every source image was generated with `image-generator` (Nano Banana) referencing `hero.webp` and `icons.webp` (plus `avatars.webp` column 7 for Pip in the `hat` Sound Tile), inspected individually, and packed with 4× supersampled anti-aliased corner masks. Zero text, letters, numbers or signage appear in any tile.

- **`public/art/store-items.webp` (`1920 × 540`, RGBA WebP, quality 92):** `6 × 3` grid of `320 × 180` rounded studio showcase cards (`radius = 20`) rendered directly from the game's 3D `Kit` meshes via [render-store-art.gd](../tools/render-store-art.gd) so every store card matches the equipped 3D character gear 1-to-1:
  - Row 0 (`0..5`): Outfits (`Classic`, `Explorer`, `Cyber Ninja`, `Royal Knight`, `Space Captain`, `Shadow Dragon`).
  - Row 1 (`1..5`): Hats (`Royal Crown`, `Wizard Hat`, `Knight Plume`, `Dino Hood`, `Dragon Horns`); column `0` stays transparent for `None`.
  - Row 2 (`1..5`): Capes & Wings (`Hero Cape`, `Star Cape`, `Jet Wings`, `Flame Cape`, `Dragon Wings`); column `0` stays transparent for `None`.
- **`public/art/subjects.webp` (`768 × 256`, RGBA WebP, quality 92):** `3 × 1` grid of `256 × 256` rounded subject emblems (`radius = 44`) used on Classroom and Encounter cards: `Maths` (col `0`), `English` (col `1`) and `Science` (col `2`).
- **`public/art/tiles.webp` (`1024 × 864`, RGBA WebP, quality 92):** `2 × 3` grid of `512 × 288` 16:9 Sound Tiles dioramas (`radius = 26`): `(0,0) ship`, `(1,0) hat` (Pip in a red-and-gold knit beanie), `(0,1) bug`, `(1,1) boat` (also reused on English reading strips), `(0,2) light` (glowing bevelled-cube light bulb), `(1,2) shop`.
- **`public/art/lesson-icons.webp` (`2048 × 1024`, RGBA WebP, quality 92):** `8 × 4` grid of `256 × 256` icons packed from eight `2 × 2` sticker sheets (`512 × 512` quadrant crops). Circuit bulbs `(0,0)` and `(1,0)` use circular masks (`radius = 122`, `6 px` `#0b2450` rim) so loop wires meet cleanly; the remaining 30 tiles use rounded-square masks (`radius = 46`, `4 px` `#14366b` rim):
  - Row 0: `bulb_lit`, `bulb_off`, `battery`, `battery_flat`, `rabbit`, `fox`, `mouse`, `owl`.
  - Row 1: `frog`, `snake`, `tadpole`, `bat`, `eagle`, `robin`, `bee`, `grasshopper`.
  - Row 2: `apple`, `apple_cut`, `berries`, `grass`, `snail`, `seeds`, `leaves`, `bell`.
  - Row 3: `shield`, `bag`, `boot`, `keys`, `map`, `tent`, `cap`, `badge`.
  - `Spider` and `Beetle` stay vector-drawn in `godot/lessons/science.gd` so the interactive leg-counting clue aligns with each limb, and character expressions, clocks, gates, bridges and geometric diagrams remain vector-drawn in `science.gd` and `english.gd`.

## Adventure & Dungeons environment concept plates

Four 16:9 elevated 3/4 isometric environment concept plates (generated with Nano Banana referencing `public/art/hero.webp` and *Minecraft Dungeons* environment principles: stepped cliffs, organic curved paths, clustered prop vignettes, warm/cool value separation and framed foreground canopies) live under `docs/concept-art/` as visual targets for the shared `dungeons` world style (`godot/world/style_dungeons.gd` and the kits listed under [Build the Dungeons world](#build-the-dungeons-world)):

- `docs/concept-art/concept-01-oakhearth-village.jpg`: Oakhearth Village safe camp hub (inspired by *The Camp*): tiered mossy cliffs, twin waterfall brook and timber bridges, radial cobblestone fountain square, Blacksmith smithy, Oil Trader alchemy wagon, Scout watchtower, lantern-lit Stage Gate, campfire nooks and blossom trees.
- `docs/concept-art/concept-02-overworld-dungeon.jpg`: Overworld Woodland Dungeon (inspired by *Creeper Woods* and *Pumpkin Pastures*): vine-draped stepped cliffs, sunken stream and wooden bridge, mossy ruins and watchtower, campfire nook, fissured secret-chest wall, iridescent oil splash, zombies and Creeper.
- `docs/concept-art/concept-03-nether-fortress.jpg`: Crimson Bastion & Magma Crossing (inspired by *Flames of the Nether*): ash-grey basalt combat bridges over molten lava channels, gilded blackstone bastion gate with portcullis teeth and braziers, contrasting red Crimson and teal Warped giant fungi, quartz clusters and Big Piglin.
- `docs/concept-art/concept-04-end-sanctuary.jpg`: Obsidian Sanctuary & End Wilds (inspired by *Echoing Void*): stepped cream-gold End-stone floating islands over starry indigo-violet cosmic space, lavender Purpur brick temple ruins and End-Rod bridge, obsidian crystal spires, Chorus trees, flanking cracked treasure vault and swooping Ender Dragon.

These plates are reference targets for the live procedural 3D renderer and are not packed into runtime atlases or synced by `npm run bank:sync`.

## Build the Dungeons world

[style_dungeons.gd](../godot/world/style_dungeons.gd) places scenery for Adventure Mode and Zombie Run. It draws everything from coloured blocks at run time, using these files:

| File | Contents |
| --- | --- |
| [terrain_kit.gd](../godot/world/terrain_kit.gd) | Ground, roads, plazas, brooks, lava channels, cliffs, waterfalls and floating islets |
| [countryside.gd](../godot/world/countryside.gd) | Lanes, clearings and cottage gardens of the open Adventure valley |
| [build_kit.gd](../godot/world/build_kit.gd) | Cottages, smithy, wagon, bridges, ruins, arches, lamps, campfires and small props |
| [flora_kit.gd](../godot/world/flora_kit.gd) | Trees, fungi, Chorus Trees, hedges, vines, flowers and grass |
| [realm_kit.gd](../godot/world/realm_kit.gd) | Stage gates, Nether bastions and lava crossings, End temples and crystal spires |

[props.gd](../godot/world/props.gd) keeps the pads, chests and oil shared with other modes, plus the Capture the Flag props.

### Colour and light

- Set block colours in the `SCENE` table of [biome_palette.gd](../godot/world/biome_palette.gd). `of()` belongs to Capture the Flag. Changing it alters that mode.
- Set fog, ambient light and sunlight for each biome in `MOODS`. Keep the two light energies near a combined 1.0. Pale ground such as snow and End-stone needs less, or it burns out to white.
- The Compatibility renderer lights colours in sRGB. The Dungeons layers therefore use palette colours as written. Do not convert them with `srgb_to_linear()`, which darkens them and makes them too vivid. Capture the Flag still converts its colours because its palette was balanced that way.
- Windows prefers the Mobile renderer, which lights in linear space. The scenery shaders convert their colours there, and `mood()` in the style adjusts the light energies to match. Give any new shader the same `OUTPUT_IS_SRGB` step.
- Use `light_pool()` for firelight. It draws a soft glow on the ground and has no count limit. `add_light()` creates a real light, and each 200 m district can have six.
- Add `fog_disabled` to any shader that uses `blend_add`. Without it, fog fills the whole quad and shows as a pale square.

### Blocks and textures

[voxel.gdshader](../godot/world/voxel.gdshader) rounds block edges and adds pixel textures, moss and wear. [voxel_atlas.gd](../godot/world/voxel_atlas.gd) paints the textures when the game starts, so there are no image files to sync. Choose a material from `Bld.Mat` in [builder.gd](../godot/world/builder.gd). Water, lava, flames, embers, smoke and petals move in their shaders and need no per-frame script work. The same shader opens a window through trees and buildings that hide the runner in Adventure Mode.

### Day and night villages

`is_night()` in [track.gd](../godot/track.gd) picks day or night for each village from the layout number, so a replayed or shared route always looks the same. Night applies to villages in Adventure Mode and Zombie Run. Keep it bright enough to read the road, pads and characters.

### Check a scenery change

1. Follow `height_at()` for anything a player can walk on. Brooks and bridges change the floor in `track.gd`, so the simulation and the picture agree. Lava channels are covered by grates and leave the floor level.
2. Keep other scenery outside the walkable edge, or low enough not to hide the road. In Zombie Run, call `sky_block_clear()` before placing anything near a jump platform.
3. Add new work to `queue_features()` in short steps. Streaming allows about 2.4 ms per frame. New layers in `layer_specs()` join the [shader warm-up](maintenance.md#check-frame-pacing) automatically. Other new materials need a hidden sample.
4. Look at both cameras on a real graphics card, then again with `--rendering-method mobile` for Windows. Headless tests do not draw the scene.
5. Run `npm run test:native -- --full`. For Adventure, also run the [frame benchmark](maintenance.md#check-frame-pacing) before and after.
