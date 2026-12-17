extends Control

signal minijeu_termine(reussi: bool, score: int)

@export var duree_secondes: float = 30.0
@export var nombre_reservoirs: int = 6
@export var seuil_alerte: float = 5.0
@export var distance_depot: float = 75.0

var temps_restant: float = 0.0
var reservoirs_couverts: int = 0
var actif: bool = true
var boite_tenue: Control = null
var decalage_souris: Vector2 = Vector2.ZERO
var reservoirs_pris: Array[Control] = []

var label_temps: Label
var label_compteur: Label
var rect_flash: ColorRect
var timer: Timer
var reservoirs: Array[Control] = []
var boites: Array[Control] = []

func _ready() -> void:
	temps_restant = duree_secondes
	reservoirs_couverts = 0
	actif = true
	_creer_ui()
	_creer_elements()
	timer = Timer.new()
	timer.wait_time = 1.0
	timer.timeout.connect(_sur_tick)
	add_child(timer)
	timer.start()

func _creer_ui() -> void:
	label_temps = Label.new()
	label_temps.position = Vector2(24, 20)
	add_child(label_temps)

	label_compteur = Label.new()
	label_compteur.position = Vector2(24, 52)
	add_child(label_compteur)

	rect_flash = ColorRect.new()
	rect_flash.color = Color(1, 1, 1, 0)
	rect_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect_flash.z_index = 50
	add_child(rect_flash)

	_mettre_a_jour_texte()

func _creer_elements() -> void:
	for i in range(nombre_reservoirs):
		var res := ColorRect.new()
		res.size = Vector2(64, 64)
		res.color = Color(0.85, 0.25, 0.2)
		res.position = Vector2(180 + i * 130, 380)
		add_child(res)
		reservoirs.append(res)

		var boite := ColorRect.new()
		boite.size = Vector2(64, 64)
		boite.color = Color(0.25, 0.55, 0.85)
		boite.position = Vector2(180 + i * 130, 160)
		boite.z_index = 5
		boite.gui_input.connect(_sur_input_boite.bind(boite))
		add_child(boite)
		boites.append(boite)

func _sur_input_boite(event: InputEvent, boite: Control) -> void:
	if not actif:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			commencer_glisser(boite, event.global_position)
		elif boite_tenue == boite:
			terminer_glisser(reservoirs)

func commencer_glisser(boite: Control, pos_souris: Vector2) -> void:
	if not actif:
		return
	boite_tenue = boite
	decalage_souris = boite.global_position - pos_souris
	boite.z_index = 20
	var tween := create_tween()
	tween.tween_property(boite, "scale", Vector2(1.12, 1.12), 0.08)

func _process(_delta: float) -> void:
	if boite_tenue != null and actif:
		boite_tenue.global_position = get_global_mouse_position() + decalage_souris

func terminer_glisser(zones: Array[Control]) -> void:
	if boite_tenue == null:
		return
	var boite := boite_tenue
	boite_tenue = null
	boite.z_index = 5
	for res in zones:
		if res in reservoirs_pris:
			continue
		var c_boite := boite.global_position + boite.size * 0.5
		var c_res := res.global_position + res.size * 0.5
		if c_boite.distance_to(c_res) <= distance_depot:
			boite.global_position = res.global_position
			if boite is ColorRect:
				(boite as ColorRect).color = Color(0.35, 0.75, 0.3)
			reservoirs_pris.append(res)
			_animer_validation(boite)
			_ajouter_couverture()
			return
	var retour := create_tween()
	retour.tween_property(boite, "scale", Vector2(1.0, 1.0), 0.1)

func _animer_validation(boite: Control) -> void:
	var tween := create_tween()
	tween.tween_property(boite, "scale", Vector2(1.22, 1.22), 0.08)
	tween.tween_property(boite, "scale", Vector2(1.0, 1.0), 0.12)
	var t_cpt := create_tween()
	t_cpt.tween_property(label_compteur, "scale", Vector2(1.15, 1.15), 0.08)
	t_cpt.tween_property(label_compteur, "scale", Vector2(1.0, 1.0), 0.12)

func _ajouter_couverture() -> void:
	if not actif:
		return
	reservoirs_couverts += 1
	_mettre_a_jour_texte()
	if reservoirs_couverts >= nombre_reservoirs:
		_finir(true)

func _sur_tick() -> void:
	if not actif:
		return
	temps_restant -= 1.0
	_mettre_a_jour_texte()
	_animer_chrono()
	if temps_restant <= 0.0:
		_finir(false)

func _animer_chrono() -> void:
	if temps_restant <= seuil_alerte:
		label_temps.modulate = Color(0.85, 0.2, 0.2)
	else:
		label_temps.modulate = Color.WHITE
	var tween := create_tween()
	tween.tween_property(label_temps, "scale", Vector2(1.12, 1.12), 0.08)
	tween.tween_property(label_temps, "scale", Vector2(1.0, 1.0), 0.1)

func _jouer_effet_fin(reussi: bool) -> void:
	if reussi:
		rect_flash.color = Color(0.46, 0.72, 0.16, 0.35)
		var t_ok := create_tween()
		t_ok.tween_property(rect_flash, "color:a", 0.0, 0.35)
	else:
		rect_flash.color = Color(1.0, 0.45, 0.1, 0.65)
		var t_flash := create_tween()
		t_flash.tween_property(rect_flash, "color:a", 0.0, 0.4)
		var pos_base := position
		var t_sec := create_tween()
		t_sec.tween_property(self, "position", pos_base + Vector2(-10, 6), 0.05)
		t_sec.tween_property(self, "position", pos_base + Vector2(10, -6), 0.05)
		t_sec.tween_property(self, "position", pos_base + Vector2(-6, -4), 0.05)
		t_sec.tween_property(self, "position", pos_base, 0.05)

func _finir(reussi: bool) -> void:
	if not actif:
		return
	actif = false
	timer.stop()
	_jouer_effet_fin(reussi)
	var score := int(max(0.0, temps_restant)) * 10 + reservoirs_couverts * 50
	if has_method("terminer"):
		call("terminer", reussi, score)
	minijeu_termine.emit(reussi, score)

func _mettre_a_jour_texte() -> void:
	label_temps.text = "Temps : " + str(int(max(0.0, temps_restant)))
	label_compteur.text = "Couverts : " + str(reservoirs_couverts) + " / " + str(nombre_reservoirs)
