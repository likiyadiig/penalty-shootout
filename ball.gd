extends Polygon2D

func _ready():
	var points = PackedVector2Array()
	var radius = 20  # adjust size here
	var num_points = 32
	for i in num_points:
		var angle = (float(i) / num_points) * TAU
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	polygon = points
	color = Color("#f5c518")  # golden yellow ball
	antialiased = true
