extends RefCounted
## Deterministic local weather from the saved campaign date/time. This is a
## fictional climate model, not a claim about actual weather in 58 BC.
## Shared by presentation and villagers; no random runtime state or save migration.
const Calendar := preload("res://scripts/domain/world_calendar.gd")
const BLOCK_SECONDS := 21600
const TRANSITION_SECONDS := 1800
const KINDS := ["clear","overcast","rain","mist","storm"]
const RAIN := {"clear":0.0,"overcast":0.0,"rain":0.62,"mist":0.0,"storm":1.0}
const WIND := {"clear":0.7,"overcast":1.1,"rain":1.3,"mist":0.35,"storm":2.1}
const WET := {"clear":0.04,"overcast":0.12,"rain":0.78,"mist":0.3,"storm":1.0}
## Air temperature (°C): monthly lowland means at sea level in the range of
## today's upper Adriatic plain (about 45.6° N), a fictional model like the
## rest of this file. Index 0 = January; anchored mid-month.
const MONTH_MEAN_C := [3.0, 4.5, 8.5, 12.5, 17.0, 21.0, 23.5, 23.0, 19.0, 13.5, 8.5, 4.0]
## Half of the day-night swing; warmest at 15:00, coldest at 03:00.
const DAY_SWING_C := {"clear":5.5,"overcast":2.5,"rain":2.0,"mist":1.5,"storm":2.0}
const KIND_OFFSET_C := {"clear":0.0,"overcast":-1.0,"rain":-2.5,"mist":-1.0,"storm":-4.0}
const LAPSE_C_PER_M := -0.0065
## Precipitation falls as snow below SNOW_ALL_C and as rain above SNOW_NONE_C.
const SNOW_ALL_C := -1.0
const SNOW_NONE_C := 2.0
const LEGACY_SEASON_C := [12.5, 22.0, 13.5, 4.0]
# Lying snow (0 bare .. 1 closed cover), integrated hour by hour over the
# last SNOW_LOOKBACK_H hours of this deterministic weather: no save field.
const SNOW_LOOKBACK_H := 120
const SNOW_PER_H := 0.35        # cover gained per hour of storm-strength snowfall
const SNOW_MELT_PER_C_H := 0.03 # cover lost per hour and degree above SNOW_MELT_C
const SNOW_MELT_C := 0.5
const SNOW_RAIN_MELT_PER_H := 0.15
# Clear / cloudy / rain / mist cumulative percentages, by season.
const CHANCES := [[44,68,86,96],[62,78,92,95],[29,54,83,95],[35,61,83,97]]

static func kind_for(jdn: int, block: int, origin: String) -> String:
	var day := jdn + floori(float(block)/4.0)
	var slot := posmod(block,4)
	# The authored first morning is deliberately readable; later weather is
	# independent of mission choices. Preserve the initial opening sunlight.
	if day == Calendar.date_to_jdn(Calendar.CAMPAIGN_START) and slot < 2:
		return "clear"
	var season := clampi(Calendar.season_index(day),0,3)
	var value := posmod(hash("climate-v1:%s:%d:%d" % [origin,day,slot]),100)
	var cuts: Array = CHANCES[season]
	for i in cuts.size():
		if value < int(cuts[i]):
			return KINDS[i]
	return "storm"

static func sample(clock: Variant, origin: String, legacy_season: int = 0) -> Dictionary:
	if not Calendar.validate_clock(clock):
		var legacy := "rain" if posmod(legacy_season,4)==2 else "clear"
		var mild := float(LEGACY_SEASON_C[posmod(legacy_season,4)])
		return {"from":legacy,"to":legacy,"mix":1.0,"rain":RAIN[legacy],"wind":WIND[legacy],"wetness":WET[legacy],"kind":legacy,
			"temperature_c":mild,"snow":snow_share(mild),"snow_cover":0.0}
	var day := int(clock.jdn)
	var second := int(clock.second)
	@warning_ignore("integer_division")
	var block := second / BLOCK_SECONDS
	var current := kind_for(day,block,origin)
	var previous := kind_for(day,block-1,origin)
	var blend := smoothstep(0.0,float(TRANSITION_SECONDS),float(second % BLOCK_SECONDS))
	# The end of each block is exactly the start of the next. Wetting is
	# faster than drying; two previous blocks retain residual dampness.
	var before_wet := settled_wetness(day,block-1,origin)
	var after_wet := settled_wetness(day,block,origin)
	var wet_mix := smoothstep(0.0,float(TRANSITION_SECONDS if after_wet>=before_wet else BLOCK_SECONDS),float(second%BLOCK_SECONDS))
	var air := air_temperature(day,second,previous,current,blend)
	return {"from":previous,"to":current,"mix":blend,
		"rain":lerpf(float(RAIN[previous]),float(RAIN[current]),blend),
		"wind":lerpf(float(WIND[previous]),float(WIND[current]),blend),
		"wetness":lerpf(before_wet,after_wet,wet_mix),"kind":current if blend>=0.5 else previous,
		"temperature_c":air,"snow":snow_share(air),"snow_cover":snow_cover(day,second,origin)}


## Lying snow on lowland ground at this moment: snowfall builds it up,
## warmth above SNOW_MELT_C and rain on snow wear it down.
static func snow_cover(jdn: int, second: int, origin: String) -> float:
	var cover := 0.0
	for back in range(SNOW_LOOKBACK_H, -1, -1):
		var at := second - back * 3600
		var day := jdn + floori(float(at) / float(Calendar.DAY_SECONDS))
		var of_day := posmod(at, Calendar.DAY_SECONDS)
		@warning_ignore("integer_division")
		var kind := kind_for(day, of_day / BLOCK_SECONDS, origin)
		var air := air_temperature(day, of_day, kind, kind, 1.0)
		var fall := float(RAIN[kind])
		var share := snow_share(air)
		cover += fall * share * SNOW_PER_H - fall * (1.0 - share) * SNOW_RAIN_MELT_PER_H - maxf(air - SNOW_MELT_C, 0.0) * SNOW_MELT_PER_C_H
		cover = clampf(cover, 0.0, 1.0)
	return cover


## Air temperature at sea level (°C) for a saved day and second, blended
## between two weather kinds like the rest of sample(). Add
## LAPSE_C_PER_M * height for ground above sea level (at_height()).
static func air_temperature(jdn: int, second: int, from_kind: String, to_kind: String, blend: float) -> float:
	var date := Calendar.from_jdn(jdn)
	if date.is_empty():
		return float(MONTH_MEAN_C[4])
	var length := float(Calendar.days_in_month(int(date.year), int(date.month)))
	# Month position in [0, 12): the mean of month i holds at i + 0.5.
	var at := float(int(date.month) - 1) + (float(date.day) - .5) / length - .5
	var low := floori(at)
	var mean := lerpf(float(MONTH_MEAN_C[posmod(low, 12)]), float(MONTH_MEAN_C[posmod(low + 1, 12)]), at - float(low))
	var swing := lerpf(float(DAY_SWING_C[from_kind]), float(DAY_SWING_C[to_kind]), blend)
	var offset := lerpf(float(KIND_OFFSET_C[from_kind]), float(KIND_OFFSET_C[to_kind]), blend)
	var hour := float(posmod(second, Calendar.DAY_SECONDS)) / 3600.0
	return mean + offset + swing * cos(TAU * (hour - 15.0) / 24.0)


static func at_height(temperature_c: float, height_m: float) -> float:
	return temperature_c + LAPSE_C_PER_M * maxf(height_m, 0.0)


## Share of the precipitation that falls as snow at this air temperature.
static func snow_share(temperature_c: float) -> float:
	return 1.0 - smoothstep(SNOW_ALL_C, SNOW_NONE_C, temperature_c)

static func settled_wetness(day: int, block: int, origin: String) -> float:
	return maxf(float(WET[kind_for(day,block,origin)]),maxf(float(WET[kind_for(day,block-1,origin)])*0.18,float(WET[kind_for(day,block-2,origin)])*0.04))

## Shared city shelter classification. Do not treat the first half of a rain
## crossfade as a fully wet street. "cloudy" preserves old city save vocabulary.
static func city_kind(clock: Variant, origin: String = "italia") -> String:
	var conditions := sample(clock,origin)
	var kind := str(conditions.kind)
	if float(conditions.rain)>=0.35:
		return "storm" if kind=="storm" else "rain"
	if kind in ["rain","storm","overcast"]:
		return "cloudy"
	return kind


static func for_state(data: Dictionary) -> Dictionary:
	var clock: Variant = data.get("calendar",{}).get("clock")
	if Calendar.validate_clock(clock):
		@warning_ignore("integer_division")
		clock = Calendar.new_clock(int(clock.jdn),int(clock.second)/300*300)
	return sample(clock,str(data.get("origin_id","italia")),int(data.get("strategy",{}).get("turn",0)))
