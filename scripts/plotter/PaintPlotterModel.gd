class_name PaintPlotterModel
extends RefCounted

## Builds the paint plotter's 3D parts at real size (metres), one Node3D per
## shop part (see PlotterParts), so each part can be hidden until it's bought.
##
## Machine space: origin on the wall face at floor level, centred under the
## machine; +x to the right as you face the wall, +y up, +z out of the wall.
## The canvas hangs 0.80 m off the floor; the motors sit 450 mm above its top
## edge and 2440 mm apart, as in the simulator (Polargraph).

const CANVAS_MM := Vector2(1830.0, 1220.0)
## In the game the whole machine is shown this many times its real size
## (zack, 2026-12-09: "scale up the picture plane like 2x"). The drawing is
## planned and timed on the real 1830 x 1220 mm machine; only the 3D frame,
## canvas and belt runs are stretched. Parts (motors, gondola, boards) stay
## real size.
const GAME_SCALE := 2.0
const CANVAS_W := 1.83 * GAME_SCALE
const CANVAS_H := 1.22 * GAME_SCALE
const CANVAS_BOTTOM := 0.80
const CANVAS_TOP := CANVAS_BOTTOM + CANVAS_H
const CANVAS_FACE_Z := 0.030          ## front of the canvas board
const BELT_Z := 0.083                 ## plane the belts and gondola move in
const MOTOR_Y := CANVAS_TOP + 0.45 * GAME_SCALE
const MOTOR_X := 1.22 * GAME_SCALE
const RAIL_Y := MOTOR_Y + 0.08
const PULLEY_R := 0.00637             ## GT2 20T pitch radius
const CONTROLLER_POS := Vector3(-0.32, CANVAS_TOP + 0.24, 0.0)
## Small 12 V terminal box above the canvas, fed from the supply on the floor
const PSU_POS := Vector3(0.32, CANVAS_TOP + 0.24, 0.0)
## The power supply itself, on the floor under the canvas (zack, 2026-12-29)
const FLOOR_PSU_POS := Vector3(0.72, 0.0, 0.24)
const FLOOR_PSU_SCALE := 2.0          ## the room's outlets are about twice real size too
## Control box (mode + speed dials) beside the canvas's left edge, at eye height (zack, 2026-12-29)
const CONTROL_BOX_POS := Vector3(-CANVAS_W * 0.5 - 0.155, 2.04, 0.0)
## The studio's wall outlet the power supply plugs into (south wall, under
## the canvas, world x -0.93), machine space: goes with where PaintPlotter is
## in world.tscn. The machine is centred at x -0.5 so its whole left end (rail,
## motor, belts, cables) clears the HVAC duct that enters the wall at x 2.21-2.50
const OUTLET_POS := Vector3(0.43, 0.60, 0.0)
## The socket the cord plugs into, its top right one, on the outlet's face
const SOCKET_POS := OUTLET_POS + Vector3(0.063, 0.055, 0.10)

# Materials, shared
static var _mats := {}
static var _belt_mat: ShaderMaterial


static func mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	match key:
		"aluminium":
			m.albedo_color = Color(0.78, 0.79, 0.81); m.metallic = 0.85; m.roughness = 0.35
		"steel":
			m.albedo_color = Color(0.55, 0.56, 0.58); m.metallic = 0.9; m.roughness = 0.4
		"motor_black":
			m.albedo_color = Color(0.07, 0.07, 0.08); m.roughness = 0.5; m.metallic = 0.3
		"motor_stack":
			m.albedo_color = Color(0.62, 0.63, 0.66); m.metallic = 0.8; m.roughness = 0.45
		"belt":
			m.albedo_color = Color(0.05, 0.05, 0.05); m.roughness = 0.9
		"pla":
			m.albedo_color = Color(0.95, 0.42, 0.10); m.roughness = 0.6
		"pcb":
			m.albedo_color = Color(0.04, 0.33, 0.20); m.roughness = 0.45
		"pcb_blue":
			m.albedo_color = Color(0.08, 0.16, 0.42); m.roughness = 0.55
		"pcb_driver":
			m.albedo_color = Color(0.45, 0.07, 0.45); m.roughness = 0.55
		"pcb_dark":
			m.albedo_color = Color(0.05, 0.06, 0.08); m.roughness = 0.5
		"brass":
			m.albedo_color = Color(0.83, 0.62, 0.22); m.metallic = 0.85; m.roughness = 0.35
		"slot":   # holes and gaps
			m.albedo_color = Color(0.02, 0.02, 0.02); m.roughness = 1.0
		"wire_red":
			m.albedo_color = Color(0.75, 0.08, 0.06); m.roughness = 0.6
		"wire_blue":
			m.albedo_color = Color(0.08, 0.20, 0.60); m.roughness = 0.6
		"wire_green":
			m.albedo_color = Color(0.03, 0.42, 0.33); m.roughness = 0.6
		"wire_orange":
			m.albedo_color = Color(0.95, 0.40, 0.08); m.roughness = 0.6
		"screen":
			# Unlit, so no light in the room greys it out
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(0.0, 0.02, 0.005)
		"chip":
			m.albedo_color = Color(0.03, 0.03, 0.03); m.roughness = 0.4
		"servo":
			m.albedo_color = Color(0.05, 0.17, 0.55); m.roughness = 0.3
		"horn":
			m.albedo_color = Color(0.92, 0.92, 0.9); m.roughness = 0.6
		"psu_dark":
			m.albedo_color = Color(0.22, 0.23, 0.25); m.metallic = 0.3; m.roughness = 0.6
		"psu":
			m.albedo_color = Color(0.70, 0.71, 0.72); m.metallic = 0.7; m.roughness = 0.5
		"cable":
			m.albedo_color = Color(0.06, 0.06, 0.06); m.roughness = 0.7
		"cable_servo":
			m.albedo_color = Color(0.55, 0.30, 0.10); m.roughness = 0.7
		"canvas":
			m.albedo_color = Color(0.96, 0.95, 0.92); m.roughness = 0.9
		"wood":
			m.albedo_color = Color(0.72, 0.56, 0.36); m.roughness = 0.8
		"sd":
			m.albedo_color = Color(0.10, 0.10, 0.12); m.roughness = 0.5
		"led_on":
			m.albedo_color = Color(0.2, 1.0, 0.3); m.emission_enabled = true; m.emission = Color(0.2, 1.0, 0.3); m.emission_energy_multiplier = 2.0
		"led_off":
			m.albedo_color = Color(0.1, 0.25, 0.12)
		"marker_tip":
			m.albedo_color = Color(0.95, 0.95, 0.95); m.roughness = 0.9
		"weight":
			m.albedo_color = Color(0.42, 0.40, 0.39); m.metallic = 0.8; m.roughness = 0.45   # raw steel tube
	_mats[key] = m
	return m


## Canvas mm (origin top-left, +y down) to machine space, at depth z.
static func canvas_to_local(p: Vector2, z: float = BELT_Z) -> Vector3:
	return Vector3((-CANVAS_MM.x * 0.0005 + p.x * 0.001) * GAME_SCALE, CANVAS_TOP - p.y * 0.001 * GAME_SCALE, z)


static func box(parent: Node3D, size: Vector3, pos: Vector3, material: String, node_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat(material)
	mi.position = pos
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


## A cylinder whose axis runs along z (out of the wall), or y if `upright`.
static func cyl(parent: Node3D, radius: float, length: float, pos: Vector3, material: String, upright := false, node_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = length
	m.radial_segments = 20
	m.rings = 1
	mi.mesh = m
	mi.material_override = mat(material)
	mi.position = pos
	if not upright:
		mi.rotation_degrees = Vector3(90, 0, 0)
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


## A straight run of belt or cable: a unit-length box stretched between two
## points in the x/y plane (see set_span).
static func span(parent: Node3D, width_z: float, thickness: float, material: String, node_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(thickness, 1.0, width_z)
	mi.mesh = m
	mi.material_override = mat(material)
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


static func set_span(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var length := Vector2(d.x, d.y).length()
	if length < 1e-5:
		mi.visible = false
		return
	mi.visible = true
	var angle := atan2(-d.x, d.y)
	mi.transform = Transform3D(Basis(Vector3(0, 0, 1), angle) * Basis.from_scale(Vector3(1, length, 1)), (a + b) * 0.5)


## A cable along a fixed list of points (for wiring that doesn't move): one
## round tube, with its corners bent rather than cut.
static func cable(parent: Node3D, points: Array, radius: float, material: String, bend := 0.03) -> void:
	var path: Array[Vector3] = [points[0]]
	for i in range(1, points.size() - 1):
		var p: Vector3 = points[i]
		var a: Vector3 = points[i - 1]
		var b: Vector3 = points[i + 1]
		var r := minf(bend, minf(p.distance_to(a), p.distance_to(b)) * 0.5)
		var from := p.move_toward(a, r)
		var to := p.move_toward(b, r)
		for k in 6:
			var t := k / 5.0
			var q := from.lerp(p, t).lerp(p.lerp(to, t), t)
			if q.distance_to(path[-1]) > 1e-5:
				path.append(q)
	if points[-1].distance_to(path[-1]) > 1e-5:
		path.append(points[-1])
	const SIDES := 8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP
	var rings := []
	for i in path.size():
		var dir := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if absf(up.dot(dir)) > 0.95:
			up = Vector3.BACK if absf(dir.z) < 0.9 else Vector3.RIGHT
		var side := dir.cross(up).normalized()
		up = side.cross(dir).normalized()
		var ring := []
		for k in SIDES:
			ring.append(side.rotated(dir, TAU * k / SIDES))
		rings.append(ring)
	for i in path.size() - 1:
		for k in SIDES:
			var n := (k + 1) % SIDES
			var quad := [[path[i], rings[i][k]], [path[i], rings[i][n]], [path[i + 1], rings[i + 1][n]], [path[i + 1], rings[i + 1][k]]]
			for t in [[0, 1, 2], [0, 2, 3]]:
				_tri(st, t.map(func(v): return quad[v][0] + quad[v][1] * radius), t.map(func(v): return quad[v][1]))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat(material)
	parent.add_child(mi)


## One triangle, wound so its front faces along its normals.
static func _tri(st: SurfaceTool, v: Array, n: Array) -> void:
	var order := [0, 1, 2]
	if (v[1] - v[0]).cross(v[2] - v[0]).dot(n[0] + n[1] + n[2]) > 0.0:
		order = [0, 2, 1]
	for i in order:
		st.set_normal(n[i])
		st.set_uv(Vector2.ZERO)
		st.add_vertex(v[i])


## A flat plate: an outline in x/y, `depth` thick along z.
static func plate(parent: Node3D, outline: PackedVector2Array, depth: float, pos: Vector3, material: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(outline)
	for z in [-0.5, 0.5]:
		var n := Vector3(0, 0, signf(z))
		for i in range(0, tris.size(), 3):
			_tri(st, [0, 1, 2].map(func(k): return Vector3(outline[tris[i + k]].x, outline[tris[i + k]].y, z * depth)), [n, n, n])
	var ccw := not Geometry2D.is_polygon_clockwise(outline)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var e := (b - a).normalized()
		var n := Vector3(e.y, -e.x, 0) * (1.0 if ccw else -1.0)
		var h := depth * 0.5
		var q := [Vector3(a.x, a.y, -h), Vector3(b.x, b.y, -h), Vector3(b.x, b.y, h), Vector3(a.x, a.y, h)]
		_tri(st, [q[0], q[1], q[2]], [n, n, n])
		_tri(st, [q[0], q[2], q[3]], [n, n, n])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat(material)
	mi.position = pos
	parent.add_child(mi)
	return mi


## Outline of a rectangle with its corners cut by `c`.
static func cut_rect(w: float, h: float, c: float) -> PackedVector2Array:
	var x := w * 0.5
	var y := h * 0.5
	return PackedVector2Array([Vector2(-x + c, -y), Vector2(x - c, -y), Vector2(x, -y + c), Vector2(x, y - c), Vector2(x - c, y), Vector2(-x + c, y), Vector2(-x, y - c), Vector2(-x, -y + c)])


## Joins a node's own unnamed meshes into one, so all the small detail costs
## one node and one draw per material. Named meshes stay separate (they move,
## or something looks them up).
static func merge(node: Node3D) -> void:
	var by_material := {}
	for mi in node.get_children():
		if not mi is MeshInstance3D or not String(mi.name).begins_with("@") and String(mi.name) != "":
			continue
		if not by_material.has(mi.material_override):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by_material[mi.material_override] = st
		by_material[mi.material_override].append_from(mi.mesh, 0, mi.transform)
		node.remove_child(mi)
		mi.free()
	if by_material.is_empty():
		return
	var mesh := ArrayMesh.new()
	for m in by_material:
		by_material[m].set_material(m)
		by_material[m].commit(mesh)
	var joined := MeshInstance3D.new()
	joined.name = "Detail"
	joined.mesh = mesh
	node.add_child(joined)


# ----------------------------------------------------------------------------
# Parts. Each takes its part root (a Node3D in machine space) and fills it.
# ----------------------------------------------------------------------------

static func build_rail(root: Node3D) -> void:
	# 2040 extrusion: 2600 x 40 x 20 mm, slot lines front and top
	box(root, Vector3(2.6 * GAME_SCALE, 0.040, 0.020), Vector3(0, RAIL_Y, 0.010), "aluminium")
	for dy in [-0.010, 0.010]:
		# T-slots: a dark channel between two raised lips
		box(root, Vector3(2.6 * GAME_SCALE, 0.006, 0.001), Vector3(0, RAIL_Y + dy, 0.0200), "slot")
		for lip in [-0.0042, 0.0042]:
			box(root, Vector3(2.6 * GAME_SCALE, 0.0016, 0.002), Vector3(0, RAIL_Y + dy + lip, 0.0205), "aluminium")
	# End caps
	for sx in [-1, 1]:
		box(root, Vector3(0.004, 0.040, 0.020), Vector3(sx * 1.302 * GAME_SCALE, RAIL_Y, 0.010), "motor_black")
	# Motor brackets: bent steel. The face plate carries the motor (its boss
	# sticks out through the big hole), the fold goes back under the rail.
	for sx in [-1, 1]:
		var b := Node3D.new()
		b.name = "BracketL" if sx < 0 else "BracketR"
		b.position = Vector3(sx * MOTOR_X, MOTOR_Y, 0)
		root.add_child(b)
		var face := plate(b, cut_rect(0.066, 0.098, 0.006), 0.002, Vector3(0, 0.0095, 0.0725), "steel")
		face.name = "Face"
		box(b, Vector3(0.066, 0.0025, 0.072), Vector3(0, 0.0572, 0.0375), "steel")
		cyl(b, 0.0125, 0.0004, Vector3(0, 0, 0.0737), "slot")
		# Slotted holes with the motor's screws in them, and two for the rail
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			_slot(b, Vector3(c.x * 0.0155, c.y * 0.0155, 0.0737), 0.010, 0.0042)
			cyl(b, 0.0028, 0.002, Vector3(c.x * 0.0155, c.y * 0.0155, 0.0745), "steel")
		for x in [-0.018, 0.018]:
			_slot(b, Vector3(x, 0.042, 0.0737), 0.014, 0.0045)
		merge(b)
	# Wall anchors
	for x in [-1.0, -0.33, 0.33, 1.0]:
		cyl(root, 0.004, 0.004, Vector3(x, RAIL_Y, 0.0215), "steel")
	# The canvas board: 6 x 4 ft primed board on a wooden cleat
	var board := box(root, Vector3(CANVAS_W, CANVAS_H, 0.018), Vector3(0, CANVAS_BOTTOM + CANVAS_H * 0.5, CANVAS_FACE_Z - 0.012), "canvas")
	board.name = "CanvasBoard"
	box(root, Vector3(1.6 * GAME_SCALE, 0.06, 0.012), Vector3(0, CANVAS_TOP - 0.1, 0.006), "wood")
	merge(root)


## A slotted hole in a plate that faces out of the wall.
static func _slot(parent: Node3D, pos: Vector3, length: float, width: float) -> void:
	box(parent, Vector3(length - width, width, 0.0004), pos, "slot")
	for sx in [-0.5, 0.5]:
		cyl(parent, width * 0.5, 0.0004, pos + Vector3(sx * (length - width), 0, 0), "slot")


static func build_motors(root: Node3D) -> void:
	for sx in [-1, 1]:
		var m := Node3D.new()
		m.name = "MotorL" if sx < 0 else "MotorR"
		m.position = Vector3(sx * MOTOR_X, MOTOR_Y, 0.0)
		root.add_child(m)
		# NEMA 17, 42.3 mm square and 48 mm long: black body with cut corners,
		# split into back cap, steel stack and front cap, bright front flange
		plate(m, cut_rect(0.0423, 0.0423, 0.005), 0.010, Vector3(0, 0, 0.0285), "motor_black")
		plate(m, cut_rect(0.0415, 0.0415, 0.007), 0.024, Vector3(0, 0, 0.0455), "chip")
		plate(m, cut_rect(0.0423, 0.0423, 0.005), 0.008, Vector3(0, 0, 0.0615), "motor_black")
		plate(m, cut_rect(0.0423, 0.0423, 0.004), 0.006, Vector3(0, 0, 0.0685), "aluminium")
		# Boss and shaft, through the bracket
		cyl(m, 0.011, 0.0025, Vector3(0, 0, 0.0733), "motor_black")
		cyl(m, 0.0045, 0.001, Vector3(0, 0, 0.0750), "steel")
		cyl(m, 0.0025, 0.022, Vector3(0, 0, 0.084), "steel")
		# White plug on the side facing the middle, with its four coloured wires
		box(m, Vector3(0.008, 0.016, 0.010), Vector3(-sx * 0.025, 0, 0.0305), "horn")
		var wires := ["wire_red", "wire_blue", "wire_green", "cable"]
		for k in 4:
			var y := -0.0052 + k * 0.0035
			cable(m, [Vector3(-sx * 0.028, y, 0.0305), Vector3(-sx * 0.040, y, 0.034), Vector3(-sx * (0.046 + k * 0.001), 0.030, 0.034), Vector3(-sx * 0.045, 0.050, 0.026)], 0.0011, wires[k], 0.012)
		merge(m)


static func build_pulleys(root: Node3D) -> void:
	for sx in [-1, 1]:
		var p := Node3D.new()
		p.name = "PulleyL" if sx < 0 else "PulleyR"
		p.position = Vector3(sx * MOTOR_X, MOTOR_Y, BELT_Z)
		root.add_child(p)
		var spin := Node3D.new()
		spin.name = "Spin"
		p.add_child(spin)
		# Brass, like the real ones: hub with grub screws, 20 teeth, flanges
		cyl(spin, 0.008, 0.007, Vector3(0, 0, -0.0065), "brass")
		cyl(spin, PULLEY_R - 0.0006, 0.007, Vector3.ZERO, "brass")
		for t in 20:
			var a := TAU * t / 20.0
			var tooth := box(spin, Vector3(0.0009, 0.0012, 0.007), Vector3(-sin(a), cos(a), 0) * (PULLEY_R - 0.0004), "brass")
			tooth.rotation.z = a
		cyl(spin, 0.009, 0.001, Vector3(0, 0, 0.004), "brass")
		cyl(spin, 0.009, 0.001, Vector3(0, 0, -0.0035), "brass")
		cyl(spin, 0.0032, 0.0002, Vector3(0, 0, 0.0046), "slot")
		box(spin, Vector3(0.003, 0.002, 0.003), Vector3(0, 0.0075, -0.0065), "slot")
		box(spin, Vector3(0.002, 0.003, 0.003), Vector3(0.0075, 0, -0.0065), "slot")
		merge(spin)
		# Idler bearing just below the pulley, on the outer side: keeps the
		# counterweight side of the belt wrapped round the teeth
		var idler := Node3D.new()
		idler.name = "IdlerL" if sx < 0 else "IdlerR"
		idler.position = Vector3(sx * (MOTOR_X + 0.012), MOTOR_Y - 0.03, BELT_Z)
		root.add_child(idler)
		bearing(idler, 0.0055, 0.0018, 0.005)
		cyl(idler, 0.0015, 0.014, Vector3(0, 0, -0.004), "steel")
		merge(idler)


## A ball bearing facing out of the wall: steel races, dark shield, bore.
static func bearing(parent: Node3D, outer: float, bore: float, width: float) -> void:
	var gap := outer - bore
	cyl(parent, outer, width, Vector3.ZERO, "aluminium")
	cyl(parent, outer - gap * 0.25, width + 0.0004, Vector3.ZERO, "chip")
	cyl(parent, bore + gap * 0.3, width + 0.0008, Vector3.ZERO, "aluminium")
	cyl(parent, bore, width + 0.0012, Vector3.ZERO, "slot")


## Belts are built here but laid out every frame (PaintPlotter._update_rig).
static func build_belt(root: Node3D) -> void:
	for side in ["L", "R"]:
		_toothed(span(root, 0.006, 0.0028, "belt", "Active" + side))
		_toothed(span(root, 0.006, 0.0028, "belt", "Drop" + side))
		# Wrap over the top of the pulley
		box(root, Vector3(0.014, 0.0014, 0.006), Vector3((-1 if side == "L" else 1) * MOTOR_X, MOTOR_Y + PULLEY_R, BELT_Z), "belt").name = "Wrap" + side


## GT2 teeth, 2 mm apart, drawn by a small shader: the runs of belt change
## length every frame, so a texture or modelled teeth would stretch.
static func _toothed(mi: MeshInstance3D) -> void:
	if _belt_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
varying float along;
void vertex() {
	along = VERTEX.y * length(MODEL_MATRIX[1].xyz) / 0.002;
}
void fragment() {
	// Teeth fade to an even grey before they get too small to draw cleanly
	float tooth = smoothstep(0.35, 0.65, abs(fract(along) - 0.5) * 2.0);
	tooth = mix(tooth, 0.5, clamp(fwidth(along) * 2.0, 0.0, 1.0));
	ALBEDO = vec3(mix(0.015, 0.10, tooth));
	ROUGHNESS = 0.9;
}
"""
		_belt_mat = ShaderMaterial.new()
		_belt_mat.shader = sh
	mi.material_override = _belt_mat


static func build_counterweights(root: Node3D) -> void:
	for side in ["L", "R"]:
		var w := Node3D.new()
		w.name = "Weight" + side
		root.add_child(w)
		# Steel tube of nuts, 30 mm across, 110 mm long, with a belt clamp
		cyl(w, 0.015, 0.11, Vector3(0, -0.075, 0), "weight", true)
		cyl(w, 0.0155, 0.006, Vector3(0, -0.018, 0), "steel", true)
		cyl(w, 0.0155, 0.006, Vector3(0, -0.127, 0), "steel", true)
		cyl(w, 0.0115, 0.0004, Vector3(0, -0.1302, 0), "slot", true)   # open end of the tube
		box(w, Vector3(0.012, 0.016, 0.009), Vector3(0, -0.008, 0), "pla")
		for x in [-0.0035, 0.0035]:
			cyl(w, 0.0013, 0.001, Vector3(x, -0.008, 0.0048), "steel")
		merge(w)


static func build_gondola(root: Node3D) -> void:
	var g := Node3D.new()
	g.name = "Gondola"
	root.add_child(g)
	# Printed ring, 100 mm across, around a 608 bearing the belts pull on
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.032
	torus.outer_radius = 0.050
	torus.rings = 24
	torus.ring_segments = 8
	ring.mesh = torus
	ring.material_override = mat("pla")
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.scale = Vector3(1, 0.45, 1)
	g.add_child(ring)
	# Spokes from ring to hub
	for a in [0.0, 120.0, 240.0]:
		var s := box(g, Vector3(0.006, 0.036, 0.006), Vector3.ZERO, "pla")
		s.rotation_degrees = Vector3(0, 0, a)
		s.position = Vector3(0, 0.025, 0).rotated(Vector3(0, 0, 1), deg_to_rad(a))
	bearing(g, 0.019, 0.0105, 0.008)                     # the bearing round the marker
	for a in [60.0, 180.0, 300.0]:                       # screws that close the ring
		var at := Vector3(0, 0.041, 0).rotated(Vector3(0, 0, 1), deg_to_rad(a))
		cyl(g, 0.0028, 0.002, at + Vector3(0, 0, 0.0085), "steel")
		cyl(g, 0.0012, 0.0004, at + Vector3(0, 0, 0.0096), "slot")
	# Marker sleeve the marker slides in
	cyl(g, 0.0105, 0.04, Vector3(0, 0, -0.012), "pla")
	# Servo mount on top of the ring
	box(g, Vector3(0.035, 0.006, 0.02), Vector3(0, 0.051, 0), "pla")
	merge(g)


static func build_servo(root: Node3D) -> void:
	var s := Node3D.new()
	s.name = "Servo"
	root.add_child(s)
	# MG90S: 22.8 x 12.2 x 28.5 mm blue case, ears with screws, white gear
	box(s, Vector3(0.0228, 0.0225, 0.0122), Vector3(0, 0.065, 0.0), "servo")
	box(s, Vector3(0.0222, 0.0050, 0.0116), Vector3(0, 0.0788, 0.0), "servo")
	box(s, Vector3(0.0326, 0.0025, 0.0122), Vector3(0, 0.0745, 0.0), "servo")
	for x in [-0.0138, 0.0138]:
		cyl(s, 0.0014, 0.0032, Vector3(x, 0.0745, 0), "steel", true)
	box(s, Vector3(0.017, 0.012, 0.0004), Vector3(0, 0.0625, 0.0062), "motor_black")   # label
	cyl(s, 0.0055, 0.003, Vector3(0.005, 0.068, 0.0072), "servo")
	cyl(s, 0.0028, 0.004, Vector3(0.005, 0.068, 0.0095), "horn")
	# Three-wire lead: orange, red, brown
	for k in 3:
		var x := -0.0114
		var z := -0.002 + k * 0.0016
		cable(s, [Vector3(x, 0.057, z), Vector3(x - 0.010, 0.057, z), Vector3(x - 0.013, 0.072, z), Vector3(x - 0.006, 0.090, z)], 0.0008, ["wire_orange", "wire_red", "cable_servo"][k], 0.008)
	var horn := box(s, Vector3(0.004, 0.022, 0.0015), Vector3(0.005, 0.068, 0.0118), "horn")
	horn.name = "Horn"
	# Lift arm down to the marker collar
	box(s, Vector3(0.0015, 0.05, 0.0015), Vector3(0.005, 0.04, 0.012), "steel").name = "LiftWire"
	merge(s)


static func build_marker(root: Node3D) -> void:
	var m := Node3D.new()
	m.name = "Marker"
	root.add_child(m)
	# Paint marker: 15 mm body, coloured cap end and barrel band, 2 mm white nib
	var body := cyl(m, 0.0075, 0.125, Vector3(0, 0, 0.0825), "horn", false, "Body")
	var band := cyl(m, 0.0078, 0.06, Vector3(0, 0, 0.11), "horn", false, "Band")
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0075
	cone.bottom_radius = 0.0015
	cone.height = 0.016
	tip.mesh = cone
	tip.material_override = mat("horn")
	tip.rotation_degrees = Vector3(90, 0, 0)
	tip.position = Vector3(0, 0, 0.012)
	tip.name = "Collar"
	m.add_child(tip)
	cyl(m, 0.001, 0.005, Vector3(0, 0, 0.0025), "marker_tip", false, "Nib")
	var colour := StandardMaterial3D.new()
	colour.albedo_color = Color(0.1, 0.1, 0.1)
	colour.roughness = 0.4
	band.material_override = colour
	body.set_meta("colour_mat", colour)
	m.set_meta("colour_mat", colour)


static func build_controller(root: Node3D) -> void:
	var c := Node3D.new()
	c.name = "Board"
	c.position = CONTROLLER_POS
	root.add_child(c)
	# Carrier board on standoffs, flat to the wall: 100 x 70 mm
	box(c, Vector3(0.10, 0.07, 0.0016), Vector3(0, 0, 0.0118), "pcb_dark")
	for p in [Vector2(-0.045, -0.03), Vector2(0.045, -0.03), Vector2(-0.045, 0.03), Vector2(0.045, 0.03)]:
		cyl(c, 0.0025, 0.011, Vector3(p.x, p.y, 0.0055), "aluminium")
	# ESP32 dev board: green, shielded module with its black antenna strip,
	# a row of header pins down each side, USB-C at the bottom
	var e := Vector3(-0.025, 0.002, 0.0)
	box(c, Vector3(0.028, 0.051, 0.0016), e + Vector3(0, 0, 0.0175), "pcb")
	box(c, Vector3(0.018, 0.006, 0.0012), e + Vector3(0, 0.0225, 0.0189), "chip")
	box(c, Vector3(0.018, 0.0185, 0.003), e + Vector3(0, 0.0095, 0.0198), "aluminium")
	for sx in [-0.0124, 0.0124]:
		box(c, Vector3(0.0025, 0.044, 0.0025), e + Vector3(sx, -0.001, 0.0155), "chip")
		for k in 15:
			box(c, Vector3(0.0009, 0.0009, 0.0024), e + Vector3(sx, -0.0212 + k * 0.0029, 0.0192), "brass")
	box(c, Vector3(0.009, 0.0065, 0.0032), e + Vector3(0, -0.0245, 0.0199), "aluminium")
	box(c, Vector3(0.0062, 0.0004, 0.0014), e + Vector3(0, -0.0279, 0.0199), "slot")
	box(c, Vector3(0.006, 0.006, 0.0012), e + Vector3(-0.004, -0.008, 0.0189), "chip")
	box(c, Vector3(0.0038, 0.0038, 0.0012), e + Vector3(0.0045, -0.007, 0.0189), "chip")
	for k in 6:
		box(c, Vector3(0.0016, 0.0009, 0.0008), e + Vector3(-0.0075 + k * 0.003, -0.0145, 0.0187), "wood" if k % 2 else "horn")
	for sx in [-0.007, 0.007]:
		box(c, Vector3(0.0032, 0.0032, 0.0014), e + Vector3(sx, -0.019, 0.0189), "steel")   # buttons
	# Headers the drivers plug into
	for x in [0.012, 0.036]:
		box(c, Vector3(0.0025, 0.022, 0.008), Vector3(x - 0.0085, 0.0, 0.016), "chip")
		box(c, Vector3(0.0025, 0.022, 0.008), Vector3(x + 0.0085, 0.0, 0.016), "chip")
	# Terminal blocks: power in, motors, servo
	box(c, Vector3(0.015, 0.008, 0.009), Vector3(-0.035, -0.031, 0.017), "pcb_blue")
	box(c, Vector3(0.042, 0.008, 0.009), Vector3(0.024, 0.031, 0.017), "horn")
	box(c, Vector3(0.008, 0.004, 0.006), Vector3(0.045, -0.02, 0.0155), "chip")
	# microSD slot
	box(c, Vector3(0.014, 0.015, 0.002), Vector3(0.040, -0.026, 0.0137), "steel")
	# Status LED
	cyl(c, 0.0018, 0.002, Vector3(-0.045, 0.028, 0.0135), "led_off", false, "Led")
	# Screws in the terminal blocks
	for k in 2:
		cyl(c, 0.0018, 0.0005, Vector3(-0.0385 + k * 0.007, -0.031, 0.0217), "steel")
	for k in 8:
		cyl(c, 0.0016, 0.0005, Vector3(0.0065 + k * 0.005, 0.031, 0.0217), "slot")
	# Capacitors by the drivers
	for x in [0.012, 0.036]:
		cyl(c, 0.004, 0.009, Vector3(x, -0.018, 0.0170), "chip")
		cyl(c, 0.0036, 0.0002, Vector3(x, -0.018, 0.0216), "aluminium")
	merge(c)


static func build_drivers(root: Node3D) -> void:
	for i in 2:
		var x: float = [0.012, 0.036][i]
		var d := Node3D.new()
		d.name = "Driver%d" % i
		d.position = CONTROLLER_POS + Vector3(x, 0, 0)
		root.add_child(d)
		# TMC2209 stick: purple 15 x 20 mm board, driver chip, pins, trim pot
		box(d, Vector3(0.0153, 0.0204, 0.0016), Vector3(0, 0, 0.0208), "pcb_driver")
		box(d, Vector3(0.006, 0.006, 0.0014), Vector3(0, 0.001, 0.0223), "chip")
		for sx in [-0.0065, 0.0065]:
			for k in 8:
				box(d, Vector3(0.0009, 0.0009, 0.003), Vector3(sx, -0.0088 + k * 0.0025, 0.0225), "brass")
		for k in 4:
			box(d, Vector3(0.0018, 0.001, 0.001), Vector3(-0.0036 + k * 0.0024, 0.0072, 0.0221), "wood" if k % 2 else "horn")
			box(d, Vector3(0.001, 0.0016, 0.0008), Vector3(-0.0036 + k * 0.0024, -0.0048, 0.0220), "chip")
		cyl(d, 0.0014, 0.0015, Vector3(0.003, -0.008, 0.0222), "steel")
		merge(d)


static func build_psu(root: Node3D) -> void:
	# On the wall: a small 12 V terminal box that feeds the controller
	var t := Node3D.new()
	t.name = "Terminals"
	t.position = PSU_POS
	root.add_child(t)
	box(t, Vector3(0.090, 0.060, 0.028), Vector3(0, 0, 0.014), "psu")
	box(t, Vector3(0.070, 0.016, 0.010), Vector3(0, -0.018, 0.031), "motor_black")
	for k in 6:
		cyl(t, 0.0035, 0.001, Vector3(-0.0275 + k * 0.011, -0.018, 0.0365), "steel")
		box(t, Vector3(0.0045, 0.0009, 0.0004), Vector3(-0.0275 + k * 0.011, -0.018, 0.0371), "slot")
	for k in 2:
		cyl(t, 0.004, 0.010, Vector3(-0.030 + k * 0.014, 0.014, 0.031), "motor_black")   # fuses
	cyl(t, 0.002, 0.002, Vector3(0.032, 0.014, 0.0285), "led_on")
	merge(t)

	# On the floor: the supply, a brushed steel box with a fan in the lid
	var p := Node3D.new()
	p.name = "Psu"
	p.position = FLOOR_PSU_POS
	p.rotation_degrees = Vector3(0, -7, 0)
	p.scale = Vector3.ONE * FLOOR_PSU_SCALE
	root.add_child(p)
	var size := Vector3(0.215, 0.050, 0.115)
	var top := size.y + 0.004
	box(p, size, Vector3(0, top - size.y * 0.5, 0), "psu")
	# Folded lid: a sheet that overhangs the case by a hair
	box(p, Vector3(size.x + 0.002, 0.0012, size.z + 0.002), Vector3(0, top, 0), "aluminium")
	for sx in [-0.09, 0.09]:
		for sz in [-0.045, 0.045]:
			cyl(p, 0.007, 0.004, Vector3(sx, 0.002, sz), "motor_black", true)   # feet
			cyl(p, 0.0026, 0.001, Vector3(sx * 1.11, top + 0.0009, sz * 1.13), "steel", true)
	# Fan grille: dark opening crossed by rings and bars
	var fan := Vector3(-0.058, top + 0.0008, 0)
	cyl(p, 0.034, 0.0004, fan, "slot", true)
	for r in [0.012, 0.021, 0.030]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = r - 0.0017
		torus.outer_radius = r + 0.0017
		torus.rings = 28
		torus.ring_segments = 6
		ring.mesh = torus
		ring.scale = Vector3(1, 0.4, 1)
		ring.material_override = mat("aluminium")
		ring.position = fan
		p.add_child(ring)
	for a in 4:
		var bar := box(p, Vector3(0.064, 0.001, 0.004), fan + Vector3(0, 0.0003, 0), "aluminium")
		bar.rotation.y = PI * a / 4.0
		var at := Vector3(0.033, 0, 0.033).rotated(Vector3.UP, PI * 0.5 * a)
		cyl(p, 0.0028, 0.0012, fan + at, "steel", true)
	cyl(p, 0.007, 0.0012, fan + Vector3(0, 0.0005, 0), "aluminium", true)
	# Vents in the lid and down the front and back
	for k in 9:
		box(p, Vector3(0.0036, 0.0004, 0.046), Vector3(0.008 + k * 0.0088, top + 0.0008, 0), "slot")
	for k in 14:
		for sz in [-1, 1]:
			box(p, Vector3(0.0034, 0.024, 0.0004), Vector3(-0.018 + k * 0.0078, 0.030, sz * (size.z * 0.5 + 0.0001)), "slot")
	cyl(p, 0.0024, 0.001, Vector3(-0.095, 0.040, size.z * 0.5 + 0.0005), "led_on")
	# Mains inlet and its plug on the left end
	box(p, Vector3(0.003, 0.032, 0.040), Vector3(-0.1085, 0.029, 0.018), "motor_black")
	box(p, Vector3(0.024, 0.020, 0.027), Vector3(-0.121, 0.029, 0.018), "chip")
	for k in 4:
		cyl(p, 0.0072 - k * 0.0007, 0.004, Vector3(-0.135 - k * 0.0055, 0.029, 0.018), "motor_black").rotation_degrees = Vector3(0, 0, 90)
	# 12 V out through a gland on the right end
	for k in 3:
		cyl(p, 0.0085 - k * 0.0015, 0.005, Vector3(0.110 + k * 0.005, 0.024, 0.0), "motor_black").rotation_degrees = Vector3(0, 0, 90)
	merge(p)
	# Something you can bump into
	var body := StaticBody3D.new()
	body.name = "Body"
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size * FLOOR_PSU_SCALE
	shape.shape = bs
	body.position = FLOOR_PSU_POS + Vector3(0, size.y * 0.5 * FLOOR_PSU_SCALE, 0)
	body.rotation = p.rotation
	body.add_child(shape)
	root.add_child(body)

	# Mains cord: from the inlet, a loop on the floor, up to the wall socket
	var inlet: Vector3 = p.transform * Vector3(-0.152, 0.029, 0.018)
	const R := 0.0075
	var plug := SOCKET_POS
	cable(root, [inlet, inlet + Vector3(-0.07, -0.01, 0.0), Vector3(0.24, R, 0.36), Vector3(0.04, R, 0.42), Vector3(-0.02, R, 0.22), Vector3(0.22, R, 0.13),
		Vector3(plug.x + 0.02, R, 0.15), Vector3(plug.x, plug.y - 0.16, plug.z + 0.085), plug + Vector3(0, -0.035, 0.075), plug + Vector3(0, -0.006, 0.05)], R, "cable", 0.10)
	plate(root, cut_rect(0.052, 0.058, 0.012), 0.044, plug + Vector3(0, 0, 0.024), "chip")
	plate(root, cut_rect(0.040, 0.046, 0.010), 0.010, plug + Vector3(0, 0, 0.050), "motor_black")

	# 12 V cord, where zack drew it: along above the painting, down its right
	# side, back under it, then down to the supply
	var out: Vector3 = p.transform * Vector3(0.124, 0.024, 0.0)
	var side_x := CANVAS_W * 0.5 + 0.13
	var under_y := OUTLET_POS.y
	cable(root, [PSU_POS + Vector3(0.0275, -0.018, 0.034), PSU_POS + Vector3(0.0275, -0.055, 0.014), Vector3(side_x, PSU_POS.y - 0.075, 0.010),
		Vector3(side_x, under_y, 0.010), Vector3(1.22, under_y, 0.010), Vector3(1.20, 0.12, 0.012), Vector3(1.18, R, 0.16), Vector3(out.x + 0.06, out.y, out.z), out], R * 0.8, "cable", 0.07)
	# Cable clips
	for c in [Vector2(0.85, PSU_POS.y - 0.068), Vector2(1.45, PSU_POS.y - 0.073), Vector2(side_x, 2.6), Vector2(side_x, 1.9), Vector2(side_x, 1.2), Vector2(1.6, under_y)]:
		box(root, Vector3(0.022, 0.022, 0.018), Vector3(c.x, c.y, 0.009), "horn")
	merge(root)


static func build_wiring(root: Node3D) -> void:
	var c := CONTROLLER_POS
	var top := RAIL_Y - 0.03
	# Stepper cables: controller up under the rail, along it to each motor
	for sx in [-1, 1]:
		var off: float = 0.004 * sx
		cable(root, [
			c + Vector3(0.024 + off, 0.035, 0.018),
			Vector3(c.x + 0.024 + off, top, 0.026),
			Vector3(sx * (MOTOR_X - 0.045), top, 0.026),
			Vector3(sx * (MOTOR_X - 0.025), MOTOR_Y, 0.031),
		], 0.0035, "cable")
	# 12 V lead PSU -> controller
	cable(root, [PSU_POS + Vector3(-0.0275, -0.018, 0.034), PSU_POS + Vector3(-0.0275, -0.050, 0.012), c + Vector3(-0.035, -0.050, 0.012), c + Vector3(-0.035, -0.033, 0.02)], 0.0035, "wire_red", 0.012)
	# Servo extension: from the controller along the rail to the left motor,
	# then down the left belt (laid out every frame)
	cable(root, [c + Vector3(-0.045, -0.02, 0.018), Vector3(c.x - 0.05, top - 0.012, 0.026), Vector3(-MOTOR_X + 0.045, top - 0.012, 0.026), Vector3(-MOTOR_X + 0.012, MOTOR_Y - 0.005, BELT_Z + 0.006)], 0.002, "wire_orange")
	merge(root)
	span(root, 0.003, 0.003, "wire_orange", "ServoLead")


static func build_sd(root: Node3D) -> void:
	# microSD card half in its slot: 11 x 15 x 1 mm
	var p := CONTROLLER_POS + Vector3(0.040, -0.0365, 0.0137)
	box(root, Vector3(0.011, 0.007, 0.001), p, "sd")
	for k in 6:
		box(root, Vector3(0.0009, 0.0028, 0.0002), p + Vector3(-0.0038 + k * 0.0015, 0.0006, 0.0006), "brass")
	merge(root)


static func build_markers(_root: Node3D) -> void:
	# No spare markers in the room for now (zack, 2026-12-29): the gondola
	# holds the one in use (build_marker)
	pass


## Control box on the wall left of the canvas, wired to the controller's
## macro inputs: a small OLED, a mode dial and a speed dial. Comes with the
## controller. Knob nodes: ControlBox/ModeKnob, ControlBox/SpeedKnob, each
## with a Pointer that turns.
static func build_control_box(root: Node3D) -> void:
	var b := Node3D.new()
	b.name = "ControlBox"
	b.position = CONTROL_BOX_POS
	root.add_child(b)
	# 100 x 160 x 45 mm enclosure
	box(b, Vector3(0.10, 0.16, 0.045), Vector3(0, 0, 0.0225), "psu_dark")
	box(b, Vector3(0.09, 0.15, 0.002), Vector3(0, 0, 0.0455), "motor_black")
	# Screen: retro green on black (zack, 2026-12-29)
	box(b, Vector3(0.07, 0.035, 0.002), Vector3(0, 0.05, 0.0465), "screen")
	var oled := Label3D.new()
	oled.name = "Display"
	oled.text = ""
	oled.font = load("res://fonts/studio-sim.ttf")   # the game's pixel font
	oled.font_size = 64
	oled.pixel_size = 0.00018
	oled.modulate = Color(0.25, 1.0, 0.35)
	oled.outline_size = 0
	oled.position = Vector3(0, 0.05, 0.048)
	oled.shaded = false
	oled.double_sided = false
	b.add_child(oled)
	for k in 2:
		var knob := Node3D.new()
		knob.name = "ModeKnob" if k == 0 else "SpeedKnob"
		knob.position = Vector3(0, 0.008 - k * 0.052, 0.046)
		b.add_child(knob)
		cyl(knob, 0.016, 0.004, Vector3(0, 0, 0.001), "steel")        # collar
		cyl(knob, 0.012, 0.018, Vector3(0, 0, 0.011), "motor_black")  # knob
		var pointer := Node3D.new()
		pointer.name = "Pointer"
		knob.add_child(pointer)
		box(pointer, Vector3(0.0025, 0.011, 0.002), Vector3(0, 0.006, 0.0205), "horn")
		var label := Label3D.new()
		label.text = "MODE" if k == 0 else "SPEED"
		label.font_size = 40
		label.pixel_size = 0.00016
		label.modulate = Color(0.85, 0.85, 0.85)
		label.outline_size = 0
		label.position = Vector3(0, -0.021, 0.0012)
		b.add_child(label)
		label.position += knob.position
	# Cable up the wall to the controller
	var c := CONTROLLER_POS
	cable(root, [CONTROL_BOX_POS + Vector3(0, 0.08, 0.02), Vector3(CONTROL_BOX_POS.x, c.y - 0.06, 0.008), Vector3(c.x - 0.06, c.y - 0.06, 0.008), c + Vector3(-0.045, -0.031, 0.018)], 0.0035, "cable")
