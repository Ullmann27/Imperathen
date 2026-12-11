extends RefCounted
## Decision by Heinz, 11.12.2026: "Erwachsene ohne eigenes Modell nicht
## pauschal ausblenden. Bei benannten Figuren kein falsches Gesicht einsetzen;
## fehlende Figuren ausdrücklich melden."
## A named adult without a figure of their own stays absent, nobody wears a
## stranger's face, and the absence is reported here by name and reason. An
## unnamed adult without an admitted body is reported by place and kind.
## This only reports: it shows, hides and casts nobody.
const Characters := preload("res://scripts/visuals/meshy_character_registry.gd")
const MARKER := "IMPERATHEN_ADULT_ABSENT"
## The person has no figure of their own (none was commissioned).
const NO_OWN_FIGURE := "no_own_figure_commissioned"
## Their own figure exists but is not installed in this build.
const NOT_INSTALLED := "own_figure_not_installed"
## The figure under this key belongs to someone else (Characters.PORT_CAST).
const OTHER_PERSON := "figure_belongs_to_other_person"
## Their own figure is installed but the roster shows them as another kind.
const ROSTER_DIFFERS := "roster_differs_from_figure"
## Nobody unnamed of this kind has an admitted body.
const NO_UNNAMED_BODY := "no_admitted_body_unnamed"

static var _named := {}
static var _unnamed := {}


static func reason_for(named_id: String, scope: String) -> String:
	if Characters.PORT_CAST.has(named_id) and scope not in ["port", "capua"]:
		return OTHER_PERSON
	var asset := str(Characters.OWNER_STORY.get(named_id, ""))
	if asset.is_empty():
		return NO_OWN_FIGURE
	if not Characters.has_complete_set(asset):
		return NOT_INSTALLED
	return ROSTER_DIFFERS


## Reports a named adult whose figure is not shown. Returns whether they are
## missing; someone with a body is not reported.
static func note_named(person: Node, scope: String, named_id: String, display_name: String) -> bool:
	if is_instance_valid(person) and person.has_method("shown") and bool(person.call("shown")):
		return false
	var key := scope + "/" + named_id
	if not _named.has(key):
		var row := {"scope": scope, "id": named_id, "name": display_name, "reason": reason_for(named_id, scope)}
		_named[key] = row
		print(MARKER + " " + JSON.stringify(row))
	return true


## Reports an unnamed adult place without a body. One line per place and kind;
## further people of the same kind are counted, each place once.
static func note_unnamed(person: Node, scope: String, kind: String, place: String) -> bool:
	if is_instance_valid(person) and person.has_method("shown") and bool(person.call("shown")):
		return false
	var key := scope + "/" + kind
	if not _unnamed.has(key):
		_unnamed[key] = {"scope": scope, "kind": kind, "reason": NO_UNNAMED_BODY, "places": {}}
		print(MARKER + " " + JSON.stringify({"scope": scope, "kind": kind, "reason": NO_UNNAMED_BODY}))
	(_unnamed[key].places as Dictionary)[place] = true
	return true


static func named_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for key: String in _named:
		rows.append((_named[key] as Dictionary).duplicate())
	return rows


static func unnamed_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for key: String in _unnamed:
		var row: Dictionary = _unnamed[key]
		rows.append({"scope": row.scope, "kind": row.kind, "reason": row.reason, "count": (row.places as Dictionary).size()})
	return rows


static func reset() -> void:
	_named.clear()
	_unnamed.clear()
