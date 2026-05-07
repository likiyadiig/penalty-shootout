extends Polygon2D

func _ready():
	var points = PackedVector2Array()
	# Simple rectangle-ish keeper shape (wider than tall)
	var w = 30
	var h = 60
	points.append(Vector2(-w, -h))
	points.append(Vector2(w, -h))
	points.append(Vector2(w, h))
	points.append(Vector2(-w, h))
	polygon = points
	color = Color("#e63946")  # red kit
	antialiased = true
