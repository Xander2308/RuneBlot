class_name CharFactory
## Builds ready-to-use battle units (rigged Meshy characters in the facet look + procedural weapons
## + the shared animation library). See tools/README_chars.md.
##
##   var u := CharFactory.make("warrior")
##   add_child(u)
##   u.get_node("Anim").play("attack")   # hit lands CharFactory.hit_time("warrior", "attack") s in
##
## Clips: idle, idle_calm, walk, run, attack, attack_heavy, shoot, cast, hit, death.
## For the brute "attack" is the heavy two-handed overhead chop.

const KINDS := ["warrior", "spearman", "archer", "mage", "saxon", "brute"]
## seconds into the clip when the weapon connects / the arrow leaves / the spell fires
const HIT_TIME := {"attack": 0.500, "attack_heavy": 0.900, "shoot": 0.932, "cast": 0.741}
const BLEND := 0.15
const LIB_PATH := "res://assets/chars/unit_anims.res"

## weapon slots per unit: [weapon, bone, slot]
const LOADOUT := {
	"warrior": [["sword", "RightHand", "grip_r"], ["round_shield_red_blue", "LeftForeArm", "shield_l"]],
	"spearman": [["spear", "RightHand", "pole_r"], ["round_shield_blue_white", "LeftForeArm", "shield_l"]],
	"archer": [["bow", "LeftHand", "bow_l"], ["quiver", "Spine2", "back"], ["arrow", "RightHand", "arrow_r"]],
	"mage": [["staff", "RightHand", "pole_r"]],
	"saxon": [["short_sword", "RightHand", "grip_r"], ["kite_shield", "LeftForeArm", "shield_l"]],
	"brute": [["great_axe", "RightHand", "grip_r"]],
}

## Slot transforms in the bone's local frame. The Meshy hand bones point from the wrist to the
## finger tips (+Y); +Z is roughly the thumb side, so a fist holds a shaft along +Z. Weapons are
## modelled with origin = grip, +Y = along the weapon, +Z = edge / shield face / bow belly.
## => weapon +Y -> bone +Z, weapon +Z -> bone +Y, weapon +X -> bone -X.
const _GRIP_BASIS := Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
## shields sit on the outside of the left forearm: face (+Z) -> bone -X (back of the arm),
## top (+Y) -> bone -Y (towards the elbow), so a kite shield points down along the forearm.
const _SHIELD_BASIS := Basis(Vector3(0, 0, -1), Vector3(0, -1, 0), Vector3(-1, 0, 0))
const SLOT := {
	"grip_r": {"pos": Vector3(0.0, 0.045, 0.0), "rot": Vector3(0, 0, 0)},
	## long poles (spear, staff) are carried upright: shaft tilted back along the forearm so they stand
	## roughly vertical in idle / walk (averaged from the measured hand frames, tools/chars_handprobe.gd)
	"pole_r": {"pos": Vector3(0.0, 0.045, 0.028), "rot": Vector3(0, 0, 0), "up": Vector3(0.3, -0.8, 0.5)},
	## nocked arrow, pointing from the drawing hand to the bow hand at full draw (measured)
	"arrow_r": {"pos": Vector3(0.0, 0.04, 0.0), "rot": Vector3(0, 0, 0), "up": Vector3(-0.40, 0.80, 0.435)},
	"bow_l": {"pos": Vector3(0.0, 0.045, 0.0), "rot": Vector3(0, 0, 0)},
	"shield_l": {"pos": Vector3(-0.035, 0.09, 0.0), "rot": Vector3(0, 0, 0), "shield": true},
}
## per-unit override of slot offsets (e.g. thicker hands)
const SLOT_TWEAK := {}
## quiver on the back (Spine2 frame ~ world at rest: +Z forward, +X = character's left)
const BACK := {
	"archer": {"pos": Vector3(-0.03, 0.0, -0.105), "rot": Vector3(-12, 0, 28)},
}

## units whose right arm is held steady while walking (long poles would wag through 90°)
const POLE_CARRIERS := ["spearman", "mage"]

static var _base_lib: AnimationLibrary
static var _libs := {}
static var _mat: StandardMaterial3D
static var _rune_mat: StandardMaterial3D
static var _weapon_scenes := {}


static func hit_time(kind: String, clip: String) -> float:
	if kind == "brute" and clip == "attack":
		clip = "attack_heavy"
	return float(HIT_TIME.get(clip, -1.0))


static func facet_material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.92
		_mat.metallic = 0.0
	return _mat


static func _rune_material() -> StandardMaterial3D:
	if _rune_mat == null:
		_rune_mat = StandardMaterial3D.new()
		_rune_mat.albedo_color = Color(0.45, 0.9, 1.0)
		_rune_mat.emission_enabled = true
		_rune_mat.emission = Color(0.3, 0.85, 1.0)
		_rune_mat.emission_energy_multiplier = 2.2
		_rune_mat.roughness = 0.4
	return _rune_mat


static func _apply_look(root: Node) -> void:
	var mis: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		mis.append(root)
	for n in mis:
		var mi := n as MeshInstance3D
		mi.layers = 1
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for s in range(mi.mesh.get_surface_count()):
			mi.set_surface_override_material(s, facet_material())


## Per-character copy of the shared library: the Hips position track is authored for the warrior's
## hip height and is rescaled to this skeleton (rotations are shared as they are).
static func library_for(kind: String, skel: Skeleton3D) -> AnimationLibrary:
	if _libs.has(kind):
		return _libs[kind]
	if _base_lib == null:
		_base_lib = load(LIB_PATH)
	var src_hips: Vector3 = _base_lib.get_meta("src_hips")
	var hi := skel.find_bone("mixamorig_Hips")
	var rest_hips := skel.get_bone_rest(hi).origin
	var s := rest_hips.y / src_hips.y
	var lib := AnimationLibrary.new()
	for an in _base_lib.get_animation_list():
		var a: Animation = _base_lib.get_animation(an).duplicate(true)
		for t in range(a.get_track_count()):
			if a.track_get_type(t) != Animation.TYPE_POSITION_3D:
				continue
			for k in range(a.track_get_key_count(t)):
				var p: Vector3 = a.track_get_key_value(t, k)
				a.track_set_key_value(t, k, rest_hips + (p - src_hips) * s)
		lib.add_animation(an, a)
	if kind in POLE_CARRIERS:
		# carry spear / staff steadily: right arm keeps the guard pose of "idle" while walking/running
		var idle: Animation = lib.get_animation("idle")
		for an in ["walk", "run"]:
			var a: Animation = lib.get_animation(an)
			for bn in ["RightShoulder", "RightArm", "RightForeArm", "RightHand"]:
				var path := NodePath("Armature/Skeleton3D:mixamorig_" + bn)
				var ti := idle.find_track(path, Animation.TYPE_ROTATION_3D)
				var ta := a.find_track(path, Animation.TYPE_ROTATION_3D)
				if ti < 0 or ta < 0:
					continue
				for k in range(a.track_get_key_count(ta)):
					var tk := a.track_get_key_time(ta, k)
					var q_walk: Quaternion = a.track_get_key_value(ta, k)
					var q_hold := idle.rotation_track_interpolate(ti, fmod(tk, idle.length))
					# keep 25 % of the swing so the arm does not look frozen
					a.track_set_key_value(ta, k, q_hold.slerp(q_walk, 0.25))
	if kind == "mage":
		_add_pole_tracks(lib, "staff", true)
	if kind == "spearman":
		_add_pole_tracks(lib, "spear", false)
	if kind == "brute":
		_add_pole_tracks(lib, "great_axe", false, "grip_r")
	if kind == "archer":
		_add_arrow_tracks(lib)
	if kind == "brute":
		var heavy: Animation = lib.get_animation("attack_heavy")
		lib.remove_animation("attack")
		lib.add_animation("attack", heavy)
	_libs[kind] = lib
	return lib


static func _weapon(name: String) -> Node3D:
	if not _weapon_scenes.has(name):
		_weapon_scenes[name] = load("res://assets/weapons/%s.glb" % name)
	var w: Node3D = (_weapon_scenes[name] as PackedScene).instantiate()
	w.name = name
	_apply_look(w)
	if name == "staff":
		var stone := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.024
		sm.height = 0.055
		sm.radial_segments = 6
		sm.rings = 3
		stone.mesh = sm
		stone.material_override = _rune_material()
		stone.position = Vector3(0.06, 0.495, 0.0)
		stone.name = "RuneStone"
		w.add_child(stone)
	if name == "arrow":
		w.visible = false
	return w


static func _slot_transform(kind: String, slot: String) -> Transform3D:
	var cfg: Dictionary = SLOT[slot]
	var pos: Vector3 = cfg["pos"]
	var rot: Vector3 = cfg["rot"]
	var tw: Dictionary = SLOT_TWEAK.get(kind + ":" + slot, {})
	if tw.has("pos"):
		pos = tw["pos"]
	if tw.has("rot"):
		rot = tw["rot"]
	var extra := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	var basis := _SHIELD_BASIS if cfg.get("shield", false) else _GRIP_BASIS
	if cfg.has("up"):
		basis = _basis_from_up(cfg["up"])
	return Transform3D(basis * extra, pos)


## weapon basis whose +Y (shaft) points along `up` (bone-local), +X kept close to bone -X
static func _basis_from_up(up: Vector3) -> Basis:
	var y := up.normalized()
	var x0 := Vector3(-1, 0, 0)
	var x := (x0 - y * y.dot(x0)).normalized()
	return Basis(x, y, x.cross(y))


## The mage's staff is carried upright (pole grip), but at the top of the cast the hand points up,
## so the staff is re-gripped along the fingers ("raised") and lowered again for the release.
## Keys are (source-clip seconds of tools/build_unit_anims.gd "cast" window, 0 = pole, 1 = raised).
const STAFF_RAISE_UP := Vector3(0.18, 0.89, 0.3)
const STAFF_CAST_KEYS := [[0.0, 0.0], [0.15, 0.0], [0.33, 1.0], [0.65, 1.0], [0.82, 0.0]]


## arrow visible in the drawing hand from nocking until the release (HIT_TIME["shoot"])
const ARROW_SHOW := 0.09


static func _add_arrow_tracks(lib: AnimationLibrary) -> void:
	var path := NodePath("Armature/Skeleton3D/Att_arrow/arrow:visible")
	for an in lib.get_animation_list():
		var a: Animation = lib.get_animation(an)
		var t := a.add_track(Animation.TYPE_VALUE)
		a.track_set_path(t, path)
		a.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE)
		a.track_insert_key(t, 0.0, false)
		if an == "shoot":
			a.track_insert_key(t, ARROW_SHOW, true)
			a.track_insert_key(t, float(HIT_TIME["shoot"]), false)


## when a pole carrier dies the pole is laid down along the arm instead of sticking up from the hand
const POLE_DEATH_UP := Vector3(0.0, 1.0, 0.25)
const POLE_DEATH_KEYS := [[0.0, 0.0], [0.8, 0.0], [1.25, 1.0]]


## Rotation track for a pole weapon (spear / staff) in EVERY clip of the library, so the grip is
## always defined: upright pole grip, re-gripped for the cast (staff) and laid down in death.
static func _add_pole_tracks(lib: AnimationLibrary, weapon: String, with_cast: bool, slot := "pole_r") -> void:
	var path := NodePath("Armature/Skeleton3D/Att_%s/%s" % [weapon, weapon])
	var q_pole := _slot_transform("", slot).basis.get_rotation_quaternion()
	var q_raise := _basis_from_up(STAFF_RAISE_UP).get_rotation_quaternion()
	var q_dead := _basis_from_up(POLE_DEATH_UP).get_rotation_quaternion()
	for an in lib.get_animation_list():
		var a: Animation = lib.get_animation(an)
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, path)
		if an == "cast" and with_cast:
			for k in STAFF_CAST_KEYS:
				a.rotation_track_insert_key(t, minf(float(k[0]), a.length), q_pole.slerp(q_raise, float(k[1])))
		elif an == "death":
			for k in POLE_DEATH_KEYS:
				a.rotation_track_insert_key(t, minf(float(k[0]), a.length), q_pole.slerp(q_dead, float(k[1])))
		else:
			a.rotation_track_insert_key(t, 0.0, q_pole)
		if weapon != "staff":
			continue
		# rune stone pulses when the spell is released
		var ts := a.add_track(Animation.TYPE_SCALE_3D)
		a.track_set_path(ts, NodePath("Armature/Skeleton3D/Att_staff/staff/RuneStone"))
		a.scale_track_insert_key(ts, 0.0, Vector3.ONE)
		if an == "cast":
			var h := float(HIT_TIME["cast"])
			a.scale_track_insert_key(ts, h - 0.25, Vector3.ONE * 1.5)
			a.scale_track_insert_key(ts, h, Vector3.ONE * 2.6)
			a.scale_track_insert_key(ts, minf(h + 0.25, a.length), Vector3.ONE)


static func make(kind: String) -> Node3D:
	assert(kind in KINDS, "unknown unit kind %s" % kind)
	var root := Node3D.new()
	root.name = kind.capitalize()
	var model: Node3D = (load("res://assets/chars/%s.glb" % kind) as PackedScene).instantiate()
	model.name = "Model"
	root.add_child(model)
	_apply_look(model)
	var skel: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	for item in LOADOUT[kind]:
		var wname: String = item[0]
		var bone: String = "mixamorig_" + String(item[1])
		var slot: String = item[2]
		var att := BoneAttachment3D.new()
		att.name = "Att_" + wname
		att.bone_name = bone
		skel.add_child(att)
		var w := _weapon(wname)
		if slot == "back":
			var b: Dictionary = BACK[kind]
			var r: Vector3 = b["rot"]
			# Spine2 rest basis is ~identity in skeleton space; undo it so the offsets are body-aligned
			var bi := skel.find_bone(bone)
			var rest_b := skel.get_bone_global_rest(bi).basis
			w.transform = Transform3D(rest_b.inverse() * Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z))), rest_b.inverse() * (b["pos"] as Vector3))
		else:
			w.transform = _slot_transform(kind, slot)
		att.add_child(w)
	var ap := AnimationPlayer.new()
	ap.name = "Anim"
	root.add_child(ap)
	ap.root_node = NodePath("../Model")
	ap.add_animation_library("", library_for(kind, skel))
	ap.playback_default_blend_time = BLEND
	ap.autoplay = "idle"
	return root
