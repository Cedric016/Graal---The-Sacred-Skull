class_name Interactif
extends Area2D
## Objet avec lequel le joueur interagit en appuyant sur E.
## Le signal « active » permet de brancher n'importe quelle action
## (la borne d'un minijeu, par exemple).

signal active

@export var libelle := "Borne"

## Vrai quand le joueur est à portée (mis à jour par le joueur).
var proche := false


func interagir() -> void:
	active.emit()


func set_proche(valeur: bool) -> void:
	proche = valeur
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-22, -22, 44, 44), Color("F5B700"))
	draw_rect(Rect2(-22, -22, 44, 44), Color("222E76"), false, 3.0)
	_dessiner_texte(libelle, Vector2(0, -34))
	_dessiner_invite()


func _dessiner_texte(texte: String, position_texte: Vector2) -> void:
	draw_string(ThemeDB.fallback_font, position_texte - Vector2(60, 0), texte,
			HORIZONTAL_ALIGNMENT_CENTER, 120, 18, Color("222E76"))


func _dessiner_invite() -> void:
	if proche:
		draw_circle(Vector2(0, -66), 14, Color("222E76"))
		draw_string(ThemeDB.fallback_font, Vector2(-14, -60), "E",
				HORIZONTAL_ALIGNMENT_CENTER, 28, 18, Color.WHITE)
