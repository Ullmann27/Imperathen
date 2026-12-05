# Stutter fix part 2: warm-up of library clips and LOD prefetch in village_person.gd.
import sys
p='/home/user/Imperathen-wt/prototype/scripts/visuals/village_person.gd'
s=open(p).read()
def rep(a,b):
    global s
    n=s.count(a)
    if n!=1: sys.exit('anchor count %d: %r'%(n,a[:80]))
    s=s.replace(a,b)
rep('''static var scenes := {}
''','''static var scenes := {}
## Detail tiers loading on a worker thread ahead of the camera: {path: true}.
static var _tier_loads := {}
## Library clips a conversation uses (conversation_performance.gd), carried
## over ahead of the rest.
const CONVERSATION_CLIPS := ["listening_gesture", "agree_gesture", "talk_with_right_hand_open", "talk_with_hands_open", "talk_with_left_hand_raised"]
''')
# _instantiate: take a tier from its worker load.
rep('''func _instantiate(path: String) -> Node3D:
	if not scenes.has(path):''','''func _instantiate(path: String) -> Node3D:
	_collect_tier(path, true)
	if not scenes.has(path):''')
rep('''	if level != detail: _reload(level)


func _process(delta: float) -> void:''','''	if level != detail:
		_reload(level)
		return
	# The next tier toward the camera loads on a worker thread while the camera
	# is still a quarter of the way off its boundary, so the switch finds it
	# ready (a near tier takes 260-330 ms from storage on the main thread).
	var coming := _distance_lod(distance * 0.75)
	if coming == level:
		coming = _distance_lod(distance * 1.25)
	if coming != level:
		_prefetch_tier(coming)


## Starts loading a detail tier of this figure on a worker thread.
func _prefetch_tier(level: int) -> void:
	if level < 0 or level > 3 or level == detail:
		return
	var wanted := _path(level)
	if wanted.is_empty() or scenes.has(wanted) or _tier_loads.has(wanted) or not wanted.begins_with("res://assets/meshy/characters/"):
		return
	if ResourceLoader.load_threaded_request(wanted, "PackedScene", true) == OK:
		_tier_loads[wanted] = true


## A tier loaded on a worker thread joins the scene cache; `wait` takes it
## even before the worker is done (the switch needs it now).
static func _collect_tier(wanted: String, wait: bool) -> void:
	if not _tier_loads.has(wanted):
		return
	var status := ResourceLoader.load_threaded_get_status(wanted)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not wait:
		return
	if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
		var scene := ResourceLoader.load_threaded_get(wanted) as PackedScene
		if scene != null:
			scenes[wanted] = scene
	_tier_loads.erase(wanted)


func _process(delta: float) -> void:''')
# Warm-up at the end of _reload: right after the eviction block.
rep('''	elif path.begins_with("res://assets/meshy/characters/"):
		var family := MeshyCharacters.family_prefix(meshy_asset_id)
		for cached_path: String in scenes.keys():
			if cached_path.begins_with(family) and cached_path != path:
				scenes.erase(cached_path)
''','''	elif path.begins_with("res://assets/meshy/characters/"):
		var family := MeshyCharacters.family_prefix(meshy_asset_id)
		for cached_path: String in scenes.keys():
			if cached_path.begins_with(family) and cached_path != path:
				scenes.erase(cached_path)
	_warm_library_clips()


## Library clips this figure may play are carried over to its body on worker
## threads now, the conversation's first, so that the frame which first plays
## one does not stop for it (17-68 ms each, several figures at once).
func _warm_library_clips() -> void:
	var asset := _library_asset()
	if not animator or asset.is_empty() or asset == CIVIL_YOUTH_LIBRARY or not is_instance_valid(_motion.skeleton):
		return
	var urgent: Array = CONVERSATION_CLIPS.duplicate()
	for action: String in ["talk", "wave"]:
		urgent.append_array(_variant_list(action))
	MeshyMotions.prepare(animator, _motion.skeleton, asset, urgent, true)
	var later: Array = []
	for action: String in ["idle", "work", "march", "run"]:
		later.append_array(_variant_list(action))
	MeshyMotions.prepare(animator, _motion.skeleton, asset, later)
''')
open(p,'w').write(s)
print('patched')
