extends Control
## Crédits de fin, lancés par relique.gd après l'écran « FIN » (F6 pour les voir seuls).
##
## Le texte défile pendant DUREE secondes sur la musique ending_generic.ogg, s'arrête
## sur les remerciements, puis le jeu revient au menu principal.
## Échap, Entrée, Espace ou E, deux fois : passer les crédits.
##
## Pour modifier le texte : _construire_texte(). La vitesse s'adapte à sa longueur.

const MUSIQUE := "res://assets/audio/music/ending_generic.ogg"
const FOND := "res://assets/images/backgrounds/main_menu_bg.png"
const LOGO := "res://assets/images/logos/graal_logo_menu.png"
const PORTRAITS := "res://assets/images/ui/dialogue/jeu/portrait_%s.png"
const SCENE_MENU := "res://scenes/menu_principal.tscn"

## Durée totale, du début au retour vers le menu (secondes).
const DUREE := 40.0
const OUVERTURE := 1.5        # le fond apparaît
const PAUSE_FINALE := 4.5     # remerciements immobiles au centre
const FERMETURE := 2.0        # image et musique s'éteignent

const EQUIPE := [
	["Direction et narration", "ANDRIAMAMONJY Kaliana Maria"],
	["Programmation", "HARISON Fetra Landry"],
	["Minijeux et game feel", "RANDRIAMBOLOLONA Riana Miangaly"],
	["Graphisme, interface et son", "RAFENOMANANA Mamitiana Cédric"],
]
const PERSONNAGES := [["mark", "Mark"], ["homme", "L'homme mystérieux"], ["gardien", "Le gardien"]]
const EPREUVES := [
	["Le réservoir", "Couvrir les bombes avant la fin de la mèche"],
	["L'armurerie", "Survivre aux salves d'arbalètes"],
	["Le laboratoire", "Reconstituer la clé brisée"],
]

const OR := Color("f2c45a")
const CLAIR := Color("f3efe6")
const PIERRE := Color("c9c0b0")
const SOMBRE := Color("120c08")

var _fond: TextureRect
var _colonne: VBoxContainer
var _final: Control
var _aide: Label
var _noir: ColorRect
var _temps := 0.0
var _termine := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	RenderingServer.set_default_clear_color(Color.BLACK)
	GameState.reinitialiser()     # l'histoire est finie : le menu repart de zéro
	_construire_fond()
	_construire_texte()
	_construire_premier_plan()
	Musique.jouer(MUSIQUE)
	_derouler()


# --- Déroulement ----------------------------------------------------------------------------

func _derouler() -> void:
	_colonne.position.y = 720.0
	create_tween().tween_property(_noir, "modulate:a", 0.0, OUVERTURE)
	await get_tree().process_frame     # la colonne calcule sa hauteur
	await get_tree().process_frame
	# le défilement s'arrête quand le bloc final est au centre de l'écran
	var arrivee := 360.0 - _final.position.y - _final.size.y / 2.0
	var defile := create_tween()
	defile.tween_property(_colonne, "position:y", arrivee, DUREE - PAUSE_FINALE - FERMETURE)
	defile.tween_interval(PAUSE_FINALE)
	defile.tween_callback(_terminer)


func _process(delta: float) -> void:
	_temps += delta
	_fond.scale = Vector2.ONE * (1.04 + 0.03 * sin(_temps * 0.15))


## Fondu de l'image et de la musique, puis menu principal.
func _terminer(duree := FERMETURE) -> void:
	if _termine:
		return
	_termine = true
	Musique.arreter(duree)
	var t := create_tween()
	t.tween_property(_noir, "modulate:a", 1.0, duree)
	await t.finished
	Transition.aller_vers(SCENE_MENU, 0.3)


func _input(event: InputEvent) -> void:
	if _termine or Transition.occupe or event.is_echo():
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("interagir"):
		get_viewport().set_input_as_handled()
		# deux appuis : on ne passe pas les crédits sans le vouloir
		if _aide.modulate.a > 0.1:
			_terminer(0.8)
			return
		var t := _aide.create_tween()
		t.tween_property(_aide, "modulate:a", 1.0, 0.2)
		t.tween_interval(2.5)
		t.tween_property(_aide, "modulate:a", 0.0, 0.5)


# --- Texte ------------------------------------------------------------------------------------

func _construire_texte() -> void:
	_colonne = VBoxContainer.new()
	_colonne.size.x = 1280
	_colonne.add_theme_constant_override("separation", 6)
	_colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_colonne)

	_texte("« Trois clés, trois épreuves, un seul vœu.\nLe crâne, lui, n'oublie jamais celui qui l'a réveillé. »", 30, PIERRE)
	_espace(50)
	_image(LOGO, Vector2(640, 241))
	_espace(40)
	_texte("Un jeu imaginé et réalisé par", 26, PIERRE)
	_titre("L'équipe Peanut", 60, OR)
	_ornement()

	for membre in EQUIPE:
		_texte(membre[0], 27, OR)
		_titre(membre[1], 36, CLAIR)
		_espace(30)
	_ornement()

	_titre("Personnages", 42, OR)
	_espace(10)
	var rangee := HBoxContainer.new()
	rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	rangee.add_theme_constant_override("separation", 40)
	_colonne.add_child(rangee)
	for p in PERSONNAGES:
		var fiche := VBoxContainer.new()
		fiche.custom_minimum_size.x = 260
		rangee.add_child(fiche)
		_image(PORTRAITS % p[0], Vector2(120, 167), fiche)
		_texte(p[1], 28, CLAIR, fiche)
	_ornement()

	_titre("Les épreuves du donjon", 42, OR)
	_espace(10)
	for e in EPREUVES:
		_titre(e[0], 30, CLAIR)
		_texte(e[1], 25, PIERRE)
		_espace(12)
	_ornement()

	_titre("Outils et polices", 42, OR)
	_espace(10)
	_texte("Réalisé avec Godot Engine", 28, CLAIR)
	_texte("MedievalSharp, de wmk69", 25, PIERRE)
	_texte("Cormorant Garamond, de Christian Thalmann", 25, PIERRE)
	_texte("UnifrakturCook, de j. 'mach' wust", 25, PIERRE)
	_ornement()

	_titre("Remerciements", 42, OR)
	_espace(10)
	_texte("À nos enseignants, pour leurs conseils,\nà nos proches, pour leur patience,\net à toi, qui as guidé Mark jusqu'au crâne sacré.", 28, CLAIR)
	_espace(330)     # le bloc final se retrouve seul à l'écran

	var bloc := VBoxContainer.new()
	bloc.add_theme_constant_override("separation", 12)
	_colonne.add_child(bloc)
	_final = bloc
	_image("res://assets/images/sprites/relics/the_sacred_relic.png", Vector2(138, 169), bloc)
	var merci := _texte("Merci d'avoir joué", 68, OR, bloc)
	merci.add_theme_font_override("font", Polices.GOTHIQUE)
	_texte("La malédiction ne fait que commencer…", 28, PIERRE, bloc)
	_texte("Équipe Peanut  ·  2026", 22, Color(PIERRE, 0.8), bloc)


func _texte(contenu: String, taille: int, couleur: Color, parent: Node = _colonne) -> Label:
	var l := Label.new()
	l.text = contenu
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.add_theme_color_override("font_outline_color", SOMBRE)
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _titre(contenu: String, taille: int, couleur: Color) -> void:
	_texte(contenu, taille, couleur).theme_type_variation = &"Titre"


func _ornement() -> void:
	_espace(18)
	_titre("—————  ✦  —————", 22, Color(OR, 0.7))
	_espace(18)


func _espace(hauteur: float) -> void:
	var e := Control.new()
	e.custom_minimum_size.y = hauteur
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_colonne.add_child(e)


func _image(chemin: String, taille: Vector2, parent: Node = _colonne) -> void:
	var i := TextureRect.new()
	i.texture = load(chemin)
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.custom_minimum_size = taille
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(i)


# --- Décor -------------------------------------------------------------------------------------

func _construire_fond() -> void:
	_fond = TextureRect.new()
	_fond.texture = load(FOND)
	_fond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fond.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_fond.size = Vector2(1280, 720)
	_fond.pivot_offset = Vector2(640, 400)
	_fond.modulate = Color(0.24, 0.17, 0.32)     # sombre et violet : la malédiction
	_fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fond)
	add_child(_braises())


func _construire_premier_plan() -> void:
	# Le texte apparaît et disparaît doucement en haut et en bas de l'écran
	add_child(_bord(0.0, true))
	add_child(_bord(590.0, false))
	_noir = ColorRect.new()
	_noir.color = Color.BLACK
	_noir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_noir)
	_noir.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_aide = _texte("Appuie encore pour passer", 20, PIERRE, self)
	_aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_aide.position = Vector2(840, 680)
	_aide.size = Vector2(410, 28)
	_aide.modulate.a = 0.0


func _bord(y: float, haut: bool) -> TextureRect:
	var g := Gradient.new()
	var plein := Color(0.03, 0.02, 0.05, 1.0)
	g.set_color(0, plein if haut else Color(plein, 0.0))
	g.set_color(1, Color(plein, 0.0) if haut else plein)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 8
	tex.height = 130
	tex.fill_to = Vector2(0, 1)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.position = Vector2(0, y)
	r.size = Vector2(1280, 130)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _braises() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = Vector2(640, 730)
	p.amount = 45
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(640, 5)
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.gravity = Vector2(0, -4)
	p.initial_velocity_min = 30.0
	p.initial_velocity_max = 70.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	var c := Gradient.new()
	c.set_color(0, Color(1.0, 0.8, 0.4, 0.8))
	c.add_point(0.5, Color(0.9, 0.45, 0.3, 0.5))
	c.set_color(c.get_point_count() - 1, Color(0.5, 0.2, 0.7, 0.0))
	p.color_ramp = c
	return p
