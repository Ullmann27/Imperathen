extends SceneTree
const Weather := preload("res://scripts/domain/local_weather.gd")
const Calendar := preload("res://scripts/domain/world_calendar.gd")
const Look := preload("res://scripts/rendering/village_look.gd")
const Fires := preload("res://scripts/rendering/route_fire_lights.gd")
const Clock := preload("res://scripts/domain/world_clock.gd")
const Model := preload("res://scripts/domain/world_model.gd")
var failures:=0
var checks:=0
func _initialize()->void:
	_run.call_deferred()
func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)
func _run()->void:
	var start:=Calendar.date_to_jdn(Calendar.CAMPAIGN_START)
	check(Weather.sample(Calendar.new_clock(start,6*3600),"italia").rain==0.0,"Authored first morning is dry")
	var model := Model.new()
	model.new_game("italia",true,true,false,true)
	check(int(model.data.calendar.clock.second)==Clock.CAMPAIGN_OPENING_SECOND,"Player-facing campaign starts at 09:00")
	check(Clock.validate(model.data).is_empty(),"Bright start is booked in the real calendar, not a cosmetic override")
	check(Weather.for_state(model.data).kind=="clear","Opening has clear sky")
	var sun := DirectionalLight3D.new()
	var env := Environment.new()
	var darkness := Look.apply_solar_time(9.0,Calendar.season_index(start),sun,env,null)
	check(darkness==0.0 and sun.light_energy>0.5 and env.ambient_light_energy>0.1,"Opening solar state is daylight")
	var dry_energy := sun.light_energy
	var storm := {"from":"storm","to":"storm","mix":1.0}
	Look.apply_city_weather(sun,env,darkness,storm)
	check(sun.light_energy<dry_energy,"City lighting reacts to storm")
	Look.apply_solar_time(9.0,Calendar.season_index(start),sun,env,null)
	check(is_equal_approx(sun.light_energy,dry_energy),"Solar reset prevents cumulative storm darkening")
	sun.free()
	var seen:Dictionary={}
	for day in range(start,start+366):
		for hour in [3,9,15,21]:
			var clock:=Calendar.new_clock(day,hour*3600)
			var a:=Weather.sample(clock,"italia")
			check(a==Weather.sample(clock.duplicate(),"italia"),"Same saved time gives same weather")
			check(float(a.rain)>=0.0 and float(a.rain)<=1.0 and float(a.wetness)>=0.0 and float(a.wetness)<=1.0,"Finite bounded weather")
			seen[a.kind]=true
		for seconds in [0,21600,43200,64800]:
			var now:=Calendar.new_clock(day,seconds)
			var last:=Calendar.new_clock(day-1,86399) if seconds==0 else Calendar.new_clock(day,seconds-1)
			var a:=Weather.sample(last,"italia")
			var b:=Weather.sample(now,"italia")
			check(absf(float(a.rain)-float(b.rain))<0.001 and absf(float(a.wind)-float(b.wind))<0.001 and absf(float(a.wetness)-float(b.wetness))<0.001,"Weather transition continuous at block boundary")
	check(seen.size()==5,"All five fictional weather regimes occur")
	# Temperature and snow (fictional upper-Adriatic lowland climate).
	var year := Calendar.year_of(start)
	var january := Calendar.to_jdn(year + 1, 1, 15)
	var july := Calendar.to_jdn(year, 7, 15)
	check(Weather.air_temperature(january,3*3600,"clear","clear",1.0) < 0.0,"Clear January night freezes")
	check(Weather.air_temperature(july,15*3600,"clear","clear",1.0) > 27.0,"Clear July afternoon is hot")
	check(Weather.air_temperature(july,3*3600,"clear","clear",1.0) < Weather.air_temperature(july,15*3600,"clear","clear",1.0) - 10.0,"Clear nights are much colder than afternoons")
	check(Weather.air_temperature(july,15*3600,"storm","storm",1.0) < Weather.air_temperature(july,15*3600,"clear","clear",1.0) - 5.0,"Storms cool the afternoon")
	check(is_equal_approx(Weather.at_height(10.0,1000.0),3.5),"6.5 degrees colder per kilometre of height")
	check(Weather.snow_share(-3.0)==1.0 and Weather.snow_share(5.0)==0.0,"Snow below freezing, rain when mild")
	var snowy := 0
	var summer_snow := 0
	var smooth := true
	var cover_ok := true
	var winter_cover := 0.0
	var warm_cover := 0.0
	for day in range(start,start+366):
		var month := int(Calendar.from_jdn(day).month)
		for hour in range(0,24,3):
			var a:=Weather.sample(Calendar.new_clock(day,hour*3600),"italia")
			var b:=Weather.sample(Calendar.new_clock(day,hour*3600+1),"italia")
			smooth = smooth and is_finite(float(a.temperature_c)) and absf(float(a.temperature_c)-float(b.temperature_c))<0.01
			var cover := float(a.snow_cover)
			cover_ok = cover_ok and cover>=0.0 and cover<=1.0 and absf(cover-float(b.snow_cover))<0.01
			if month in [12,1,2]:
				winter_cover = maxf(winter_cover,cover)
			if month in [5,6,7,8,9]:
				warm_cover = maxf(warm_cover,cover)
			if float(a.rain)>0.0 and float(a.snow)>0.5:
				snowy += 1
				if month in [5,6,7,8,9]:
					summer_snow += 1
	check(smooth,"Temperature is finite and continuous second by second")
	check(snowy>0,"Some lowland precipitation falls as snow in a year")
	check(summer_snow==0,"No lowland snow from May to September")
	check(cover_ok,"Lying snow stays within 0..1 and changes smoothly")
	check(winter_cover>0.5,"Snow settles into a closed cover at least once in winter")
	check(warm_cover==0.0,"No lying snow from May to September")
	check(float(Weather.sample(null,"italia",3).snow_cover)==0.0,"Clockless legacy winter has no lying snow")
	var turn_a := Weather.sample(Calendar.new_clock(start+40,21599),"italia")
	var turn_b := Weather.sample(Calendar.new_clock(start+40,21600),"italia")
	check(absf(float(turn_a.temperature_c)-float(turn_b.temperature_c))<0.05,"Temperature continuous at a weather block boundary")
	check(Weather.sample(null,"italia",2).kind=="rain","Clockless legacy autumn preserved")
	var fire:=Fires.new()
	root.add_child(fire)
	fire.set_route_context(Vector3.ZERO,PackedVector2Array([Vector2.ZERO,Vector2(0,-6),Vector2(10,-6)]))
	check(fire._route_samples.size()==3,"Lookahead follows path distance")
	check(fire._route_samples[0].is_equal_approx(Vector2(0,-4)) and fire._route_samples[1].is_equal_approx(Vector2(2,-6)),"Forward route samples follow bend")
	fire.free()
	print("LOCAL_WEATHER_PASS" if failures==0 else "LOCAL_WEATHER_FAIL"," checks=",checks," failures=",failures)
	quit(0 if failures==0 else 1)
