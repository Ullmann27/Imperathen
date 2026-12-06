extends SceneTree
const Activity := preload("res://scripts/visuals/resident_activity.gd")
const Person := preload("res://scripts/visuals/village_person.gd")
const Behavior := preload("res://scripts/domain/npc_behavior.gd")
const Model := preload("res://scripts/domain/world_model.gd")
const Stock := preload("res://scripts/visuals/workplace_stock.gd")
const AdultCast := preload("res://scripts/visuals/adult_cast.gd")
var failed := 0

## The basket's origin hangs this far from the left hand joint (village_person.gd):
## at a fixed place under a hand without finger joints, by its handle in the
## hooked fingers of a hand that has them (resident_basket_grip_test measures that grip).
const BASKET_HANGS_M := 0.246
const BASKET_HANGS_HOOKED_M := Vector2(0.28, 0.36)
const HandleHook := preload("res://scripts/visuals/handle_hook.gd")


func _hangs(actor: Node3D, gap: float) -> bool:
	if HandleHook.fits(actor._motion.skeleton):
		return gap >= BASKET_HANGS_HOOKED_M.x and gap <= BASKET_HANGS_HOOKED_M.y
	return absf(gap - BASKET_HANGS_M) < 0.01


func _grip_gap(actor: Node3D) -> float:
	var skeleton: Skeleton3D = actor._motion.skeleton
	if not is_instance_valid(skeleton) or not is_instance_valid(actor._resident_prop):
		return -1.0
	var hand: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Hand_L"))).origin
	return hand.distance_to(actor._resident_prop.global_position)

func _initialize() -> void:
	_run.call_deferred()
func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)
func _run() -> void:
	var resident := {"act":"water","arr":10,"until":40,"bag":{}}
	var old := resident.duplicate(true)
	check(Activity.city_prop(resident,5)=="water","Water errands carry actual vessel")
	check(resident==old,"Presentation never changes the resident ledger")
	resident = {"act":"haul","arr":10,"until":40,"bag":{"oil":2}}
	check(Activity.city_prop(resident,5)=="amphora","Transport with oil has a visible amphora")
	resident.bag = {}
	check(Activity.city_prop(resident,5)=="","No cargo before collection")
	resident = {"act":"shop","arr":10,"until":40,"with":3,"step":2,"talked":-1000,"bag":{}}
	check(Activity.partner_id(resident,12)==3 and Activity.partner_id(resident,40)==-1,"Haggling follows actual scheduled contact")
	resident = {"act":"gossip","arr":0,"until":1000,"with":5,"talked":10}
	check(Activity.partner_id(resident,50)==5 and Activity.partner_id(resident,250)==-1,"No indefinite conversation")
	check(Activity.speaker(3,5,0)!=Activity.speaker(3,5,5) and Activity.speaker(3,5,0)==Activity.speaker(5,3,0),"Consistent alternating speakers")
	check(Activity.standing_work({"act":"work","arr":10,"until":40},12),"Work intent uses actual workplace animation")
	check(not Activity.standing_work({"act":"work","arr":10,"until":40},5),"No work animation while commuting")
	check(Behavior.daily_window({"calendar":{"clock":{"second":12*3600+14*60+30}}},"flavia")=="meal","Staggered lunchtime overlaps at midday")
	check(Behavior.daily_window({"calendar":{"clock":{"second":20*3600}}},"flavia")=="evening","Evening follows world clock")
	check(Behavior.daily_window({},"flavia")=="","Legacy saves retain behavior")
	var model := Model.new()
	model.new_game("italia",true,true)
	var data := model.data
	data.calendar.clock.second = 12*3600+14*60+30
	data.village.behavior.people.flavia.next_decision = 0.0
	data.village.behavior.people.flavia.observed = false
	data.village.behavior.people.flavia.fatigue = 12.0
	data.village.behavior.people.flavia.social_need = 10.0
	var ledger: Dictionary = data.resources.duplicate(true)
	Behavior._decide_all(data,0.0)
	check(Behavior.view(data,"flavia").activity=="meal","Actual resident decision chooses midday break")
	check(Behavior.view(data,"lucius").activity!="meal","Guard retains duty")
	check(data.resources==ledger,"Daytime choice cannot create goods")
	check(Behavior.validate(data).is_empty(),"New decision remains compatible with the saved state contract")
	check(Stock.pile_count(0,240)==0 and Stock.pile_count(120,240)==2 and Stock.pile_count(240,240)==3,"Stock visibility follows depletion")
	var workplace := Node3D.new()
	root.add_child(workplace)
	var piles := Stock.build(workplace,"woodcamp")
	check(piles.size()==3,"Three real imported Meshy wood piles")
	Stock.sync(piles,"woodcamp",{"forest":0})
	check(piles.all(func(item: Node3D)->bool: return not item.visible),"Depleted stock disappears")
	Stock.sync(piles,"woodcamp",{"forest":240})
	check(piles.all(func(item: Node3D)->bool: return item.visible),"Replenished stock appears")
	workplace.free()
	# Every imported stock model stands on the workplace apron (top at y = 0):
	# its lowest drawn vertex lies within 3 cm of it, none floats or sinks.
	for kind: String in ["woodcamp","quarry","farm"]:
		var site := Node3D.new()
		root.add_child(site)
		var built := Stock.build(site,kind)
		check(built.size()==3,"Three imported stock models for "+kind)
		for pile: Node3D in built:
			var low := INF
			for mesh: MeshInstance3D in pile.find_children("*","MeshInstance3D",true,false):
				if mesh.mesh == null:
					continue
				for vertex: Vector3 in mesh.mesh.get_faces():
					low = minf(low,(mesh.global_transform*vertex).y)
			print("STOCK_GROUNDING %s %s bottom_m=%.4f" % [kind,pile.name,low])
			check(is_finite(low) and absf(low) <= .03,"%s %s stands on the apron within 3 cm (%.3f m)" % [kind,pile.name,low])
		site.free()
	var actor := Person.new()
	root.add_child(actor)
	# The basket's bearer is a resident with an approved figure of his own where
	# one is installed. Without it nobody is shown (AdultCast, owner's rule of
	# 03.12.2026) and a basket must not hang in the air.
	actor.configure_resident("italia",35,"civilian_man",3,null,"vil:gaius" if AdultCast.complete("gaius") else "test-resident")
	actor.set_resident_prop("basket")
	check(is_instance_valid(actor._resident_prop),"Real imported basket instantiated")
	actor.drive(0.0)
	actor._process(0.1)
	var borne: bool = is_instance_valid(actor.body) and not actor.body.find_children("*","MeshInstance3D",true,false).is_empty()
	check(is_instance_valid(actor._resident_prop) and actor._resident_prop.visible == borne,"Real prop follows a shown resident in idle; without its bearer nothing hangs in the air (bearer shown: %s)" % borne)
	var hung := _grip_gap(actor)
	check(not borne or _hangs(actor, hung),"The basket hangs from his left hand in idle (%.3f m from the hand joint)" % hung)
	var first := actor._resident_prop
	actor._reload(1)
	actor._process(0.1)
	check(actor._resident_prop==first and first.visible == borne,"LOD replacement preserves actual activity prop")
	check(not borne or (_hangs(actor, _grip_gap(actor)) and absf(_grip_gap(actor) - hung) < 0.01),"The same basket hangs from his left hand after the detail change (%.3f m, before %.3f m)" % [_grip_gap(actor), hung])
	actor.set_resident_prop("")
	check(not is_instance_valid(actor._resident_prop),"Ending task removes visible prop")
	actor.free()
	print("RESIDENT_ACTIVITY_PASS" if failed==0 else "RESIDENT_ACTIVITY_FAIL")
	quit(0 if failed==0 else 1)
