extends Control
## Menu principal (première scène du jeu).
##
## Fond : main_menu_bg.png (léger zoom lent, braises des braseros, poussière dorée).
## Logo : graal_logo_menu.png (détouré par tools/preparer_logo.py), en haut.
## Choix : « Nouvelle partie » et « Quitter le jeu ».
##   - flèches haut/bas, Z/S (ou W/S) ou la souris pour choisir (son ui_confirm) ;
##   - Entrée, Espace, E ou clic pour valider.
## Musique : music_main_menu.ogg, en boucle, coupée en fondu au lancement de la partie.

const FOND := "res://assets/images/backgrounds/main_menu_bg.png"
const LOGO := "res://assets/images/logos/graal_logo_menu.png"
const MUSIQUE := "res://assets/audio/music/music_main_menu.ogg"
const SON_CHOIX := "res://assets/audio/ui/ui_confirm.wav"
const SCENE_JEU := "res://scenes/foret.tscn"

const OR := Color("f2c45a")
const OR_CLAIR := Color("ffe7a3")
const PIERRE := Color("c9c0b0")
const SOMBRE := Color("120c08")

const CHOIX := ["Nouvelle partie", "Quitter le jeu"]

var selection := 0
var actif := false
var _temps := 0.0

var _fond: TextureRect
var _logo: TextureRect
var _lignes: Array[Control] = []     # une ligne par choix (ornements + texte)
var _textes: Array[Label] = []
var _musique: AudioStreamPlayer
var _son_choix: AudioStreamPlayer
var _noir: ColorRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	RenderingServer.set_default_clear_color(Color.BLACK)
	_construire_fond()
	_construire_logo()
	_construire_choix()
	_construire_pied()
	_noir = ColorRect.new()
	_noir.color = Color.BLACK
	_noir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_noir)
	_noir.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lancer_audio()
	_selectionner(0, false)
	_entree()


# --- Construction ------------------------------------------------------------------------

func _construire_fond() -> void:
	_fond = TextureRect.new()
	_fond.texture = load(FOND)
	_fond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fond.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_fond.size = Vector2(1280, 720)
	_fond.pivot_offset = Vector2(640, 400)      # zoom centré sur le crâne
	_fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fond)

	# Braises au-dessus des deux braseros, poussière dorée dans le rai de lumière
	for x in [212.0, 1068.0]:
		add_child(_braises(Vector2(x, 395)))
	add_child(_poussiere_doree())

	# Assombrit le bas (lisibilité des choix) et les bords
	var bas := _degrade([Color(0, 0, 0, 0), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0.86)], [0.0, 0.55, 1.0], false)
	bas.position = Vector2(0, 430)
	bas.size = Vector2(1280, 290)
	add_child(bas)
	var vignette := _degrade([Color(0, 0, 0, 0), Color(0, 0, 0, 0.6)], [0.55, 1.0], true)
	vignette.size = Vector2(1280, 720)
	add_child(vignette)
	# Halo sombre et doux derrière les choix (ils passent devant l'autel)
	var halo := _degrade([Color(0, 0, 0, 0.78), Color(0, 0, 0, 0.5), Color(0, 0, 0, 0)], [0.0, 0.45, 1.0], true)
	(halo.texture as GradientTexture2D).fill_from = Vector2(0.5, 0.5)
	(halo.texture as GradientTexture2D).fill_to = Vector2(1.0, 0.5)
	halo.position = Vector2(290, 500)
	halo.size = Vector2(700, 210)
	add_child(halo)


func _construire_logo() -> void:
	_logo = TextureRect.new()
	_logo.texture = load(LOGO)
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_logo.size = Vector2(700, 264)
	_logo.position = Vector2((1280 - 700) / 2.0, 18)
	_logo.pivot_offset = _logo.size / 2.0
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)


func _construire_choix() -> void:
	for i in CHOIX.size():
		var ligne := Control.new()
		ligne.size = Vector2(520, 60)
		ligne.position = Vector2((1280 - 520) / 2.0, 540 + i * 70)
		ligne.pivot_offset = ligne.size / 2.0
		ligne.mouse_filter = Control.MOUSE_FILTER_STOP
		ligne.mouse_entered.connect(_survol.bind(i))
		ligne.gui_input.connect(_clic.bind(i))
		add_child(ligne)

		var texte := Label.new()
		texte.text = CHOIX[i]
		texte.theme_type_variation = &"Titre"
		texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		texte.size = ligne.size
		texte.add_theme_font_size_override("font_size", 40)
		texte.add_theme_color_override("font_outline_color", SOMBRE)
		texte.add_theme_constant_override("outline_size", 10)
		texte.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		texte.add_theme_constant_override("shadow_offset_y", 3)
		texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(texte)

		# Ornements dorés de part et d'autre du choix sélectionné
		for cote in [-1, 1]:
			var orn := Label.new()
			orn.name = "Ornement" + ("G" if cote < 0 else "D")
			orn.text = "—  ✦" if cote < 0 else "✦  —"
			orn.theme_type_variation = &"Titre"
			orn.add_theme_font_size_override("font_size", 28)
			orn.add_theme_color_override("font_color", OR)
			orn.add_theme_color_override("font_outline_color", SOMBRE)
			orn.add_theme_constant_override("outline_size", 8)
			orn.size = Vector2(90, 60)
			orn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			orn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if cote < 0 else HORIZONTAL_ALIGNMENT_LEFT
			orn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ligne.add_child(orn)
		_lignes.append(ligne)
		_textes.append(texte)


func _construire_pied() -> void:
	var aide := Label.new()
	aide.text = "↑ ↓  choisir        Entrée  valider"
	aide.add_theme_font_size_override("font_size", 20)
	aide.add_theme_color_override("font_color", Color(PIERRE, 0.75))
	aide.add_theme_color_override("font_outline_color", SOMBRE)
	aide.add_theme_constant_override("outline_size", 5)
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aide.size = Vector2(1280, 30)
	aide.position = Vector2(0, 682)
	aide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(aide)


# --- Animation ------------------------------------------------------------------------------

func _entree() -> void:
	_logo.modulate.a = 0.0
	_logo.scale = Vector2(0.94, 0.94)
	for l in _lignes:
		l.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_noir, "modulate:a", 0.0, 1.2)
	t.parallel().tween_property(_logo, "modulate:a", 1.0, 1.4).set_delay(0.4)
	t.parallel().tween_property(_logo, "scale", Vector2.ONE, 1.6).set_delay(0.4) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	for i in _lignes.size():
		t.parallel().tween_property(_lignes[i], "modulate:a", 1.0, 0.6).set_delay(1.3 + i * 0.15)
	await t.finished
	actif = true


func _process(delta: float) -> void:
	_temps += delta
	# Le fond respire très lentement, le logo flotte, la lueur du logo pulse
	_fond.scale = Vector2.ONE * (1.03 + 0.03 * sin(_temps * 0.15))
	_logo.position.y = 18 + sin(_temps * 1.1) * 4.0
	if actif or _logo.modulate.a >= 1.0:
		var lueur := 1.0 + 0.08 * (0.5 + 0.5 * sin(_temps * 2.0))
		_logo.self_modulate = Color(lueur, lueur, lueur * 0.95)
	# Ornements du choix courant : léger va-et-vient
	var ligne := _lignes[selection]
	var ecart := 4.0 * sin(_temps * 4.0)
	ligne.get_node("OrnementG").position.x = _ornement_x(selection, -1) - ecart
	ligne.get_node("OrnementD").position.x = _ornement_x(selection, 1) + ecart


## Position des ornements : collés au texte, quelle que soit sa longueur.
func _ornement_x(i: int, cote: int) -> float:
	var texte := _textes[i]
	var largeur := texte.get_theme_font("font").get_string_size(texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var centre := texte.size.x / 2.0
	return centre - largeur / 2.0 - 100.0 if cote < 0 else centre + largeur / 2.0 + 10.0


func _selectionner(i: int, avec_son := true) -> void:
	i = posmod(i, CHOIX.size())
	if avec_son and i != selection:
		_jouer_choix(1.0)
	selection = i
	for k in _lignes.size():
		var choisi := k == selection
		var ligne := _lignes[k]
		_textes[k].add_theme_color_override("font_color", OR_CLAIR if choisi else PIERRE)
		ligne.get_node("OrnementG").visible = choisi
		ligne.get_node("OrnementD").visible = choisi
		var t := create_tween()
		t.tween_property(ligne, "scale", Vector2.ONE * (1.1 if choisi else 0.92), 0.14) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_textes[k].self_modulate.a = 1.0 if choisi else 0.75


# --- Entrées -----------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not actif:
		return
	if event.is_action_pressed("haut") or event.is_action_pressed("ui_up"):
		_selectionner(selection - 1)
	elif event.is_action_pressed("bas") or event.is_action_pressed("ui_down"):
		_selectionner(selection + 1)
	elif event.is_action_pressed("interagir") or event.is_action_pressed("ui_accept"):
		_valider()
	else:
		return
	get_viewport().set_input_as_handled()


func _survol(i: int) -> void:
	if actif:
		_selectionner(i)


func _clic(event: InputEvent, i: int) -> void:
	if actif and event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_selectionner(i)
		_valider()


func _valider() -> void:
	actif = false
	_jouer_choix(0.75)      # même son, plus grave : le choix est validé
	var ligne := _lignes[selection]
	var t := create_tween()
	t.tween_property(ligne, "scale", Vector2.ONE * 1.22, 0.1)
	t.tween_property(ligne, "scale", Vector2.ONE * 1.1, 0.15)
	_textes[selection].add_theme_color_override("font_color", Color.WHITE)
	create_tween().tween_property(_musique, "volume_db", -60.0, 1.0).set_ease(Tween.EASE_IN)
	if selection == 0:
		await get_tree().create_timer(0.35).timeout
		GameState.reinitialiser()
		Transition.aller_vers(SCENE_JEU, 0.8)
	else:
		var f := create_tween()
		f.tween_property(_noir, "modulate:a", 1.0, 0.8)
		await f.finished
		get_tree().quit()


# --- Sons ------------------------------------------------------------------------------------

func _lancer_audio() -> void:
	_son_choix = AudioStreamPlayer.new()
	_son_choix.stream = load(SON_CHOIX)
	_son_choix.volume_db = -4.0
	add_child(_son_choix)
	_musique = AudioStreamPlayer.new()
	var flux: AudioStream = load(MUSIQUE)
	if flux is AudioStreamOggVorbis:
		(flux as AudioStreamOggVorbis).loop = true
	_musique.stream = flux
	_musique.volume_db = -40.0
	add_child(_musique)
	_musique.play()
	create_tween().tween_property(_musique, "volume_db", -6.0, 2.0)


func _jouer_choix(hauteur: float) -> void:
	_son_choix.pitch_scale = hauteur
	_son_choix.play()


# --- Effets ----------------------------------------------------------------------------------

func _braises(pos: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = pos
	p.amount = 14
	p.lifetime = 2.2
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(22, 4)
	p.direction = Vector2(0, -1)
	p.spread = 18.0
	p.gravity = Vector2(0, -12)
	p.initial_velocity_min = 25.0
	p.initial_velocity_max = 55.0
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	var c := Gradient.new()
	c.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
	c.add_point(0.5, Color(1.0, 0.45, 0.1, 0.8))
	c.set_color(c.get_point_count() - 1, Color(0.6, 0.15, 0.05, 0.0))
	p.color_ramp = c
	return p


func _poussiere_doree() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = Vector2(640, 330)
	p.amount = 40
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(170, 190)
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = Vector2(0, -3)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 10.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	var c := Gradient.new()
	c.set_color(0, Color(1.0, 0.86, 0.45, 0.0))
	c.add_point(0.5, Color(1.0, 0.86, 0.45, 0.7))
	c.set_color(c.get_point_count() - 1, Color(1.0, 0.86, 0.45, 0.0))
	p.color_ramp = c
	return p


func _degrade(couleurs: Array, positions: Array, radial: bool) -> TextureRect:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(positions)
	g.colors = PackedColorArray(couleurs)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 128
	tex.height = 128
	if radial:
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.45)
		tex.fill_to = Vector2(1.1, 1.1)
	else:
		tex.fill_from = Vector2(0, 0)
		tex.fill_to = Vector2(0, 1)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
