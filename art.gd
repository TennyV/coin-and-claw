extends RefCounted
## Procedural drawing. Every function takes the canvas item and a base transform.

static func ell(c: CanvasItem, b: Transform2D, at: Vector2, rx: float, ry: float, col: Color) -> void:
	c.draw_set_transform_matrix(b * Transform2D(0.0, Vector2(rx, ry), 0.0, at))
	c.draw_circle(Vector2.ZERO, 1.0, col)
	c.draw_set_transform_matrix(b)

static func tri(c: CanvasItem, p1: Vector2, p2: Vector2, p3: Vector2, col: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([p1, p2, p3]), col)

static func hero(c: CanvasItem, b: Transform2D, face: float, walk: float, flash: bool) -> void:
	var skin = Color.WHITE if flash else Color("f0c7a0")
	var cloth = Color.WHITE if flash else Color("3f7fd1")
	var bob = absf(sin(walk)) * 3.0
	ell(c, b, Vector2(0, 18), 16, 6, Color(0, 0, 0, 0.35))
	ell(c, b, Vector2(-6, 15 - maxf(0, sin(walk)) * 5), 5, 5, Color("5a3d2b"))
	ell(c, b, Vector2(6, 15 - maxf(0, -sin(walk)) * 5), 5, 5, Color("5a3d2b"))
	tri(c, Vector2(-face * 4, -8 - bob), Vector2(-face * 20, 14), Vector2(-face * 2, 12), Color("b83a4b"))
	ell(c, b, Vector2(0, 4 - bob), 12, 12, cloth)
	ell(c, b, Vector2(0, -13 - bob), 12, 11, skin)
	c.draw_arc(Vector2(0, -14 - bob), 10, PI, TAU, 16, Color("6b4426"), 7)
	c.draw_circle(Vector2(face * 3 - 3, -11 - bob), 1.8, Color("201820"))
	c.draw_circle(Vector2(face * 3 + 4, -11 - bob), 1.8, Color("201820"))

static func foe(c: CanvasItem, b: Transform2D, kind: String, r: float, col: Color, t: float, face: float) -> void:
	ell(c, b, Vector2(0, r * 0.85), r * 0.9, r * 0.3, Color(0, 0, 0, 0.35))
	var dark = col.darkened(0.35)
	var eye = Color("fff6d8")
	match kind:
		"blob":
			var s = sin(t * 7.0) * 0.12
			ell(c, b, Vector2(0, 0), r * (1.05 + s), r * (0.9 - s), col)
			ell(c, b, Vector2(-r * 0.35, -r * 0.4), r * 0.25, r * 0.16, col.lightened(0.45))
		"bat":
			var f = sin(t * 18.0) * r * 0.9
			tri(c, Vector2(-r * 0.4, -4), Vector2(-r * 2.0, -f), Vector2(-r * 0.6, r * 0.5), dark)
			tri(c, Vector2(r * 0.4, -4), Vector2(r * 2.0, -f), Vector2(r * 0.6, r * 0.5), dark)
			ell(c, b, Vector2.ZERO, r * 0.85, r * 0.85, col)
		"bandit", "archer":
			ell(c, b, Vector2(0, r * 0.3), r * 0.8, r * 0.75, dark)
			ell(c, b, Vector2(0, -r * 0.45), r * 0.68, r * 0.62, Color("e3b48c"))
			c.draw_rect(Rect2(-r * 0.68, -r * 0.4, r * 1.36, r * 0.45), col)
			if kind == "archer":
				c.draw_arc(Vector2(face * r * 0.9, 0), r * 0.7, -1.3 if face > 0 else PI - 1.3, 1.3 if face > 0 else PI + 1.3, 12, Color("8a5a34"), 3)
		"imp":
			tri(c, Vector2(-r * 0.7, -r * 0.4), Vector2(-r * 0.9, -r * 1.5), Vector2(-r * 0.1, -r * 0.8), dark)
			tri(c, Vector2(r * 0.7, -r * 0.4), Vector2(r * 0.9, -r * 1.5), Vector2(r * 0.1, -r * 0.8), dark)
			ell(c, b, Vector2.ZERO, r * 0.9, r * 0.95, col)
		"knight":
			ell(c, b, Vector2(0, r * 0.25), r * 0.95, r * 0.8, dark)
			ell(c, b, Vector2(0, -r * 0.4), r * 0.7, r * 0.7, col)
			tri(c, Vector2(-r * 0.6, -r * 0.6), Vector2(-r * 1.3, -r * 1.3), Vector2(-r * 0.3, -r), dark)
			tri(c, Vector2(r * 0.6, -r * 0.6), Vector2(r * 1.3, -r * 1.3), Vector2(r * 0.3, -r), dark)
			c.draw_rect(Rect2(-r * 0.5, -r * 0.55, r, r * 0.22), Color("16131c"))
			eye = Color("ff5a4a")
	var ey = -r * (0.45 if kind in ["knight", "bandit", "archer"] else 0.15)
	for sx in [-1, 1]:
		c.draw_circle(Vector2(sx * r * 0.28 + face * r * 0.12, ey), r * 0.15, eye)
		c.draw_circle(Vector2(sx * r * 0.28 + face * r * 0.16, ey), r * 0.07, Color("16131c"))

static func coin(c: CanvasItem, at: Vector2, t: float, alpha = 1.0) -> void:
	var b = Transform2D(0.0, at)
	var w = absf(cos(t * 4.0)) * 6.0 + 1.5
	ell(c, b, Vector2.ZERO, w + 1.5, 8.5, Color(0.55, 0.33, 0.05, alpha))
	ell(c, b, Vector2.ZERO, w, 7, Color(1.0, 0.82, 0.25, alpha))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

## Giant kitten, front on, roughly 170 px wide at scale 1.
static func kitten(c: CanvasItem, b: Transform2D, t: float, look: Vector2, mood: String, flash: bool) -> void:
	c.draw_set_transform_matrix(b)
	var fur = Color("f2a64b")
	var stripe = Color("c9702a")
	var cream = Color("fff1dc")
	if flash:
		fur = fur.lightened(0.55)
		stripe = stripe.lightened(0.5)
	# tail
	var tail = PackedVector2Array()
	for i in 13:
		var k = i / 12.0
		tail.append(Vector2(50 + k * 62, 48 - k * 70 + sin(t * 3.0 + k * 4.0) * 16.0 * k))
	c.draw_polyline(tail, stripe, 24)
	c.draw_polyline(tail, fur, 18)
	c.draw_circle(tail[12], 11, cream)
	# body
	ell(c, b, Vector2(0, 38), 72, 50, fur)
	ell(c, b, Vector2(0, 48), 40, 36, cream)
	for sx in [-1, 1]:
		for i in 3:
			c.draw_line(Vector2(sx * 68, 24 + i * 14), Vector2(sx * 48, 28 + i * 13), stripe, 6)
		ell(c, b, Vector2(sx * 34, 82), 23, 15, fur)
		ell(c, b, Vector2(sx * 34, 86), 19, 10, cream)
		for i in 2:
			c.draw_line(Vector2(sx * 34 - 5 + i * 10, 82), Vector2(sx * 34 - 5 + i * 10, 92), stripe, 2)
	# ears
	for sx in [-1, 1]:
		var twitch = sin(t * 9.0 + sx) * 2.0 if fmod(t, 3.0) < 0.4 else 0.0
		tri(c, Vector2(sx * 66, -44), Vector2(sx * (60 + twitch), -112), Vector2(sx * 14, -82), fur)
		tri(c, Vector2(sx * 56, -56), Vector2(sx * (55 + twitch), -98), Vector2(sx * 26, -78), Color("f5a3ad"))
	# head
	ell(c, b, Vector2(0, -36), 74, 58, fur)
	for i in [-1, 0, 1]:
		c.draw_line(Vector2(i * 16, -90 + absi(i) * 4), Vector2(i * 11, -66), stripe, 7)
	for sx in [-1, 1]:
		c.draw_line(Vector2(sx * 72, -38), Vector2(sx * 54, -34), stripe, 6)
		c.draw_line(Vector2(sx * 68, -22), Vector2(sx * 53, -22), stripe, 6)
	ell(c, b, Vector2(-13, -12), 19, 14, cream)
	ell(c, b, Vector2(13, -12), 19, 14, cream)
	# eyes
	var blink = fmod(t, 4.1) < 0.12
	for sx in [-1, 1]:
		var e = Vector2(sx * 32, -40)
		if mood == "asleep" or blink:
			c.draw_arc(e, 13, 0.2, PI - 0.2, 14, Color("4a2a18"), 4)
			continue
		c.draw_circle(e, 19, Color("4a2a18"))
		c.draw_circle(e, 17, Color("ff6a4a") if mood == "zoom" else Color("b9e36a"))
		var pw = 14.0 if mood in ["crouch", "zoom"] else 8.0
		ell(c, b, e + look * 4.0, pw, 14, Color("141018"))
		c.draw_circle(e + Vector2(-5, -6), 4, Color.WHITE)
		if mood == "zoom":
			c.draw_line(e + Vector2(-sx * 20, -10), e + Vector2(sx * 16, -24), stripe, 6)
	# nose, mouth, whiskers
	tri(c, Vector2(-7, -23), Vector2(7, -23), Vector2(0, -15), Color("e8607a"))
	if mood == "meow":
		ell(c, b, Vector2(0, -1), 12, 13, Color("7a2436"))
		ell(c, b, Vector2(0, 5), 8, 6, Color("f28a9b"))
		tri(c, Vector2(-9, -9), Vector2(-3, -9), Vector2(-6, 0), Color.WHITE)
		tri(c, Vector2(9, -9), Vector2(3, -9), Vector2(6, 0), Color.WHITE)
	else:
		c.draw_arc(Vector2(-7, -13), 7, 0.1, PI - 0.3, 10, Color("4a2a18"), 2.5)
		c.draw_arc(Vector2(7, -13), 7, 0.3, PI - 0.1, 10, Color("4a2a18"), 2.5)
	for sx in [-1, 1]:
		for i in 3:
			c.draw_line(Vector2(sx * 28, -16 + i * 5), Vector2(sx * 88, -26 + i * 13), Color(1, 1, 1, 0.75), 1.5)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

static func paw(c: CanvasItem, at: Vector2, s: float) -> void:
	var b = Transform2D(0.0, Vector2(s, s), 0.0, at)
	c.draw_set_transform_matrix(b)
	c.draw_rect(Rect2(-26, -900, 52, 890), Color("f2a64b"))
	ell(c, b, Vector2.ZERO, 44, 36, Color("f2a64b"))
	ell(c, b, Vector2(0, 8), 18, 13, Color("f5a3ad"))
	for i in 4:
		ell(c, b, Vector2(-27 + i * 18, -14 - (6 if i in [1, 2] else 0)), 7, 8, Color("f5a3ad"))
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

static func yarn(c: CanvasItem, at: Vector2, r: float, rot: float) -> void:
	c.draw_set_transform(at, rot)
	c.draw_circle(Vector2.ZERO, r, Color("d8486e"))
	for i in 4:
		c.draw_arc(Vector2(0, -r * 0.6 + i * r * 0.4), r * 0.75, 0.4, PI - 0.4, 12, Color("ff8fab"), 2.5)
	c.draw_set_transform(Vector2.ZERO)
