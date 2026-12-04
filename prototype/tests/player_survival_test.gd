extends SceneTree
const Model := preload("res://scripts/domain/world_model.gd")
const S := preload("res://scripts/domain/player_survival.gd")
const Clock := preload("res://scripts/domain/world_clock.gd")
const Catalog := preload("res://scripts/city_trade_catalog.gd")
var checks := 0
var failures: Array[String] = []

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		printerr("SURVIVAL_FAILURE ",label)

func _initialize() -> void:
	_run.call_deferred()

func _load_fixture(model, id: String) -> bool:
	var path := "user://survival_fixture_"+id+".json"
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_buffer(FileAccess.get_file_as_bytes("res://tests/fixtures/mission_bridge_data/"+id+".json"))
	f.close()
	var result: Dictionary = model.load_game(path)
	if not result.ok:
		printerr("FIXTURE ", id, " ", result.message)
	return result.ok

func _same_balance(a: Dictionary, b: Dictionary) -> bool:
	for field: String in ["food","water","trained_m","damage_fraction"]:
		if not is_equal_approx(float(a[field]),float(b[field])):
			return false
	return a.meals == b.meals and a.rescues == b.rescues and a.exhausted == b.exhausted

func _run() -> void:
	var model := Model.new()
	_check(_load_fixture(model,"handoff_i02_correct_v5"),"Original I-02 save migrates")
	var before := model.data.village.childhood.duplicate(true) as Dictionary
	model.advance(2,Vector4(0,7,0,0))
	_check(not model.data.world_state.has("survival") and before.completed == model.data.village.childhood.completed,"I-02 guided stage has no survival clock or expenditure")
	_check(not model.execute("drink_at_water",{}).ok and not model.execute("eat_porridge",{}).ok,"I-02 family jug and household food remain mission-owned")
	_check(_load_fixture(model,"handoff_i08_report_v5"),"Existing post-I-03 life loads")
	_check(S.available(model.data),"Existing I-08 fixture opens survival only after its original errand")
	var kid := model.data.player.age as int
	var calendar_before: Dictionary = model.data.calendar.clock.duplicate()
	model.advance(1.0,Vector4(0,3.8,0,0))
	var survival := S.state(model.data)
	_check(survival.water < survival.food and survival.food < 100 and float(model.data.village.unarmed.stamina)<99.0,"Actual running costs existing combat stamina, water falls faster")
	_check(model.data.calendar.clock == calendar_before and survival.trained_m == 0,"No second world clock or training in the fresh reserve")
	var observed := S.measured(Vector3.ZERO,Vector3.ZERO,1.0,true,true,4.6)
	_check(observed == Vector4.ZERO and S.measured(Vector3.ZERO,Vector3(600,0,0),1.0,true,true,4.6)==Vector4.ZERO and S.measured(Vector3.ZERO,Vector3(2,0,0),1.0,true,false,4.6)==Vector4.ZERO,"Blocked movement, teleports and airborne displacement yield no metres")
	_check(S.measured(Vector3.ZERO,Vector3(0,0.2,2),1.0,true,true,4.6).z==2.0,"Grounded uphill motion records only actual horizontal metres")
	model.data.village.unarmed.stamina = 45.0
	model.advance(1.0,Vector4(0,3.8,3.8,0))
	_check(is_equal_approx(S.state(model.data).trained_m,5.7),"Uphill running below 50 percent yields 1.5 times the grounded distance")
	S.state(model.data).trained_m = 999.0
	model.advance(1.0,Vector4(0,3.8,0,0))
	_check(S.level(S.state(model.data),kid) == 2,"First earned training level")
	var fixture_items: Array = model.data.village.childhood.carried.duplicate()
	model.data.village.unarmed.stamina = 0.1
	model.advance(1.0,Vector4(0,3.8,0,0))
	_check(not S.can_run(model.data),"At zero stamina running locks")
	model.advance(2.0)
	_check(not S.can_run(model.data),"Running remains locked below 30 percent")
	model.advance(4.0)
	_check(S.can_run(model.data),"Standing unlocks running above the recovery threshold")
	model.set_player_position(Vector3(45,1.35,45))
	S.state(model.data).water=28.0
	_check(not model.execute("drink_at_water",{}).ok,"Out-of-range water denied")
	model.set_player_position(Vector3(-7,1.35,6))
	_check(model.execute("drink_at_water",{},"well1").ok and is_equal_approx(S.state(model.data).water,63.0),"Actual village well")
	_check(model.execute("drink_at_water",{},"well1").ok and is_equal_approx(S.state(model.data).water,63.0),"Replayed drink is idempotent")
	_check(not model.execute("drink_at_water",{"water":99}).ok,"Forged hydration refused")
	var bank := S.Land.woodland_watering_bank()
	model.set_player_position(Vector3(bank.x,1.1,bank.y))
	_check(S.source(model.data)=="Westliches Bachufer" and model.execute("drink_at_water",{},"brook").ok,"Existing survival command drinks from the real brook bank")
	model.set_player_position(Vector3(bank.x-5,1.1,bank.y))
	_check(S.source(model.data).is_empty(),"No water source in the adjacent dry field")
	model.set_player_position(Vector3(-14.1,1.35,10.39))
	S.state(model.data).food=34.0
	var stock := int(model.data.resources.grain)
	_check(model.execute("eat_porridge",{},"meal1").ok and model.data.resources.grain == stock-1 and is_equal_approx(S.state(model.data).food,59),"Meal debits existing village grain once")
	model.execute("eat_porridge",{},"meal1")
	_check(model.data.resources.grain == stock-1 and model.data.village.childhood.carried == fixture_items,"Meal replay leaves stock and quest objects intact")
	var old_water := float(S.state(model.data).water)
	var old_food := float(S.state(model.data).food)
	var sleeping := model.data.duplicate(true)
	Clock.book(sleeping,"sleep",3600,"Testnacht")
	_check(is_equal_approx(old_water-S.state(sleeping).water,3.0) and is_equal_approx(old_food-S.state(sleeping).food,100.0/30*0.5),"One booked sleeping hour at reduced metabolic rates")
	var p := "user://survival_test_"+str(Time.get_ticks_usec())+".json"
	var written := model.save_game(p)
	_check(written.ok,"Validated save with food ledger and exhausted/training data: " + str(written.message))
	var reload := Model.new()
	_check(reload.load_game(p).ok and _same_balance(S.state(reload.data),S.state(model.data)) and reload.data.resources.grain==stock-1,"Round trip retains stores and progress")
	var r := S.state(model.data)
	r.food=75.0
	r.water=0.0
	r.damage_fraction=0.0
	var hp := int(model.data.player.health)
	model.advance(15.0)
	_check(model.data.player.health==hp-3 and is_equal_approx(S.state(model.data).damage_fraction,1.0/3.0),"Only time with empty water drains health")
	var rescues := int(S.state(model.data).rescues)
	model.advance_city_visit(5*3600)
	_check(S.state(model.data).rescues==rescues+1 and model.data.player.position == [S.HOME.x,S.HOME.y,S.HOME.z] and model.data.player.health==35 and not model.data.progress.career_terminal,"Child wakes at the actual family home alive")
	_check(model.data.world_state.time.last.reason=="Versorgung zu Hause" and model.data.world_state.time.last.seconds==7200,"Two recovery hours booked once")
	_check(model.save_game(p).ok and reload.load_game(p).ok and S.state(reload.data).rescues==rescues+1,"Rescued child and original mission state round trip")
	var adult := {"world_state":{"survival":S.fresh()},"player":{"age":28,"health":5},"village":{"health_delta":0,"unarmed":{"stamina":100.0}}}
	adult.world_state.survival.water=0
	S.needs(adult,3.0,1.0,1.0)
	_check(adult.player.health==1 and adult.world_state.survival.rescues==0,"Adult depletion has no unauthorized terminal or resurrection outcome")
	var food_only := adult.duplicate(true)
	adult.player.health=100
	food_only.player.health=100
	food_only.world_state.survival.water=100
	food_only.world_state.survival.food=0
	S.needs(adult,0.6,1,1)
	S.needs(food_only,0.6,1,1)
	_check(adult.player.health==80 and food_only.player.health==95,"At empty bars dehydration costs four times as much health")
	var jog := model.data.duplicate(true)
	var sprint := model.data.duplicate(true)
	jog.world_state.survival=S.fresh()
	sprint.world_state.survival=S.fresh()
	jog.village.unarmed.stamina = 100.0
	sprint.village.unarmed.stamina = 100.0
	S.exert(jog,10,Vector4(0,38,0,0))
	S.exert(sprint,10,Vector4(0,47.5,0,0),47.5)
	_check(is_equal_approx(jog.village.unarmed.stamina,100.0-100.0/6.0) and sprint.village.unarmed.stamina==0.0,"Starting child gets 60 seconds of jogging or 10 seconds of sprint at full observed speed")
	_check(S.state(sprint).water < S.state(jog).water and S.state(sprint).food<S.state(jog).food,"Faster exertion consumes more provisions")
	var veteran := S.fresh()
	veteran.trained_m = 1000000.0
	_check(S.level(veteran,12)==10 and S.level(veteran,25)==20,"Child and adult training limits")
	S.state(jog).water=20
	S.settle(jog)
	_check(is_equal_approx(jog.village.unarmed.stamina,200.0/3.0),"Low provisions reduce the shared stamina ceiling")
	S.state(jog).food=7
	_check(not S.can_run(jog),"Severe depletion prevents choosing an intense gait")
	var summer := model.data.duplicate(true)
	summer.calendar.clock.second = 22*3600
	_check(S.climate_factors(summer)==Vector2(1.3,1.0),"Night cold accelerates food consumption")
	summer.calendar.clock.second=12*3600
	var got_clear_summer := false
	for i in 30:
		summer.calendar.clock.jdn=S.Calendar.to_jdn(100,7,1)+i
		if S.Weather.for_state(summer).kind=="clear":
			got_clear_summer = S.climate_factors(summer)==Vector2(1.0,1.5)
			break
	_check(got_clear_summer,"Clear summer midday raises water consumption")
	var shopper := Model.new()
	shopper.new_game("italia",true,false,true)
	_check(shopper.execute("city_trade_enable",{}).ok,"Open the regular market book")
	var bakery: Array = Catalog.SHOPS.bakery.position
	shopper.set_player_position(Vector3(bakery[0],1.0,bakery[1]))
	_check(shopper.execute("city_buy",{"shop_id":"bakery","item_id":"bread","quantity":1},"rationbuy").ok,"One real paid ration enters the existing bag")
	shopper.set_player_position(Vector3(38,1.35,40))
	S.state(shopper.data).food=35.0
	var cash := int(shopper.data.resources.denarii)
	_check(shopper.execute("city_consume",{"item_id":"bread"},"rationeat").ok and is_equal_approx(S.state(shopper.data).food,60.0),"Purchased bread restores food outside the market with full combat stamina")
	var bag: Dictionary = shopper.data.village.city_trade
	_check(bag.inventory.bread==0 and bag.used.bread==1 and shopper.data.resources.denarii==cash,"Regular stock and consumption books agree")
	_check(shopper.execute("city_consume",{"item_id":"bread"},"rationeat").ok and not shopper.execute("city_consume",{"item_id":"bread"},"rationagain").ok and is_equal_approx(S.state(shopper.data).food,60.0),"Replay is harmless; no ration can be consumed twice")
	var tired := jog.duplicate(true)
	S.state(tired).food=100.0
	S.state(tired).water=100.0
	S.state(tired).trained_m=0.0
	tired.village.unarmed.stamina=0.0
	S.exert(tired,1.0,Vector4(0,3.8,0,0))
	_check(S.state(tired).trained_m==0.0,"Exhaustion cannot mint training metres")
	var city_before := float(S.state(shopper.data).water)
	var climate := S.climate_factors(shopper.data)
	shopper.advance_city_visit(30,true)
	_check(is_equal_approx(city_before-S.state(shopper.data).water,2.0*climate.y),"Active city time uses real seconds once")
	var waiting_before := float(S.state(shopper.data).water)
	shopper.advance_city_visit(3600)
	_check(is_equal_approx(waiting_before-S.state(shopper.data).water,10.0),"Explicit city waits use game hours once")
	var corrupt := S.fresh()
	corrupt.trained_m=NAN
	_check(not S.valid(corrupt),"Nonfinite counters rejected")
	quit(0 if failures.is_empty() else 1)
	print("PLAYER_SURVIVAL ",checks-failures.size(),"/",checks," failures=",failures)
