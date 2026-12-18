extends Minijeu

@export var fragments_requis: int = 4
@export var mauvais_fragments: int = 3
@export var vies_depart: int = 3
@export var taille_ecran := Vector2(1280, 720)

var fragments_valides: int = 0
var vies: int = 0
var actif: bool = true

var racine_ui: Control
var label_consigne: Label
var label_progression: Label
var label_vies: Label
var slots_cle: Array[ColorRect] = []
var rect_flash: ColorRect

func _ready() -> void:
	if nom_minijeu == "minijeu":
		nom_minijeu = "laboratoire"
	fragments_valides = 0
	vies = vies_depart
	actif = true
	_creer_ui()
	_creer_slots_cle()
	_creer_fragments()
	_mettre_a_jour_hud()

func _creer_ui() -> void:
	racine_ui = Control.new()
	racine_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(racine_ui)

	var fond := ColorRect.new()
	fond.color = Color(0.11, 0.15, 0.17, 1.0)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	racine_ui.add_child(fond)

	label_consigne = Label.new()
	label_consigne.text = "Laboratoire : cliquez sur les bons fragments pour compléter la clé (évitez les mauvais)."
	label_consigne.position = Vector2(24, 16)
	racine_ui.add_child(label_consigne)

	label_progression = Label.new()
	label_progression.position = Vector2(24, 48)
	racine_ui.add_child(label_progression)

	label_vies = Label.new()
	label_vies.position = Vector2(24, 78)
	racine_ui.add_child(label_vies)

	rect_flash = ColorRect.new()
	rect_flash.color = Color(1, 1, 1, 0)
	rect_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect_flash.z_index = 50
	racine_ui.add_child(rect_flash)

func _creer_slots_cle() -> void:
	slots_cle.clear()
	var depart_x := taille_ecran.x * 0.5 - (fragments_requis * 76.0) * 0.5
	for i in range(fragments_requis):
		var slot := ColorRect.new()
		slot.size = Vector2(64, 64)
		slot.color = Color(0.24, 0.28, 0.32, 1.0)
		slot.position = Vector2(depart_x + i * 76.0, 150.0)
		racine_ui.add_child(slot)
		slots_cle.append(slot)

func _creer_fragments() -> void:
	var cartes: Array[Dictionary] = []
	for i in range(fragments_requis):
		cartes.append({"est_bon": true, "texte": "Fragment #" + str(i + 1)})
	for i in range(mauvais_fragments):
		cartes.append({"est_bon": false, "texte": "Rebut #" + str(i + 1)})
	cartes.shuffle()

	var total := cartes.size()
	var colonnes := 4
	var largeur_carte := 170.0
	var hauteur_carte := 84.0
	var espacement_x := 28.0
	var espacement_y := 28.0
	var cols_visibles: int = mini(total, colonnes)
	var grille_largeur: float = float(cols_visibles) * largeur_carte + float(maxi(0, cols_visibles - 1)) * espacement_x
	var start_x := (taille_ecran.x - grille_largeur) * 0.5
	var start_y := 290.0

	for i in range(total):
		var info: Dictionary = cartes[i]
		var col := i % colonnes
		var ligne := i / colonnes

		var btn := Button.new()
		btn.text = str(info["texte"])
		btn.size = Vector2(largeur_carte, hauteur_carte)
		btn.position = Vector2(
			start_x + col * (largeur_carte + espacement_x),
			start_y + ligne * (hauteur_carte + espacement_y)
		)
		btn.pivot_offset = btn.size * 0.5
		btn.pressed.connect(_sur_clic_fragment.bind(btn, bool(info["est_bon"])))
		racine_ui.add_child(btn)

func _sur_clic_fragment(btn: Button, est_bon: bool) -> void:
	if not actif or btn.disabled:
		return
	btn.disabled = true

	if est_bon:
		var idx := fragments_valides
		fragments_valides += 1
		if idx < slots_cle.size():
			slots_cle[idx].color = Color(0.95, 0.78, 0.18, 1.0)
			var t_slot := create_tween()
			t_slot.tween_property(slots_cle[idx], "scale", Vector2(1.18, 1.18), 0.08)
			t_slot.tween_property(slots_cle[idx], "scale", Vector2(1.0, 1.0), 0.12)

		btn.modulate = Color(0.45, 0.88, 0.45, 1.0)
		_jouer_son("res://assets/audio/key_pickup.wav")
		_mettre_a_jour_hud()

		if fragments_valides >= fragments_requis:
			_finir(true)
	else:
		vies -= 1
		btn.modulate = Color(0.92, 0.3, 0.3, 1.0)
		_jouer_son("res://assets/audio/player_hurt.wav")
		_effet_erreur()
		_mettre_a_jour_hud()

		if vies <= 0:
			_finir(false)

func _effet_erreur() -> void:
	rect_flash.color = Color(0.9, 0.2, 0.2, 0.4)
	var t_flash := create_tween()
	t_flash.tween_property(rect_flash, "color:a", 0.0, 0.25)

	var pos_base := position
	var t_sec := create_tween()
	t_sec.tween_property(self, "position", pos_base + Vector2(-8, 5), 0.04)
	t_sec.tween_property(self, "position", pos_base + Vector2(8, -5), 0.04)
	t_sec.tween_property(self, "position", pos_base, 0.04)

func _finir(reussi: bool) -> void:
	if not actif:
		return
	actif = false

	if reussi:
		_jouer_son("res://assets/audio/ui_victory.wav")
		rect_flash.color = Color(0.35, 0.8, 0.25, 0.35)
		var t_ok := create_tween()
		t_ok.tween_property(rect_flash, "color:a", 0.0, 0.35)
	else:
		_jouer_son("res://assets/audio/ui_game_over.wav")
		rect_flash.color = Color(1.0, 0.4, 0.1, 0.6)
		var t_ko := create_tween()
		t_ko.tween_property(rect_flash, "color:a", 0.0, 0.4)

	terminer(reussi, 0)

func _mettre_a_jour_hud() -> void:
	label_progression.text = "Clé : " + str(fragments_valides) + " / " + str(fragments_requis)
	label_vies.text = "Vies : " + str(max(0, vies))

func _jouer_son(chemin: String) -> void:
	if not ResourceLoader.exists(chemin):
		return
	var lecteur := AudioStreamPlayer.new()
	lecteur.stream = load(chemin)
	add_child(lecteur)
	lecteur.play()
	lecteur.finished.connect(lecteur.queue_free)
