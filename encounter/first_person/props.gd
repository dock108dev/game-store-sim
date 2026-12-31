extends Node3D
## Separate the two corners from the till for camera frustum culling.
const Art = preload("res://first_person/fixtures.gd")
const Interior = preload("res://first_person/interior.gd")
var art: RefCounted
var mesh: SurfaceTool


func build(upgrades: Array):
	art = Art.new(self)
	mesh = art.surface(null)
	var rear := -6.8 if "expand" in upgrades else -3.6
	if "plants" in upgrades:
		for side in [-1, 1]:
			_plant(Vector3(3.84 * side, 0, rear + .66), side)
			art.finish()
			mesh = art.surface(null)
	_desk()
	art.finish()
	art = null
	mesh = null


func _triangle(a: Vector3, b: Vector3, c: Vector3, color: Color):
	mesh.set_color(color)
	mesh.set_normal((c - a).cross(b - a).normalized())
	mesh.set_uv(Vector2.ZERO)
	mesh.add_vertex(a)
	mesh.set_uv(Vector2.RIGHT)
	mesh.add_vertex(b)
	mesh.set_uv(Vector2.UP)
	mesh.add_vertex(c)


func _pot(origin: Vector3, y: float, h: float, base: float, top: float, color: Color):
	var low := origin + Vector3.UP * y
	var high := low + Vector3.UP * h
	for i in 16:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / 16)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (i+1) / 16)
		_triangle(low+a*base, high+a*top, low+b*base, color)
		_triangle(low+b*base, high+a*top, high+b*top, color)
		_triangle(high, high+b*top, high+a*top, color)


func _plant(origin: Vector3, side: int):
	Art.shadow(self, origin, Vector2(1.6, 1.5), .83)
	_pot(origin, 0, .07, .235, .24, Art.INK)
	_pot(origin, .07, .375, .233, .295, Color("c15c30"))
	_pot(origin, .36, .045, .288, .296, Color("ffe3a2"))
	_pot(origin, .42, .076, .31, .314, Color("df7d47"))
	_pot(origin, .496, .003, .277, .277, Color("44342e"))
	for n in 3:
		var root := origin + Vector3([.0, -.115, .145][n], .498, [.0, .071, .123][n])
		var height: float = [1.05, .46, .22][n]
		_pot(root, 0, height, .045, .025, Color("986442"))
		for i in int(height * 10):
			_pot(root, i*.1, .022, .048-i*.002, .048-i*.002, Color("623e32"))
		for i in (23 if n == 0 else 12):
			var fraction := i/23.0 if n == 0 else i/12.0
			var angle := i*2.4 + side + n
			var length := (.59 if n == 0 else .42) * (1-.65*fraction)
			var color := Color("176551").lerp(Color("c0de4b"), fraction*.88)
			_leaf(root + Vector3.UP*(height-.07), angle, length, fraction, color)


func _leaf(origin: Vector3, angle: float, length: float, t: float, color: Color):
	# Fold each drooping leaf along its midrib and shade the two sides separately.
	var outward := Vector3.BACK.rotated(Vector3.UP, angle)
	var across := outward.cross(Vector3.UP)
	for side in [-1, 1]:
		var mid := origin
		var edge := origin
		for i in range(1, 7):
			var u := i/6.0
			var bend := 1.55*u - (1.86-t)*u*u
			var next := origin + outward*length*u + Vector3.UP*bend*.79
			var width := .081 * sin(u*PI)
			var rim: Vector3 = next + (side*across - Vector3.UP*.48)*width
			var face := color.darkened(.11 if side == -1 else .0)
			if i > 1:
				_triangle(mid, edge, next, face)
				_triangle(mid, next, edge, face)
			if i < 6:
				_triangle(next, edge, rim, face)
				_triangle(next, rim, edge, face)
			mid = next
			edge = rim


func _desk():
	var base := Interior.TILL + Vector3(0, 1.01, -.89)
	var cup := base + Vector3(.072, 0, 0)
	Art.shadow(self, cup, Vector2(.23, .24), .68)
	for i in 6:
		_pot(cup, i*.029, .029, .042+i*.002, .044+i*.002, Art.RED if i%2 else Art.WHITE)
	_pot(cup, .174, .011, .058, .058, Art.WHITE)
	_pot(cup, .185, .01, .052, .048, Art.WHITE)
	art.at(cup)
	art.box(Vector3(.006, .235, 0), Vector3(.008, .096, .008), Color("047487"), Basis(Vector3.BACK, -.14))
	var pens := base + Vector3(-.217, 0, .028)
	Art.shadow(self, pens, Vector2(.205, .205), .68)
	_pot(pens, 0, .09, .04, .043, Art.INK)
	_pot(pens, .09, .009, .044, .044, Art.METAL)
	_pot(pens, .099, .001, .038, .038, Color("161423"))
	art.at(pens)
	for i in 4:
		var angle := (i-1.5)*.23
		var tilt := Basis(Vector3.RIGHT, angle)
		var color: Color = [Art.RED, Art.YELLOW, Art.WHITE, Color("2464ac")][i]
		var bottom := Vector3(.011*(i-1.5), .04, 0)
		art.box(bottom + tilt.y*.069, Vector3(.009, .138, .009), color, tilt)
		art.box(bottom + tilt.y*.135, Vector3(.01, .012, .01), Art.METAL, tilt)
	var note := base + Vector3(-.325, 0, .225)
	Art.shadow(self, note, Vector2(.22, .2), .6)
	art.at(note, -.28)
	art.box(Vector3.UP*.008, Vector3(.12, .016, .115), Color("ffe15b"))
	art.box(Vector3.UP*.017, Vector3(.12, .002, .115), Color("fff29a"))
	for i in 4:
		art.box(Vector3(-.027+i*.017, .019, .005), Vector3(.003, .001, .079-i*.009), Art.INK)
	art.box(Vector3(-.045, .019, 0), Vector3(.005, .001, .107), Art.RED)
