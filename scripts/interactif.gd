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
## Dans une salle obscure, le nom est dessiné par ce nœud, au-dessus de l'obscurité
## (voir obscurite.gd) ; sinon (null) il est dessiné ici.
var etiquette_externe: CanvasItem = null


func interagir() -> void:
	active.emit()


func set_proche(valeur: bool) -> void:
	proche = valeur
	queue_redraw()
	if etiquette_externe:
		etiquette_externe.queue_redraw()


func _draw() -> void:
	# Avec un enfant « Sprite », on ne dessine pas le carré provisoire.
	if not has_node("Sprite"):
		draw_rect(Rect2(-22, -22, 44, 44), Color("F5B700"))
		draw_rect(Rect2(-22, -22, 44, 44), Color("222E76"), false, 3.0)
	if etiquette_externe == null:
		dessiner_textes(self)


## Nom et invite « E », dessinés sur ci (l'objet lui-même, ou son étiquette externe).
func dessiner_textes(ci: CanvasItem) -> void:
	_dessiner_texte(libelle, Vector2(0, -hauteur_texte), ci)
	_dessiner_invite(ci)


func _dessiner_texte(texte: String, position_texte: Vector2, ci: CanvasItem = null) -> void:
	if ci == null:
		ci = self
	# Largeur calculée d'après le texte : les noms longs ne sont plus coupés.
	var police := Polices.TITRE
	var largeur := maxf(120.0, police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 8.0)
	# contour sombre pour rester lisible sur tous les décors
	ci.draw_string_outline(police, position_texte - Vector2(largeur / 2.0, 0), texte,
			HORIZONTAL_ALIGNMENT_CENTER, largeur, 19, 5, Color("14161F"))
	ci.draw_string(police, position_texte - Vector2(largeur / 2.0, 0), texte,
			HORIZONTAL_ALIGNMENT_CENTER, largeur, 19, couleur_texte)


func _dessiner_invite(ci: CanvasItem = null) -> void:
	if ci == null:
		ci = self
	if proche:
		var y := -hauteur_texte - 32
		ci.draw_circle(Vector2(0, y), 14, Color("222E76"))
		ci.draw_string(Polices.TITRE, Vector2(-14, y + 6), "E",
				HORIZONTAL_ALIGNMENT_CENTER, 28, 18, Color.WHITE)
