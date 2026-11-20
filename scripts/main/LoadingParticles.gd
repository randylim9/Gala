extends Control

## Draws the floating particle system managed by the parent LoadingScreen node.

# Reference set by LoadingScreen after _ready
var particles: Array = []

func _draw() -> void:
	for p in particles:
		if p.alpha <= 0.0:
			continue
		var c: Color = p.color
		c.a = p.alpha
		draw_circle(p.pos, p.radius, c)
		# Small glow halo
		var halo: Color = c
		halo.a = p.alpha * 0.3
		draw_circle(p.pos, p.radius * 2.2, halo)
