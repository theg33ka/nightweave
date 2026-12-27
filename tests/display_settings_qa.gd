extends SceneTree
func _initialize():
	for p in ProjectSettings.get_property_list():
		var n:=str(p.name)
		if ("font" in n and ("multichannel" in n or "msdf" in n or "oversampling" in n)) or "allow_hidpi" in n:
			print(n,"=",ProjectSettings.get_setting(n))
	quit()
