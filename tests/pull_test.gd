extends SceneTree

const Pull := preload("res://scripts/fishing_pull.gd")
var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void:
	for fps in [30,60,120]:
		var dt: float = 1./fps
		var p := Pull.new()
		var first := 0.
		var count := 0
		var peak := 0.
		for frame in range(fps):
			p.step(dt,1.,true,false,true,frame*dt)
			if p.splash:
				first = (frame+1)*dt
				count += 1
			peak = maxf(peak,absf(p.deflection(.5)))
			check(absf(p.deflection(0.))+absf(p.deflection(1.)) < .0001,"Fixed endpoints")
		check(count==1 and first >= .09 and first < .21,"Propagation")
		check(peak>.15 and absf(p.deflection(.5)) < .01,"Wave must settle")
		for frame in range(fps):
			p.step(dt,-1.,false,false,true,frame*dt)
		check(absf(p.reaction)<.001,"Wrong side must not assist")
		var total := 0.
		var raised := 0.
		var wound := 0.
		for frame in range(roundi(.84*fps)):
			p.step(dt,0.,false,true,false,0.)
			total += p.take_up*dt
			raised = maxf(raised,p.lift)
			wound = maxf(wound,p.wind)
		check(absf(total-.84)<.03 and raised>.85 and wound>.85,"Full reel cycle")
		print(fps," FPS, line travel ",first," s, take-up ",total)
	if failures == 0: print("Pull tests passed")
	quit(1 if failures else 0)
