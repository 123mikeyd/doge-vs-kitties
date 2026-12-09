extends SceneTree
func _initialize() -> void:
	var s = load("res://simulation.gd").new()
	s.configure_landscape(42,0,4)
	if s.map_landscape!=4:
		print("FAIL selected Noise Island unavailable")
		quit(1)
		return
	assert(s.terrain.LANDSCAPES[4]=="Noise Island")
	assert(s.units.size()==6)
	for u in s.units:
		assert(not s.blocked(u.pos) and u.pos.y<660)
	print("PASS Noise Island integration")
	quit()
