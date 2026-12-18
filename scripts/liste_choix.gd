class_name ListeChoix
extends Control
## Liste de choix verticale, au style des menus du jeu (menu principal, pause, game over).
##
##   var liste := ListeChoix.new(["Reprendre", "Quitter"])
##   liste.position = Vector2(380, 400)
##   add_child(liste)
##   liste.actif = true
##   var i: int = await liste.choisi
##
## Haut/bas (flèches, Z/S) ou survol de la souris : changer (son ui_confirm).
## Entrée, Espace, E ou clic : valider (même son, plus grave). Le choix courant est doré,
## encadré d'ornements ✦ qui bougent doucement ; les autres sont gris pierre.

signal choisi(index: int)
signal selection_changee(index: int)

const SON_CHOIX := "res://assets/audio/ui/ui_confirm.wav"
const OR := Color("f2c45a")
const OR_CLAIR := Color("ffe7a3")
const PIERRE := Color("c9c0b0")
const SOMBRE := Color("120c08")

## Faux : la liste ignore clavier et souris (pendant une animation d'entrée, par ex.).
var actif := false
var selection := 0

var _choix: Array
var _taille: int
var _ecart: float
var _lignes: Array[Control] = []
var _textes: Array[Label] = []
var _son: AudioStreamPlayer
var _temps := 0.0


func _init(choix: Array, taille_police := 40, ecart := 70.0, largeur := 520.0) -> void:
	_choix = choix
	_taille = taille_police
	_ecart = ecart
	size = Vector2(largeur, ecart * choix.size())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in choix.size():
		var ligne := Control.new()
		ligne.size = Vector2(largeur, ecart - 8.0)
		ligne.position = Vector2(0, i * ecart)
		ligne.pivot_offset = ligne.size / 2.0
		ligne.mouse_entered.connect(func(): if actif: choisir(i))
		ligne.gui_input.connect(_clic.bind(i))
		add_child(ligne)
		var texte := Label.new()
		texte.text = choix[i]
		texte.theme_type_variation = &"Titre"
		texte.size = ligne.size
		texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		texte.add_theme_font_size_override("font_size", taille_police)
		texte.add_theme_color_override("font_outline_color", SOMBRE)
		texte.add_theme_constant_override("outline_size", 10)
		texte.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		texte.add_theme_constant_override("shadow_offset_y", 3)
		texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(texte)
		for cote in [-1, 1]:
			var orn := Label.new()
			orn.name = "OrnementG" if cote < 0 else "OrnementD"
			orn.text = "—  ✦" if cote < 0 else "✦  —"
			orn.theme_type_variation = &"Titre"
			orn.add_theme_font_size_override("font_size", int(taille_police * 0.7))
			orn.add_theme_color_override("font_color", OR)
			orn.add_theme_color_override("font_outline_color", SOMBRE)
			orn.add_theme_constant_override("outline_size", 8)
			orn.size = Vector2(90, ligne.size.y)
			orn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			orn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if cote < 0 else HORIZONTAL_ALIGNMENT_LEFT
			orn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ligne.add_child(orn)
		_lignes.append(ligne)
		_textes.append(texte)
	_son = AudioStreamPlayer.new()
	_son.stream = load(SON_CHOIX)
	_son.volume_db = -4.0
	add_child(_son)


func _ready() -> void:
	choisir(selection, false)


## Sélectionne le choix i (en boucle) ; avec_son : joue ui_confirm s'il change.
func choisir(i: int, avec_son := true) -> void:
	i = posmod(i, _choix.size())
	if avec_son and i != selection:
		_son.pitch_scale = 1.0
		_son.play()
	var change := i != selection
	selection = i
	for k in _lignes.size():
		var oui := k == selection
		_textes[k].add_theme_color_override("font_color", OR_CLAIR if oui else PIERRE)
		_textes[k].self_modulate.a = 1.0 if oui else 0.75
		_lignes[k].get_node("OrnementG").visible = oui
		_lignes[k].get_node("OrnementD").visible = oui
		if is_inside_tree():
			create_tween().tween_property(_lignes[k], "scale", Vector2.ONE * (1.1 if oui else 0.92), 0.14) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			_lignes[k].scale = Vector2.ONE * (1.1 if oui else 0.92)
	if change:
		selection_changee.emit(selection)


## Valide le choix courant : petit rebond, son plus grave, puis signal « choisi ».
func valider() -> void:
	actif = false
	_son.pitch_scale = 0.75
	_son.play()
	var t := create_tween()
	t.tween_property(_lignes[selection], "scale", Vector2.ONE * 1.22, 0.1)
	t.tween_property(_lignes[selection], "scale", Vector2.ONE * 1.1, 0.15)
	_textes[selection].add_theme_color_override("font_color", Color.WHITE)
	await t.finished
	choisi.emit(selection)


## Lignes de la liste (pour les faire apparaître une à une, par ex.).
func lignes() -> Array[Control]:
	return _lignes


func _process(delta: float) -> void:
	_temps += delta
	var texte := _textes[selection]
	var largeur := texte.get_theme_font("font").get_string_size(texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _taille).x
	var ecart := 4.0 * sin(_temps * 4.0)
	var ligne := _lignes[selection]
	ligne.get_node("OrnementG").position.x = texte.size.x / 2.0 - largeur / 2.0 - 100.0 - ecart
	ligne.get_node("OrnementD").position.x = texte.size.x / 2.0 + largeur / 2.0 + 10.0 + ecart


func _input(event: InputEvent) -> void:
	if not actif or not is_visible_in_tree():
		return
	if event.is_action_pressed("haut") or event.is_action_pressed("ui_up"):
		choisir(selection - 1)
	elif event.is_action_pressed("bas") or event.is_action_pressed("ui_down"):
		choisir(selection + 1)
	elif event.is_action_pressed("interagir") or event.is_action_pressed("ui_accept"):
		valider()
	else:
		return
	get_viewport().set_input_as_handled()


func _clic(event: InputEvent, i: int) -> void:
	if actif and event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		choisir(i)
		valider()
