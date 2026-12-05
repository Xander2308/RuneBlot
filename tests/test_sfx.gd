extends TestBase
## Sound: the fight and the island are no longer silent (playtest 05.12.: "kampf öde").

func test_every_named_sound_has_a_file() -> void:
	for n in Sfx.NAMES:
		assert_true(Sfx.stream_for(n) != null, "sound '%s' has a file" % n)

func test_variants_are_picked_from_numbered_files() -> void:
	assert_eq(Sfx.variants("hit_metal"), 4, "four metal hits")
	assert_eq(Sfx.variants("horn"), 1, "one horn")

func test_play_sounds_at_a_place_and_unknown_names_stay_silent() -> void:
	var root_node := Node3D.new()
	tree.root.add_child(root_node)
	var p := Sfx.play("hit_flesh", Vector3(3, 0, 2), root_node)
	assert_true(p != null and p.stream != null, "a player with a stream")
	assert_true(p is AudioStreamPlayer3D, "placed in the world")
	assert_true(Sfx.play("no_such_sound", Vector3.ZERO, root_node) == null, "unknown: nothing, no error")
	root_node.queue_free()

func test_a_crowd_of_hits_is_thinned_out() -> void:
	var root_node := Node3D.new()
	tree.root.add_child(root_node)
	Sfx.reset()
	var played := 0
	for i in 12:   # twelve blows in the same instant
		if Sfx.play("hit_metal", Vector3(i, 0, 0), root_node) != null:
			played += 1
	assert_true(played <= Sfx.MAX_SAME, "at most %d of the same at once, got %d" % [Sfx.MAX_SAME, played])
	assert_true(played >= 2, "but more than one")
	root_node.queue_free()

func test_ambience_loops() -> void:
	var s: AudioStream = Sfx.stream_for("amb_sea")
	assert_true(s is AudioStreamOggVorbis and (s as AudioStreamOggVorbis).loop, "sea loops")
