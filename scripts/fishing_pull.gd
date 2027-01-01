extends RefCounted
## One shared clock for the crank, angler, line and fish.
const LINKS := 12
var links := PackedFloat32Array()
var phase := 0.
var lift := 0.
var wind := 0.
var take_up := 1.
var weight := 1.
var surge := 0.
var impact := 0.
var reaction := 0.
var splash := false
var _cooldown := 0.
var _impulse := 0.
var _last_side := 0
var _wind_active := false

func _init() -> void:
	links.resize(LINKS + 1)

func configure(species: Dictionary, rarity: int) -> void:
	var power := float(species.get("power",1.))
	var mass := float(species.get("max_kg",2.))
	weight = clampf(.72 + .16 * power + .105 * rarity + .06 * log(1.+mass),.85,1.65)

func step(dt: float, side: float, matched: bool, winding: bool, rushing: bool, age: float) -> void:
	if winding and not _wind_active:
		phase = 0.
	_wind_active = winding
	if winding:
		phase = fmod(phase + TAU * dt / (.84 + .24 * (weight - 1.)), TAU)
	# Gain most ground on the upstroke, wind the slack on the downstroke.
	take_up = 1. + .65 * sin(phase) if winding else 1.
	var blend := 1. - exp(-19.*dt)
	lift = lerpf(lift,.5 - .5*cos(phase) if winding else 0.,blend)
	wind = lerpf(wind,.61 - .39*sin(phase) if winding else 0.,blend)
	surge = lerpf(surge,weight * exp(-age * 5.) if rushing else 0.,blend)
	# Travel along the line in about 0.15 s, independent of frame rate.
	links[0] = side
	var count := clampi(ceili(dt*180.),1,18)
	var follow := 1. - exp(-94.*dt/count)
	for sub in range(count):
		for i in range(LINKS,0,-1):
			links[i] = lerpf(links[i], links[i-1], follow)
	var transmitted := links[LINKS]
	var engaged := matched and transmitted * side > .35
	reaction = lerpf(reaction,transmitted / weight if engaged else 0.,1.-exp(-13.*dt))
	_impulse *= exp(-8.*dt)
	impact = lerpf(impact,_impulse,1.-exp(-28.*dt))
	_cooldown = maxf(0.,_cooldown-dt)
	splash = false
	var direction := int(signf(side)) if engaged else 0
	if direction != 0 and direction != _last_side and _cooldown <= 0.:
		_impulse = weight
		splash = true
		_cooldown = .45
	_last_side = direction

func deflection(u: float) -> float:
	var x := u*LINKS
	var i := clampi(int(x),0,LINKS-1)
	var wave := lerpf(links[i],links[i+1],x-i)
	return (wave - lerpf(links[0],links[LINKS],u)) * sin(PI*u)
