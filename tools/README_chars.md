# Battle units – character pipeline

Six rigged, animated, armed units in the facet look, created with one call:

```gdscript
var u := CharFactory.make("warrior")      # warrior spearman archer mage saxon brute
add_child(u)
var anim: AnimationPlayer = u.get_node("Anim")
anim.play("attack")                        # blend 0.15 s, starts in "idle"
var hit := CharFactory.hit_time("warrior", "attack")   # seconds until the weapon connects
```

The root is a Node3D, feet at the origin, facing +Z, 1.0 unit tall (brute 1.15). It contains
`Model` (the glb: Armature/Skeleton3D/geometry_0 + BoneAttachment3D weapon nodes) and `Anim`.
All MeshInstance3D: layer 1, shadows on, shared StandardMaterial3D (vertex colour albedo,
`vertex_color_is_srgb = true`, roughness 0.92). The mage's rune stone is a separate small emissive mesh.

## Pipeline

1. **Rig** (Meshy): `check_rigging` → `rig_model` (biped, `height_meters` 1.0 / brute 1.15) on the
   image-to-3D tasks in `tools/meshy_battle.tsv`. Raw rigged glbs: `/home/claude/meshy_raw/chars/<kind>/rig.glb`.
2. **Facet look**: `python3 tools/facet_unit.py rig.glb assets/chars/<kind>.glb 0.9 noanim`
   (variant of `facet_rigged.py`, see "Colour" below). Skeleton + weights kept, textures dropped (~1 MB each).
3. **Animations** (Meshy library actions, all applied to the WARRIOR rig only, 48 credits), raw glbs in
   `/home/claude/meshy_raw/chars/anims/`. `godot --headless -s res://tools/build_unit_anims.gd`
   cuts/retimes them and writes `assets/chars/unit_anims.res` (AnimationLibrary):
   * only bone **rotation** tracks + the **Hips position** track are kept (other position/scale tracks
     would impose the warrior's bone lengths on the other skeletons);
   * **in place**: loops keep the hips sway around the rest xz (mean removed), one-shots keep only
     20 % of the horizontal hip shift (max 5 cm); vertical motion kept;
   * **facing normalisation**: several library clips are authored in a side-on stance (body turned
     50–95°); the whole clip is counter-rotated around Y (hips) so the unit faces +Z
     (chop and bow shot use a fixed yaw so the hit/aim points straight ahead);
   * the one-handed `attack` is a composite: overhead chop of the library "Attack" for body and right
     arm, while the left (shield) arm keeps the combat-idle guard (`OVERLAY` in the builder).
4. **Sharing across skeletons** (`CharFactory.library_for`): rotations are absolute local bone rotations,
   so bones point the same way on all six rigs (verified visually; rest-pose differences are a few degrees).
   Per unit a copy of the library is made at runtime (cached) in which the Hips position track is
   rescaled to that skeleton's hip height. Unit-specific extras added there:
   * brute: `attack` = `attack_heavy` (two-handed overhead chop);
   * spearman / mage: right arm held steady (75 %) in walk/run so the pole does not wag through 90°;
   * pole weapons (spear, staff, brute axe) get a rotation track in every clip: upright grip, staff
     re-gripped "raised" at the top of the cast, weapon laid on the ground during death;
   * archer: nocked arrow visible from 0.09 s until the release in `shoot`; mage: rune stone pulses
     (scale 2.6×) at the cast release.
5. **Weapons**: `python3 tools/build_weapons.py assets/weapons` – procedural bmesh models, one colour
   per face (vertex colours), origin = grip, +Y along the weapon, +Z = edge / shield face / bow belly.
   sword, short_sword, spear, great_axe, staff, bow, arrow, quiver, round_shield_red_blue,
   round_shield_blue_white, kite_shield. Attachment offsets are in `CharFactory.SLOT` (hand bones:
   +Y wrist→fingers, +Z thumb side); shields sit on the outside of the left forearm, quiver on Spine2.
6. **Check**: `tools/chars_shot.sh /abs/out.png --anim=<clip|signature> --t=<sec|hit|end> [--view=quarter|front|side|back|game] [--kinds=a,b] [--zoom=0.5] [--weapons]`
   renders `scenes/char_test.tscn`. `tools/chars_handprobe.gd` prints hand-bone frames / weapon
   directions per clip time (used to place grips and find hit times), `tools/chars_filmstrip.py`
   renders raw glb filmstrips in Blender, `tools/chars_inspect.py` dumps bones.

### Colour
The glTF exporter linearises Blender's byte colour layer, but the game materials decode sRGB again
(`vertex_color_is_srgb = true`) – with `facet_rigged.py` the units rendered roughly twice as dark as
their textures (nearly black brown blobs from the battle camera). `facet_unit.py` and
`build_weapons.py` pre-encode (`c ** (1/2.2)`) so the file stores the true sRGB colour. Note: the
other battle props / odin.glb still use the old (darker) encoding, so units are now noticeably
brighter than props – intended for readability, but worth a look in the real battle scene.

## Clips (`assets/chars/unit_anims.res`)

| clip | length s | loop | hit s | source (library action, window, speed) |
|---|---|---|---|---|
| idle | 1.667 | yes | – | #89 Combat Idle (frontalised, yaw +51°) |
| idle_calm | 4.000 | yes | – | #2 Alert (relaxed, weapons lowered) |
| walk | 1.033 | yes | – | rig walking |
| run | 0.633 | yes | – | rig running |
| attack | 0.733 | no | **0.500** | #4 Attack 0.35–1.45 s ×1.5, left arm from Combat Idle |
| attack_heavy | 1.550 | no | **0.900** | #4 Attack 0.20–1.75 s ×1.0 (brute's `attack`) |
| shoot | 1.114 | no | **0.932** (release) | #224 Archery Shot 1.80–4.25 s ×2.2 |
| cast | 1.148 | no | **0.741** (release) | #129 Mage Spell Cast 0.25–1.80 s ×1.35 |
| hit | 0.857 | no | – | #179 Hit Reaction 1 ×1.4 |
| death | 2.050 | no (holds last frame) | – | #189 Dying Backwards 0.15–end |

`CharFactory.HIT_TIME = {"attack": 0.5, "attack_heavy": 0.9, "shoot": 0.932, "cast": 0.741}`;
use `CharFactory.hit_time(kind, clip)` (maps the brute's `attack` to 0.9).

## Meshy tasks and credits

Rig tasks: see `tools/meshy_battle.tsv` (column `rig_task_id`) and `tools/meshy_chars.tsv`
(all rig-check, rig and animation task IDs + request IDs).

| step | count | credits |
|---|---|---|
| check_rigging | 6 | 6 |
| rig_model | 6 | 30 |
| animate_model (warrior, 1 action each) | 16 | 48 |
| **total** | | **84** (balance 574 → 490) |

Animation candidates fetched but not used: #97 Left Slash (muddled two-part swing), #240 Thrust
Slash, #242 Charged Slash, #237 Charged Axe Chop (7.7 s), #128 Heavy Hammer Swing, #125 Charged
Spell Cast, #178 Hit Reaction, #8 Dead (starts crouched), #183 Shot and Fall Backward.

## Known weaknesses

* All melee units share one overhead chop; the spearman "stabs" downwards with it – a real spear
  thrust would need a dedicated (paid) clip. The warrior/saxon chop ends very low (deep lunge).
* `shoot` has no snap release (the library clip simply lowers the bow after a long hold); the hold is
  compressed, the arrow is hidden at the release time.
* Weapon grips are a single static transform per hand: in some frames the fist/weapon relation is
  approximate (Meshy hands are mittens, no finger bones). Poles are held "upright" by an offset grip
  that would be anatomically impossible up close; from the battle camera it reads correctly.
* The combat idle is a boxing-style crouch with the off hand open (archer/mage/brute have nothing in
  the left hand); `idle_calm` is a more relaxed alternative.
* Shared rotations ignore small rest-pose differences between the rigs (a few degrees in the arms);
  the brute's broad shoulders make his arms sit slightly closer to the body in the chop.
* Weapons can clip through the body / cloak in a few transitional frames (e.g. staff through the
  mage's hood at the top of the cast, axe haft through the brute's forearm).
* Units are brighter than the existing props (see Colour).
