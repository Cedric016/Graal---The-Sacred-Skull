extends CanvasLayer
## Menu pause (autoload « Pause »). Échap ou P : ouvrir / fermer.
##
## Disponible dans les lieux et les minijeux (pas dans le menu principal, ni pendant
## un fondu ou l'écran de game over). Le jeu se fige (et les musiques de minijeu avec),
## la musique du donjon baisse ; son ui_pause.wav à l'ouverture.
## Choix : Reprendre, Menu principal, Quitter le jeu (ListeChoix : son ui_confirm).

const SON_PAUSE := "res://assets/audio/ui/ui_pause.wav"
const SCENE_MENU := "res://scenes/menu_principal.tscn"
const CHOIX := ["Reprendre", "Menu principal", "Quitter le jeu"]
const TEXTE_SAUVEGARDE := "Ta partie est sauvegardée : tu pourras la continuer."
const TEXTE_EPREUVE := "Partie sauvegardée, mais l'épreuve en cours sera à recommencer."
const TEXTE_DIALOGUE := "Dialogue en cours : tu reprendras à la sauvegarde précédente."

const OR := Color("f2c45a")
const PIERRE := Color("c9c0b0")
const SOMBRE := Color("120c08")

const SHADER_FOND := """
shader_type canvas_item;
uniform sampler2D ecran : hint_screen_texture, filter_linear_mipmap;
uniform float force : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec3 c = textureLod(ecran, SCREEN_UV, 1.5 * force).rgb;
	float gris = dot(c, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(c, vec3(gris), 0.55 * force) * (1.0 - 0.55 * force), 1.0);
}
"""

var ouvert := false
var _racine: Control
var _fond: ColorRect
var _panneau: Control
var _infos: Label
var _avertissement: Label
var _liste: ListeChoix
var _son: AudioStreamPlayer


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_construire()
	_racine.visible = false


## Peut-on mettre le jeu en pause maintenant ?
func _possible() -> bool:
	var scene := get_tree().current_scene
	if scene == null or not (scene is Lieu or scene is Minijeu):
		return false
	if Transition.occupe or GameState.fin_de_partie:
		return false
	return not get_tree().paused


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause") or event.is_echo():
		return
	if ouvert:
		if _liste.actif:
			fermer()
			get_viewport().set_input_as_handled()
	elif _possible():
		ouvrir()
		get_viewport().set_input_as_handled()


func ouvrir() -> void:
	ouvert = true
	get_tree().paused = true
	var musique := get_node_or_null("/root/Musique")
	if musique:
		musique.assourdir(true)
	_son.pitch_scale = 1.0
	_son.play()
	_maj_infos()
	_liste.choisir(0, false)
	_avertissement.text = ""
	_racine.visible = true
	_panneau.modulate.a = 0.0
	_panneau.scale = Vector2(0.92, 0.92)
	var mat := _fond.material as ShaderMaterial
	var t := create_tween().set_parallel()
	t.tween_method(func(v: float): mat.set_shader_parameter("force", v), 0.0, 1.0, 0.25)
	t.tween_property(_panneau, "modulate:a", 1.0, 0.2)
	t.tween_property(_panneau, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await t.finished
	_liste.actif = true


func fermer() -> void:
	_liste.actif = false
	_son.pitch_scale = 0.8
	_son.play()
	var mat := _fond.material as ShaderMaterial
	var t := create_tween().set_parallel()
	t.tween_method(func(v: float): mat.set_shader_parameter("force", v), 1.0, 0.0, 0.18)
	t.tween_property(_panneau, "modulate:a", 0.0, 0.15)
	await t.finished
	_racine.visible = false
	ouvert = false
	get_tree().paused = false
	var musique := get_node_or_null("/root/Musique")
	if musique:
		musique.assourdir(false)


func _valider(i: int) -> void:
	if i > 0:
		GameState.sauvegarder()
	match i:
		0:
			fermer()
		1:
			_racine.visible = false
			ouvert = false
			get_tree().paused = false
			var musique := get_node_or_null("/root/Musique")
			if musique:
				musique.assourdir(false)
				musique.arreter(0.6)
			GameState.reinitialiser()
			Transition.aller_vers(SCENE_MENU, 0.6)
		2:
			get_tree().quit()


## Sous « Menu principal » et « Quitter le jeu » : ce que devient la partie.
func _maj_avertissement(i: int) -> void:
	if i == 0 or not GameState.partie_active:
		_avertissement.text = ""
	elif Dialogue.actif:
		_avertissement.text = TEXTE_DIALOGUE
	elif get_tree().current_scene is Minijeu:
		_avertissement.text = TEXTE_EPREUVE
	else:
		_avertissement.text = TEXTE_SAUVEGARDE


func _maj_infos() -> void:
	var scene := get_tree().current_scene
	var lieu := ""
	if scene is Lieu:
		lieu = (scene as Lieu).titre
	elif scene is Minijeu:
		lieu = "Épreuve de la stèle"
	var texte := lieu + "     ·     Clés sur l'autel : %d / 3" % GameState.cles_posees()
	var portees := GameState.cles_portees().size()
	if portees > 0:
		texte += "     ·     En poche : %d" % portees
	_infos.text = texte


# --- Construction ------------------------------------------------------------------------------

func _construire() -> void:
	_racine = Control.new()
	_racine.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_racine)

	_fond = ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHADER_FOND
	_fond.material = mat
	_fond.mouse_filter = Control.MOUSE_FILTER_STOP     # bloque les clics vers le jeu
	_racine.add_child(_fond)
	_fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panneau = Control.new()
	_panneau.size = Vector2(620, 470)
	_panneau.position = Vector2((1280 - 620) / 2.0, 125)
	_panneau.pivot_offset = _panneau.size / 2.0
	_panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_racine.add_child(_panneau)

	# Plaque de pierre sombre, liseré doré
	var plaque := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.07, 0.06, 0.94)
	style.border_color = Color("b98a3a")
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 18
	plaque.add_theme_stylebox_override("panel", style)
	plaque.size = _panneau.size
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panneau.add_child(plaque)
	var interieur := Panel.new()
	var style2 := StyleBoxFlat.new()
	style2.bg_color = Color(0, 0, 0, 0)
	style2.border_color = Color(0.72, 0.54, 0.23, 0.35)
	style2.set_border_width_all(1)
	style2.set_corner_radius_all(6)
	interieur.add_theme_stylebox_override("panel", style2)
	interieur.position = Vector2(10, 10)
	interieur.size = _panneau.size - Vector2(20, 20)
	interieur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panneau.add_child(interieur)

	var titre := _label("Pause", 64, OR)
	titre.theme_type_variation = &"Titre"
	titre.position = Vector2(0, 22)
	titre.size = Vector2(_panneau.size.x, 80)
	_panneau.add_child(titre)
	_panneau.add_child(_label_orne(Vector2(0, 100)))

	_infos = _label("", 21, PIERRE)
	_infos.position = Vector2(0, 122)
	_infos.size = Vector2(_panneau.size.x, 30)
	_panneau.add_child(_infos)

	var coeurs := CoeursHud.new()
	coeurs.position = Vector2(_panneau.size.x / 2.0 - GameState.VIES_MAX * 19, 160)
	_panneau.add_child(coeurs)

	_liste = ListeChoix.new(CHOIX, 38, 66.0, 520.0)
	_liste.position = Vector2(50, 220)
	_panneau.add_child(_liste)
	_liste.choisi.connect(_valider)
	_liste.selection_changee.connect(_maj_avertissement)

	_avertissement = _label("", 20, Color("d8b878"))
	_avertissement.position = Vector2(0, 422)
	_avertissement.size = Vector2(_panneau.size.x, 28)
	_panneau.add_child(_avertissement)

	var aide := _label("↑ ↓  choisir      Entrée  valider      Échap  reprendre", 19, Color(PIERRE, 0.6))
	aide.position = Vector2(0, 640)
	aide.size = Vector2(1280, 28)
	_racine.add_child(aide)

	_son = AudioStreamPlayer.new()
	_son.stream = load(SON_PAUSE)
	add_child(_son)


func _label(texte: String, taille: int, couleur: Color) -> Label:
	var l := Label.new()
	l.text = texte
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.add_theme_color_override("font_outline_color", SOMBRE)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _label_orne(pos: Vector2) -> Label:
	var l := _label("—————  ✦  —————", 18, Color(OR, 0.7))
	l.theme_type_variation = &"Titre"
	l.position = pos
	l.size = Vector2(_panneau.size.x, 24)
	return l
