class_name EcranGameOver
extends CanvasLayer
## Écran de game over, affiché par GameState quand Mark perd son dernier cœur.
##
##   var choix := await EcranGameOver.afficher(get_tree(), "Mark s'effondre…")
##   # choix : RECOMMENCER ou MENU
##
## Le jeu se fige derrière (pause), passe en noir et blanc puis s'assombrit ;
## le crâne couronné apparaît au-dessus du titre « Game Over » ; son ui_game_over.wav.
## Choix au clavier (haut/bas, son ui_confirm) ou à la souris, comme le menu principal.

signal choisi(choix: int)

enum { RECOMMENCER, MENU }

const SON_GAME_OVER := "res://assets/audio/ui/ui_game_over.wav"
const SON_CHOIX := "res://assets/audio/ui/ui_confirm.wav"
const CRANE := "res://assets/images/sprites/relics/the_sacred_relic.png"
const CHOIX := ["Recommencer", "Menu principal"]

const ROUGE := Color("c0392b")
const OR := Color("f2c45a")
const OR_CLAIR := Color("ffe7a3")
const PIERRE := Color("c9c0b0")
const SOMBRE := Color("0d0806")

## Assombrit et désature le jeu figé derrière l'écran.
const SHADER_ECRAN := """
shader_type canvas_item;
uniform sampler2D ecran : hint_screen_texture, filter_linear_mipmap;
uniform float force : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec3 c = texture(ecran, SCREEN_UV).rgb;
	float gris = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 teinte = mix(c, vec3(gris) * vec3(1.0, 0.82, 0.8), force);
	COLOR = vec4(teinte * (1.0 - 0.84 * force), 1.0);
}
"""

var selection := 0
var actif := false
var _temps := 0.0
var _voile: ColorRect
var _crane: TextureRect
var _titre: Label
var _sous_titre: Label
var _lignes: Array[Control] = []
var _textes: Array[Label] = []
var _son_choix: AudioStreamPlayer


## Affiche l'écran et attend le choix du joueur.
static func afficher(arbre: SceneTree, texte: String) -> int:
	var ecran := EcranGameOver.new()
	ecran._texte = texte
	arbre.root.add_child(ecran)
	return await ecran.choisi


var _texte := ""


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true      # le jeu se fige (et la musique du minijeu se tait)
	var musique := get_node_or_null("/root/Musique")   # autoload (pas encore connu à la compilation de GameState)
	if musique:
		musique.arreter(0.6)
	_construire()
	_entree()


# --- Construction ----------------------------------------------------------------------------

func _construire() -> void:
	_voile = ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SHADER_ECRAN
	_voile.material = mat
	_voile.mouse_filter = Control.MOUSE_FILTER_STOP     # bloque les clics vers le jeu
	add_child(_voile)
	_voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Vignette rouge sombre sur les bords
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.35, 1.0])
	g.colors = PackedColorArray([Color(0.25, 0, 0, 0), Color(0.22, 0.0, 0.0, 0.75)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.45)
	tex.fill_to = Vector2(1.05, 1.05)
	var vignette := TextureRect.new()
	vignette.texture = tex
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.size = Vector2(1280, 720)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.name = "Vignette"
	add_child(vignette)

	add_child(_cendres())

	_crane = TextureRect.new()
	_crane.texture = load(CRANE)
	_crane.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_crane.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crane.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crane.size = Vector2(138, 169)
	_crane.position = Vector2(640 - 69, 70)
	_crane.pivot_offset = _crane.size / 2.0
	_crane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crane)

	_titre = Label.new()
	_titre.text = "Game Over"
	_titre.add_theme_font_override("font", Polices.GOTHIQUE)
	_titre.add_theme_font_size_override("font_size", 120)
	_titre.add_theme_color_override("font_color", ROUGE)
	_titre.add_theme_color_override("font_outline_color", SOMBRE)
	_titre.add_theme_constant_override("outline_size", 16)
	_titre.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_titre.add_theme_constant_override("shadow_offset_y", 6)
	_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titre.size = Vector2(1280, 150)
	_titre.position = Vector2(0, 240)
	_titre.pivot_offset = Vector2(640, 75)
	_titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_titre)

	_sous_titre = Label.new()
	_sous_titre.text = _texte
	_sous_titre.add_theme_font_override("font", Polices.TEXTE)
	_sous_titre.add_theme_font_size_override("font_size", 28)
	_sous_titre.add_theme_color_override("font_color", PIERRE)
	_sous_titre.add_theme_color_override("font_outline_color", SOMBRE)
	_sous_titre.add_theme_constant_override("outline_size", 6)
	_sous_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sous_titre.size = Vector2(1280, 40)
	_sous_titre.position = Vector2(0, 400)
	_sous_titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sous_titre)

	# Fine ligne dorée sous la phrase
	var liseré := ColorRect.new()
	liseré.color = Color(OR, 0.55)
	liseré.size = Vector2(360, 2)
	liseré.position = Vector2(460, 452)
	liseré.mouse_filter = Control.MOUSE_FILTER_IGNORE
	liseré.name = "Trait"
	add_child(liseré)

	for i in CHOIX.size():
		var ligne := Control.new()
		ligne.size = Vector2(520, 56)
		ligne.position = Vector2(380, 495 + i * 64)
		ligne.pivot_offset = ligne.size / 2.0
		ligne.mouse_entered.connect(func(): if actif: _selectionner(i))
		ligne.gui_input.connect(_clic.bind(i))
		add_child(ligne)
		var texte := Label.new()
		texte.text = CHOIX[i]
		texte.theme_type_variation = &"Titre"
		texte.size = ligne.size
		texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		texte.add_theme_font_size_override("font_size", 36)
		texte.add_theme_color_override("font_outline_color", SOMBRE)
		texte.add_theme_constant_override("outline_size", 10)
		texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(texte)
		for cote in [-1, 1]:
			var orn := Label.new()
			orn.name = "OrnementG" if cote < 0 else "OrnementD"
			orn.text = "—  ✦" if cote < 0 else "✦  —"
			orn.theme_type_variation = &"Titre"
			orn.add_theme_font_size_override("font_size", 26)
			orn.add_theme_color_override("font_color", OR)
			orn.add_theme_color_override("font_outline_color", SOMBRE)
			orn.add_theme_constant_override("outline_size", 8)
			orn.size = Vector2(90, 56)
			orn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			orn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if cote < 0 else HORIZONTAL_ALIGNMENT_LEFT
			orn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ligne.add_child(orn)
		_lignes.append(ligne)
		_textes.append(texte)

	var aide := Label.new()
	aide.text = "↑ ↓  choisir        Entrée  valider"
	aide.add_theme_font_size_override("font_size", 20)
	aide.add_theme_color_override("font_color", Color(PIERRE, 0.6))
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aide.size = Vector2(1280, 30)
	aide.position = Vector2(0, 680)
	aide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aide.name = "Aide"
	add_child(aide)

	_son_choix = AudioStreamPlayer.new()
	_son_choix.stream = load(SON_CHOIX)
	_son_choix.volume_db = -4.0
	add_child(_son_choix)
	_selectionner(0, false)


# --- Animation -----------------------------------------------------------------------------------

func _entree() -> void:
	var mat := _voile.material as ShaderMaterial
	for n in [_crane, _titre, _sous_titre, get_node("Trait"), get_node("Aide"), get_node("Vignette")]:
		n.modulate.a = 0.0
	for l in _lignes:
		l.modulate.a = 0.0
	_titre.scale = Vector2(1.25, 1.25)
	_crane.position.y -= 30

	var son := AudioStreamPlayer.new()
	son.stream = load(SON_GAME_OVER)
	add_child(son)
	son.play()

	var t := create_tween().set_parallel()
	t.tween_method(func(v: float): mat.set_shader_parameter("force", v), 0.0, 1.0, 1.4)
	t.tween_property(get_node("Vignette"), "modulate:a", 1.0, 1.4)
	# le titre tombe lourdement, puis le crâne apparaît
	t.tween_property(_titre, "modulate:a", 1.0, 0.5).set_delay(0.3)
	t.tween_property(_titre, "scale", Vector2.ONE, 0.6).set_delay(0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	t.tween_property(_crane, "modulate:a", 0.9, 1.0).set_delay(0.8)
	t.tween_property(_crane, "position:y", _crane.position.y + 30, 1.2).set_delay(0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(_sous_titre, "modulate:a", 1.0, 0.8).set_delay(1.3)
	t.tween_property(get_node("Trait"), "modulate:a", 1.0, 0.8).set_delay(1.4)
	for i in _lignes.size():
		t.tween_property(_lignes[i], "modulate:a", 1.0, 0.5).set_delay(1.9 + i * 0.15)
	t.tween_property(get_node("Aide"), "modulate:a", 1.0, 0.5).set_delay(2.3)
	await t.finished
	actif = true


func _process(delta: float) -> void:
	_temps += delta
	if actif:
		_crane.position.y = 70 + sin(_temps * 1.3) * 4.0
		var lueur := 0.75 + 0.15 * sin(_temps * 2.0)
		_crane.modulate = Color(1.0, 0.75, 0.7, lueur)
	var ligne := _lignes[selection]
	var ecart := 4.0 * sin(_temps * 4.0)
	ligne.get_node("OrnementG").position.x = _ornement_x(-1) - ecart
	ligne.get_node("OrnementD").position.x = _ornement_x(1) + ecart


func _ornement_x(cote: int) -> float:
	var texte := _textes[selection]
	var largeur := texte.get_theme_font("font").get_string_size(texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	return texte.size.x / 2.0 - largeur / 2.0 - 100.0 if cote < 0 else texte.size.x / 2.0 + largeur / 2.0 + 10.0


func _selectionner(i: int, avec_son := true) -> void:
	i = posmod(i, CHOIX.size())
	if avec_son and i != selection:
		_son_choix.pitch_scale = 1.0
		_son_choix.play()
	selection = i
	for k in _lignes.size():
		var choisi := k == selection
		_textes[k].add_theme_color_override("font_color", OR_CLAIR if choisi else PIERRE)
		_textes[k].self_modulate.a = 1.0 if choisi else 0.75
		_lignes[k].get_node("OrnementG").visible = choisi
		_lignes[k].get_node("OrnementD").visible = choisi
		create_tween().tween_property(_lignes[k], "scale", Vector2.ONE * (1.1 if choisi else 0.92), 0.14) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Entrées ---------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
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


func _clic(event: InputEvent, i: int) -> void:
	if actif and event is InputEventMouseButton and event.pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_selectionner(i)
		_valider()


func _valider() -> void:
	actif = false
	_son_choix.pitch_scale = 0.75
	_son_choix.play()
	var ligne := _lignes[selection]
	var t := create_tween()
	t.tween_property(ligne, "scale", Vector2.ONE * 1.22, 0.1)
	t.tween_property(ligne, "scale", Vector2.ONE * 1.1, 0.15)
	_textes[selection].add_theme_color_override("font_color", Color.WHITE)
	await t.finished
	get_tree().paused = false
	choisi.emit(selection)


# --- Effets ------------------------------------------------------------------------------------------

## Cendres qui tombent lentement.
func _cendres() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = Vector2(640, -20)
	p.amount = 50
	p.lifetime = 7.0
	p.preprocess = 4.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(680, 10)
	p.direction = Vector2(0.2, 1)
	p.spread = 15.0
	p.gravity = Vector2(4, 14)
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 30.0
	p.angular_velocity_min = -60.0
	p.angular_velocity_max = 60.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.5
	var c := Gradient.new()
	c.set_color(0, Color(0.55, 0.5, 0.48, 0.0))
	c.add_point(0.15, Color(0.55, 0.5, 0.48, 0.6))
	c.set_color(c.get_point_count() - 1, Color(0.35, 0.3, 0.3, 0.0))
	p.color_ramp = c
	return p
