extends Interactif
## La relique sacrée (le crâne couronné), dans la salle de la relique.
## E : Mark prend le crâne, la malédiction se révèle, et le jeu se termine (crédits).

const SCENE_CREDITS := "res://scenes/credits.tscn"

@export var dialogue_fin := "fin_malediction"


func interagir() -> void:
	if GameState.a_drapeau("fin_jeu"):
		return
	GameState.ajouter_objet("Crâne sacré")
	if has_node("Sprite"):
		get_node("Sprite").visible = false
	await Dialogue.jouer(dialogue_fin)
	GameState.poser_drapeau("fin_jeu")
	GameState.terminer_partie()     # histoire finie : la sauvegarde est effacée
	GameState.fin_de_partie = true  # Mark ne bouge plus, pas de menu pause (remis à zéro par les crédits)
	_ecran_de_fin()


## L'écran vire au violet (couleur de la salle, GDD) puis affiche la fin, avant les crédits.
func _ecran_de_fin() -> void:
	var couche := CanvasLayer.new()
	couche.layer = 30
	add_child(couche)
	var fond := ColorRect.new()
	fond.color = Color(0.18, 0.10, 0.24, 0.0)
	couche.add_child(fond)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var texte := Label.new()
	texte.text = "La malédiction du crâne s'est réveillée…\n\nFIN"
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texte.add_theme_font_override("font", Polices.GOTHIQUE)
	texte.add_theme_font_size_override("font_size", 56)
	texte.add_theme_color_override("font_color", Color("F3EFE6"))
	texte.modulate.a = 0.0
	couche.add_child(texte)
	texte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var tween := create_tween()
	tween.tween_property(fond, "color:a", 0.94, 2.0)
	tween.tween_property(texte, "modulate:a", 1.0, 1.5)
	tween.tween_callback(Musique.arreter.bind(2.5))
	tween.tween_interval(2.5)
	tween.tween_callback(Transition.aller_vers.bind(SCENE_CREDITS, 0.6))
