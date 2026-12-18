class_name Interactif
extends Area2D
## Objet avec lequel le joueur interagit en appuyant sur E.
## Le signal « active » permet de brancher n'importe quelle action
## (la borne d'un minijeu, par exemple).

signal active

@export var libelle := "Borne"
## Couleur du nom affiché au-dessus (claire sur un décor sombre).
@export var couleur_texte := Color("222E76")
## Hauteur du nom au-dessus de l'objet (à augmenter avec un grand sprite).
@export var hauteur_texte := 34.0

## Vrai quand le joueur est à portée (mis à jour par le joueur).
var proche := false


func interagir() -> void:
	active.emit()


func set_proche(valeur: bool) -> void:
	proche = valeur
	queue_redraw()


func _draw() -> void:
	# Avec un enfant « Sprite », on ne dessine pas le carré provisoire.
	if not has_node("Sprite"):
		draw_rect(Rect2(-22, -22, 44, 44), Color("F5B700"))
		draw_rect(Rect2(-22, -22, 44, 44), Color("222E76"), false, 3.0)
	_dessiner_texte(libelle, Vector2(0, -hauteur_texte))
	_dessiner_invite()


func _dessiner_texte(texte: String, position_texte: Vector2) -> void:
	draw_string(ThemeDB.fallback_font, position_texte - Vector2(60, 0), texte,
			HORIZONTAL_ALIGNMENT_CENTER, 120, 18, couleur_texte)


func _dessiner_invite() -> void:
	if proche:
		var y := -hauteur_texte - 32
		draw_circle(Vector2(0, y), 14, Color("222E76"))
		draw_string(ThemeDB.fallback_font, Vector2(-14, y + 6), "E",
				HORIZONTAL_ALIGNMENT_CENTER, 28, 18, Color.WHITE)
