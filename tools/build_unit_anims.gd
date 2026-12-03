extends SceneTree
## Builds res://assets/chars/unit_anims.res (AnimationLibrary) from raw Meshy animation glbs
## (all animated on the WARRIOR rig; the clips are shared by all six unit skeletons).
##
##   godot --headless -s res://tools/build_unit_anims.gd -- /home/claude/meshy_raw/chars/anims
##
## Per clip: cut a window [t0, t1] of the source, play it `speed`x faster, resample at 30 fps,
## keep only bone ROTATION tracks + the Hips POSITION track (other position/scale tracks would force
## the warrior's bone lengths onto the other skeletons), and remove horizontal root motion:
##   loops     -> hips xz = rest xz + (xz - mean xz)          (keeps the sway, no drift)
##   one-shots -> hips xz = rest xz + clamp(K * (xz - xz(t0)))  (tiny residual weight shift)
## Vertical hips motion is kept as is (it is rescaled per character in CharFactory).

const FPS := 30.0
const OUT := "res://assets/chars/unit_anims.res"
## warrior rest position of mixamorig_Hips in skeleton space (see tools/chars_probe.gd)
const SRC_HIPS := Vector3(-0.002157, 0.525025, -0.016422)
const ONESHOT_K := 0.2
const ONESHOT_CLAMP := 0.05

## name: [file, t0, t1, speed, loop, hit_src_time (or -1), (optional yaw override in degrees)]
var CLIPS := {
	"idle": ["combat_idle.glb", 0.0, -1.0, 1.0, true, -1.0],
	"idle_calm": ["alert.glb", 0.0, -1.0, 1.0, true, -1.0],
	"walk": ["walk.glb", 0.0, -1.0, 1.0, true, -1.0],
	"run": ["run.glb", 0.0, -1.0, 1.0, true, -1.0],
	"attack": ["attack.glb", 0.35, 1.45, 1.5, false, 1.10, 32.4],
	"attack_heavy": ["attack.glb", 0.20, 1.75, 1.0, false, 1.10, 32.4],
	"shoot": ["archery_shot.glb", 1.80, 4.25, 2.2, false, 3.85, 95.3],
	"cast": ["mage_cast.glb", 0.25, 1.80, 1.35, false, 1.25],
	"hit": ["hit_reaction1.glb", 0.0, -1.0, 1.4, false, -1.0],
	"death": ["dying_backwards.glb", 0.15, -1.0, 1.0, false, -1.0],
}

## Bone overlays: these bones are taken from another (looping) clip instead.
## The one-handed "attack" is the overhead chop of the two-handed library "Attack" for body and
## right arm, while the left (shield) arm keeps the combat-idle guard.
const LEFT_ARM := ["mixamorig_LeftShoulder", "mixamorig_LeftArm", "mixamorig_LeftForeArm", "mixamorig_LeftHand", "mixamorig_LeftHandMiddle4"]
var OVERLAY := {
	"attack": ["combat_idle.glb", LEFT_ARM],
}


func _load_anim(path: String) -> Animation:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(path, st)
	if err != OK:
		push_error("cannot load %s" % path)
		return null
	var sc := doc.generate_scene(st)
	var ap: AnimationPlayer = sc.find_children("*", "AnimationPlayer", true, false)[0]
	var a: Animation = ap.get_animation(ap.get_animation_list()[0])
	a = a.duplicate(true)
	sc.free()
	return a


func _build(name: String, cfg: Array, dir: String) -> Animation:
	var src := _load_anim(dir.path_join(cfg[0]))
	var t0: float = cfg[1]
	var t1: float = cfg[2] if cfg[2] > 0.0 else src.length
	var speed: float = cfg[3]
	var loop: bool = cfg[4]
	var out_len := (t1 - t0) / speed
	var n := int(ceil(out_len * FPS)) + 1
	var a := Animation.new()
	a.length = out_len
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var hips_track := -1
	var hips_rot_track := -1
	for t in range(src.get_track_count()):
		if src.track_get_type(t) == Animation.TYPE_ROTATION_3D and String(src.track_get_path(t)).ends_with(":mixamorig_Hips"):
			hips_rot_track = t
	# facing normalisation: several library clips are authored in a side-on stance (body turned ~90°).
	# Measure the hips yaw (loops: average, one-shots: first frame of the window, or a fixed override)
	# and counter-rotate the whole clip so the unit faces +Z like its rest pose.
	var yaw := 0.0
	if hips_rot_track >= 0:
		var fsum := Vector2.ZERO
		var samples := n if loop else 1
		for i in range(samples):
			var tn := minf(i / FPS, out_len)
			var fz := Basis(src.rotation_track_interpolate(hips_rot_track, t0 + tn * speed)).z
			fsum += Vector2(fz.x, fz.z)
		yaw = atan2(fsum.x, fsum.y)
	if cfg.size() > 6:
		yaw = deg_to_rad(float(cfg[6]))
	var fix := Quaternion(Vector3.UP, -yaw)
	var ov: Animation = null
	var ov_bones: Array = []
	if OVERLAY.has(name):
		ov = _load_anim(dir.path_join(OVERLAY[name][0]))
		ov_bones = OVERLAY[name][1]
	for t in range(src.get_track_count()):
		var p := String(src.track_get_path(t))
		var typ := src.track_get_type(t)
		var bone := p.get_slice(":", 1)
		if typ == Animation.TYPE_ROTATION_3D:
			if bone == "headfront":
				continue
			var nt := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(nt, p)
			for i in range(n):
				var tn := minf(i / FPS, out_len)
				var q := src.rotation_track_interpolate(t, t0 + tn * speed)
				if ov != null and bone in ov_bones:
					var ot := ov.find_track(src.track_get_path(t), Animation.TYPE_ROTATION_3D)
					if ot >= 0:
						q = ov.rotation_track_interpolate(ot, fmod(tn, ov.length))
				if t == hips_rot_track:
					q = fix * q
				a.rotation_track_insert_key(nt, tn, q)
		elif typ == Animation.TYPE_POSITION_3D and bone == "mixamorig_Hips":
			hips_track = t
	# hips position, in place
	if hips_track >= 0:
		var pts: Array[Vector3] = []
		for i in range(n):
			var tn := minf(i / FPS, out_len)
			pts.append(src.position_track_interpolate(hips_track, t0 + tn * speed))
		var ref := Vector2.ZERO
		if loop:
			for v in pts:
				ref += Vector2(v.x, v.z)
			ref /= float(pts.size())
		else:
			ref = Vector2(pts[0].x, pts[0].z)
		var nt := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(nt, src.track_get_path(hips_track))
		for i in range(n):
			var tn := minf(i / FPS, out_len)
			var v := pts[i]
			var d := Vector2(v.x, v.z) - ref
			if not loop:
				d = (d * ONESHOT_K).limit_length(ONESHOT_CLAMP)
			d = d.rotated(yaw)  # same yaw fix as the hips rotation (xz plane, y up)
			a.position_track_insert_key(nt, tn, Vector3(SRC_HIPS.x + d.x, v.y, SRC_HIPS.z + d.y))
	var hit: float = cfg[5]
	var hit_out := (hit - t0) / speed if hit >= 0.0 else -1.0
	print("CLIP %-12s len=%.3f  hit=%.3f  loop=%s  tracks=%d hipspos=%s  yawfix=%.1f  (src %s %.2f-%.2f x%.2f)" % [name, out_len, hit_out, loop, a.get_track_count(), hips_track >= 0, rad_to_deg(-yaw), cfg[0], t0, t1, speed])
	a.set_meta("hit_time", hit_out)
	return a


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0] if args.size() > 0 else "/home/claude/meshy_raw/chars/anims"
	var lib := AnimationLibrary.new()
	for name in CLIPS:
		var a := _build(name, CLIPS[name], dir)
		if a:
			lib.add_animation(name, a)
	lib.set_meta("src_hips", SRC_HIPS)
	var err := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("saved ", OUT, " err=", err)
	quit()
