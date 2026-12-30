extends RefCounted
## Batch opaque details in one indexed surface per articulated part.
## Geometry is in local metres. The shopper and checkout hand use this API.

var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()


# The seven reusable event appearances use fewer facets per ring
# while keeping the number of joints and their full range of motion.
var _guest: bool


func _init(guest := false):
	_guest = guest


func mount(parent: Node3D, material: Material, width := 1.0):
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = vertices
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_COLOR] = colors
	surface[Mesh.ARRAY_INDEX] = indices
	var geometry := ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	var mesh := MeshInstance3D.new()
	mesh.name = "Surface"
	mesh.mesh = geometry
	mesh.material_override = material
	mesh.scale.x = width
	parent.add_child(mesh)


# Height, X/Z radii, optional forward offset and optional tint. Write each
# ring once. The two profile tangents give smooth normals without rebuilding
# and welding thousands of faces each time a customer enters.
func shape(color: Color, profile: Array, offset := Vector3.ZERO, sides := 10, basis := Basis.IDENTITY):
	if _guest:
		sides = 5 if sides<=8 else mini(10,sides-2)
	var previous := 0
	var last_size := 0
	for i in profile.size():
		var row: Array = profile[i]
		var lower: Array = profile[maxi(0,i-1)]
		var upper: Array = profile[mini(profile.size()-1,i+1)]
		var dx: float = upper[1]-lower[1]
		var dz: float = upper[2]-lower[2]
		var dy: float = upper[0]-lower[0]
		var shift: float = (upper[3] if upper.size()>3 else 0.0)-(lower[3] if lower.size()>3 else 0.0)
		var start := vertices.size()
		var count := 1 if row[1]==0 and row[2]==0 else sides
		var z: float = row[3] if row.size()>3 else 0.0
		for j in count:
			var angle := TAU*j/sides
			var x := sin(angle)
			var f := cos(angle)
			vertices.append(offset + basis * Vector3(x*row[1], row[0], f*row[2]+z))
			var normal := Vector3.DOWN if i==0 else Vector3.UP
			if count>1:
				normal = Vector3(f*row[1],0,-x*row[2]).cross(Vector3(x*dx,dy,f*dz+shift)).normalized()
			normals.append(basis*normal)
			colors.append(row[4] if row.size()>4 else color)
		if i:
			for j in sides:
				var k := (j+1)%sides
				if last_size>1:
					indices.append(previous+j)
					indices.append(start+j%count)
					indices.append(previous+k)
				if count>1:
					indices.append(previous+k%last_size)
					indices.append(start+j)
					indices.append(start+k)
		previous = start
		last_size = count


func bead(color: Color, center: Vector3, radius: Vector3, basis := Basis.IDENTITY):
	var x := radius.x
	var y := radius.y
	var z := radius.z
	shape(color, [[-y, 0, 0], [-y*.65, x*.76, z*.76], [0, x, z], [y*.65, x*.76, z*.76], [y, 0, 0]], center, 8, basis)


func line(color: Color, start: Vector3, end: Vector3, width: float, tip := -1.0):
	var delta := end-start
	var axis := delta.normalized()
	var side := Vector3.BACK if absf(axis.z)<.9 else Vector3.RIGHT
	var across := axis.cross(side).normalized()
	var basis := Basis(across, axis, across.cross(axis))
	if tip < 0: tip = width
	var length := delta.length()
	shape(color, [[0, 0, 0], [0, width, width], [length, tip, tip], [length, 0, 0]], start, 6, basis)
