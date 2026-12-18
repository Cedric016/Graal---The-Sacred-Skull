class_name AnimationMort
## Mort de Mark, partagée par le donjon (joueur.gd) et les minijeux.
##
##   1. le coup : flash rouge, petit recul ;
##   2. il chancelle ;
##   3. il bascule sur le côté en pivotant sur ses pieds ;
##   4. il touche le sol : pose « death » (Mark allongé), rebond et poussière ;
##   5. il s'assombrit doucement.
##
## Le sprite doit utiliser joueur_frames.tres : toutes les cases ont leur ligne de sol
## 56 px sous le centre (pieds debout comme corps allongé).
## Utilisation : await AnimationMort.jouer(sprite)

const SOL := 56.0           # distance centre de la case -> ligne de sol (pixels de texture)
const DUREE := 1.25         # durée totale (secondes), pour caler la suite


static func jouer(sprite: AnimatedSprite2D) -> void:
	var hote: Node = sprite.get_parent()
	# Pivot sur les pieds : on déplace l'origine du sprite sur sa ligne de sol,
	# sans que rien ne bouge à l'écran.
	var decalage := SOL - (-sprite.offset.y)          # 56 si les pieds étaient au centre, 0 s'ils y sont déjà
	sprite.offset.y -= decalage
	sprite.position.y += decalage * sprite.scale.y
	var base_pos := sprite.position
	var base_echelle := sprite.scale
	var cote := -1.0 if sprite.animation.ends_with("left") else 1.0   # tombe du côté où il regarde
	# L'image allongée a la tête à droite : on la retourne s'il tombe vers la gauche.
	var anim_regard := String(sprite.animation).replace("walk_", "idle_")
	sprite.play(anim_regard if sprite.sprite_frames.has_animation(anim_regard) else &"idle_front")
	sprite.pause()
	sprite.modulate = Color.WHITE
	sprite.self_modulate = Color(1.0, 0.3, 0.3)

	var t := sprite.create_tween()
	# 1. le coup
	t.tween_property(sprite, "position", base_pos + Vector2(-8.0 * cote, 0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(sprite, "scale", base_echelle * Vector2(0.9, 1.08), 0.08)
	t.tween_property(sprite, "self_modulate", Color(1, 0.75, 0.75), 0.25)
	t.parallel().tween_property(sprite, "scale", base_echelle, 0.12)
	# 2. il chancelle
	t.tween_property(sprite, "rotation_degrees", -7.0 * cote, 0.16).set_trans(Tween.TRANS_SINE)
	t.tween_property(sprite, "rotation_degrees", 5.0 * cote, 0.14).set_trans(Tween.TRANS_SINE)
	# 3. il bascule (de plus en plus vite)
	t.tween_property(sprite, "rotation_degrees", 88.0 * cote, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# 4. au sol
	t.tween_callback(func():
		sprite.rotation = 0.0
		sprite.flip_h = cote < 0.0
		sprite.play(&"death")
		sprite.scale = base_echelle * Vector2(1.12, 0.82)
		_poussiere(hote, sprite.position, base_echelle.x))
	t.tween_property(sprite, "scale", base_echelle * Vector2(0.97, 1.04), 0.09)
	t.tween_property(sprite, "scale", base_echelle, 0.1)
	# 5. il s'éteint
	t.tween_property(sprite, "self_modulate", Color(0.62, 0.58, 0.66), 0.6)
	await t.finished


static func _poussiere(hote: Node, pos: Vector2, echelle: float) -> void:
	if hote == null or not hote.is_inside_tree():
		return
	var p := CPUParticles2D.new()
	p.position = pos
	p.z_index = 1
	p.amount = 18
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.7
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(48, 3) * echelle
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = 20.0 * echelle
	p.initial_velocity_max = 70.0 * echelle
	p.gravity = Vector2(0, 60)
	p.damping_min = 40.0
	p.damping_max = 80.0
	p.scale_amount_min = 3.0 * echelle
	p.scale_amount_max = 6.0 * echelle
	var fondu := Gradient.new()
	fondu.set_color(0, Color(0.78, 0.72, 0.62, 0.75))
	fondu.set_color(1, Color(0.78, 0.72, 0.62, 0.0))
	p.color_ramp = fondu
	hote.add_child(p)
	p.emitting = true
	hote.get_tree().create_timer(1.2).timeout.connect(p.queue_free)
