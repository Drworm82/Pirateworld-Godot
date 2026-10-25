extends SceneTree


func _initialize() -> void:
	var data: Dictionary = GameData.load_state()

	if data.is_empty():
		printerr("[S2-TEST] ERROR: no se pudieron cargar los datos")
		quit(1)
		return

	print("[S2-TEST] Carga correcta")
	print("[S2-TEST] Estado inicial: ", data.get("current_state"))
	print("[S2-TEST] Destinos: ", data.get("destinations", []).size())
	print("[S2-TEST] Eventos: ", data.get("events", []).size())

	quit(0)
