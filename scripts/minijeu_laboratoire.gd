extends Minijeu

@export var fragments_requis: int = 4
@export var rebuts_count: int = 3
@export var vies_depart: int = 3

var fragments_valides: int = 0
var vies: int = 3
var actif: bool = false
var fin_en_cours: bool = false

var racine_ui: Control
var label_consigne: Label
var label_progression: Label
var label_vies: Label
var rect_flash: ColorRect
var slots_cle: Array[ColorRect] = []
var slots_deja_animes: Array[bool] = []

var police_titre: FontFile
var police_texte: FontFile


func _ready() -> void:
	if nom_minijeu == "minijeu":
		nom_minijeu = "laboratoire"
	fragments_valides = 0
	vies = GameState.vies   # les cœurs de Mark, communs à toute l'aventure
	actif = true
	fin_en_cours = false

	if ResourceLoader.exists("res://fonts/MedievalSharp-Regular.ttf"):
		police_titre = load("res://fonts/MedievalSharp-Regular.ttf")
	if ResourceLoader.exists("res://fonts/CormorantGaramond-VariableFont_wght.ttf"):
		police_texte = load("res://fonts/CormorantGaramond-VariableFont_wght.ttf")

	slots_deja_animes.clear()
	for i in range(fragments_requis):
		slots_deja_animes.append(false)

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

	if police_titre != null:
		label_consigne.add_theme_font_override("font", police_titre)
		label_consigne.add_theme_font_size_override("font_size", 24)
	if police_texte != null:
		label_progression.add_theme_font_override("font", police_texte)
		label_progression.add_theme_font_size_override("font_size", 22)
		label_vies.add_theme_font_override("font", police_texte)
		label_vies.add_theme_font_size_override("font_size", 22)


func _creer_slots_cle() -> void:
	slots_cle.clear()
	var slot_largeur := 92.0
	var slot_hauteur := 44.0
	var espacement := 20.0
	var total_largeur: float = float(fragments_requis) * slot_largeur + float(maxi(0, fragments_requis - 1)) * espacement
	var taille_ecran := get_viewport_rect().size
	var start_x: float = (taille_ecran.x - total_largeur) * 0.5
	var pos_y := 160.0

	for i in range(fragments_requis):
		var slot := ColorRect.new()
		slot.color = Color(0.28, 0.30, 0.34, 1.0)
		slot.size = Vector2(slot_largeur, slot_hauteur)
		slot.pivot_offset = slot.size * 0.5
		slot.position = Vector2(start_x + float(i) * (slot_largeur + espacement), pos_y)
		racine_ui.add_child(slot)
		slots_cle.append(slot)


func _creer_fragments() -> void:
	var cartes: Array[Dictionary] = []
	for i in range(fragments_requis):
		cartes.append({"est_bon": true, "texte": "Fragment #" + str(i + 1)})
	for i in range(rebuts_count):
		cartes.append({"est_bon": false, "texte": "Rebut #" + str(i + 1)})
	cartes.shuffle()

	var total := cartes.size()
	var colonnes := 4
	var largeur_carte := 170.0
	var hauteur_carte := 84.0
	var espacement_x := 28.0
	var espacement_y := 28.0
	var taille_ecran := get_viewport_rect().size
	var cols_visibles: int = mini(total, colonnes)
	var grille_largeur: float = float(cols_visibles) * largeur_carte + float(maxi(0, cols_visibles - 1)) * espacement_x
	var start_x: float = (taille_ecran.x - grille_largeur) * 0.5
	var start_y := 290.0

	for i in range(total):
		var info: Dictionary = cartes[i]
		var col: int = i % colonnes
		var ligne: int = i / colonnes

		var btn := Button.new()
		btn.text = str(info["texte"])
		btn.size = Vector2(largeur_carte, hauteur_carte)
		btn.pivot_offset = btn.size * 0.5
		btn.position = Vector2(
			start_x + float(col) * (largeur_carte + espacement_x),
			start_y + float(ligne) * (hauteur_carte + espacement_y)
		)
		if police_texte != null:
			btn.add_theme_font_override("font", police_texte)
			btn.add_theme_font_size_override("font_size", 20)
		btn.pressed.connect(_sur_clic_fragment.bind(btn, bool(info["est_bon"])))
		btn.mouse_entered.connect(_sur_survol_bouton.bind(btn, true))
		btn.mouse_exited.connect(_sur_survol_bouton.bind(btn, false))
		racine_ui.add_child(btn)


func _sur_survol_bouton(btn: Button, entre: bool) -> void:
	if not actif or fin_en_cours or btn.disabled:
		return
	var cible := Vector2(1.05, 1.05) if entre else Vector2.ONE
	var t := create_tween()
	t.tween_property(btn, "scale", cible, 0.08)


func _sur_clic_fragment(btn: Button, est_bon: bool) -> void:
	if not actif or fin_en_cours or btn.disabled:
		return
	btn.disabled = true
	btn.scale = Vector2.ONE

	if est_bon:
		var idx: int = fragments_valides
		fragments_valides += 1
		btn.modulate = Color(0.35, 0.85, 0.45, 1.0)
		_jouer_son("res://assets/audio/pickup.wav")

		if idx < slots_cle.size() and not slots_deja_animes[idx]:
			slots_deja_animes[idx] = true
			slots_cle[idx].pivot_offset = slots_cle[idx].size * 0.5
			slots_cle[idx].color = Color(0.95, 0.78, 0.18, 1.0)
			var t_slot := create_tween()
			t_slot.tween_property(slots_cle[idx], "scale", Vector2(1.18, 1.18), 0.08)
			t_slot.tween_property(slots_cle[idx], "scale", Vector2.ONE, 0.12)

		_mettre_a_jour_hud()
		if fragments_valides >= fragments_requis:
			_finir(true)
	else:
		GameState.perdre_vie()
		vies = GameState.vies
		btn.modulate = Color(0.9, 0.25, 0.25, 1.0)
		_jouer_son("res://assets/audio/player/status/player_death.wav" if vies <= 0 else "res://assets/audio/player/status/player_hurt.wav")
		rect_flash.color = Color(0.9, 0.15, 0.15, 0.45)
		var t_flash := create_tween()
		t_flash.tween_property(rect_flash, "color:a", 0.0, 0.28)
		_secouer_ecran()
		_mettre_a_jour_hud()
		if vies <= 0:
			# Plus de cœur : GameState ramène au début de l'aventure.
			actif = false
			return


func _mettre_a_jour_hud() -> void:
	label_progression.text = "Clé : " + str(fragments_valides) + " / " + str(fragments_requis)
	label_vies.text = "Cœurs : " + str(maxi(0, vies)) + " / " + str(GameState.VIES_MAX)


func _secouer_ecran() -> void:
	var pos_init := racine_ui.position
	var t := create_tween()
	t.tween_property(racine_ui, "position", pos_init + Vector2(8, -5), 0.04)
	t.tween_property(racine_ui, "position", pos_init + Vector2(-8, 5), 0.04)
	t.tween_property(racine_ui, "position", pos_init, 0.04)


func _jouer_son(chemin: String) -> void:
	if not ResourceLoader.exists(chemin):
		return
	var flux := load(chemin)
	if flux is AudioStream:
		var lecteur := AudioStreamPlayer.new()
		lecteur.stream = flux
		add_child(lecteur)
		lecteur.finished.connect(lecteur.queue_free)
		lecteur.play()


func _finir(reussi: bool) -> void:
	if not actif or fin_en_cours:
		return
	actif = false
	fin_en_cours = true

	for enfant in racine_ui.get_children():
		if enfant is Button:
			(enfant as Button).disabled = true

	if reussi:
		_jouer_son("res://assets/audio/ui_victory.wav")
		rect_flash.color = Color(0.35, 0.8, 0.25, 0.35)
		var t_ok := create_tween()
		t_ok.tween_property(rect_flash, "color:a", 0.0, 0.45)
	else:
		_jouer_son("res://assets/audio/ui_game_over.wav")
		rect_flash.color = Color(1.0, 0.4, 0.1, 0.6)
		var t_ko := create_tween()
		t_ko.tween_property(rect_flash, "color:a", 0.0, 0.45)

	var vies_restantes: int = maxi(0, vies)
	var score: int = fragments_valides * 100 + vies_restantes * 50

	await get_tree().create_timer(0.55).timeout
	terminer(reussi, score)
