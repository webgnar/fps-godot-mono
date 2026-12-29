extends MeshInstance3D
## A flat mirror that behaves like a real one.
##
## How it works: a second camera stands at the player's eye reflected through
## the mirror's plane (as far behind the glass as the player is in front of
## it), looking straight through the glass. Its view is cut to exactly the
## mirror's rectangle (an off-centre frustum), and its near plane sits on the
## glass, so the wall behind the mirror is never drawn. Each point of the
## glass then shows exactly what a real mirror would show at that point:
## step left and the room slides the right way, walk closer and you see more
## of it, and left and right come out swapped like in a real mirror.
##
## The old version put the camera on the mirror itself and stretched its
## whole picture over the glass, so the reflection never lined up with the
## room, didn't flip left/right, and was lit a second time by the studio
## lights. The shader (shaders/mirror_surface.gdshader) shows the picture
## unlit and places it by the mirror's own shape.
##
## It only draws while the player is in front of it and the mirror is on
## screen, so it costs nothing elsewhere in the studio (Steam Deck). And it
## only draws the part of the glass that's on screen, at about one picture
## pixel per screen pixel: sharp up close, cheap from far away.

const MIRROR_SHADER := preload("res://shaders/mirror_surface.gdshader")
const GLASS_LAYER: int = 19  ## Render layer only the glass is on, so the mirror camera doesn't see itself

@onready var mirror_camera: Camera3D = $SubViewport/Camera3D
@onready var viewport: SubViewport = $SubViewport

@export var resolution_scale: float = 1.0  ## Picture pixels per screen pixel (lower = cheaper and softer)
@export var max_resolution: int = 1440  ## Longest side of the picture never goes past this (or the screen's own size)
@export var glass_tint: Color = Color(0.96, 0.97, 0.97)  ## A real mirror loses a little light
@export var glass_thickness: float = 0.00635  ## A quarter inch, built out behind the reflective face
@export var glass_edge_color: Color = Color(0.62, 0.78, 0.72)  ## The pale green edge real mirror glass has
@export var show_debug_logs: bool = false

var _material: ShaderMaterial
var _width: float = 1.0
var _height: float = 1.0
var _picture_up_local := Vector3(0, 0, -1)
var _debug_timer: float = 0.0

func _ready() -> void:
	# Late in the frame, after the player has moved and turned its camera, so
	# the reflection never trails a frame behind
	process_priority = 1000

	viewport.own_world_3d = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.disable_3d = true  # Off until the first frame decides it's needed
	mirror_camera.current = true
	mirror_camera.projection = Camera3D.PROJECTION_FRUSTUM
	mirror_camera.keep_aspect = Camera3D.KEEP_HEIGHT

	# The glass goes on its own layer, which the mirror camera leaves out
	layers = 1 << (GLASS_LAYER - 1)
	mirror_camera.cull_mask = 0xFFFFF & ~(1 << (GLASS_LAYER - 1))

	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = ShaderMaterial.new()
	_material.shader = MIRROR_SHADER
	_material.set_shader_parameter("reflection", viewport.get_texture())
	_material.set_shader_parameter("tint", glass_tint)
	set_surface_override_material(0, _material)

	_measure()
	_build_glass_edge()

func _build_glass_edge() -> void:
	"""A thin slab of glass behind the reflective face, so the mirror has a
	visible edge from the side instead of being paper thin"""
	if glass_thickness <= 0.0:
		return
	var size := Vector2(2, 2)
	if mesh is PlaneMesh:
		size = (mesh as PlaneMesh).size
	elif mesh is QuadMesh:
		size = (mesh as QuadMesh).size
	# The slab is a child, so it is in the mirror's local units
	var local_thickness := glass_thickness / maxf(global_transform.basis.y.length(), 0.0001)
	var box := BoxMesh.new()
	box.size = Vector3(size.x, local_thickness, size.y)
	var edge := MeshInstance3D.new()
	edge.name = "GlassEdge"
	edge.mesh = box
	edge.position = Vector3(0, -local_thickness * 0.5 - 0.0015, 0)  # Just behind the face, so the face draws on top
	var mat := StandardMaterial3D.new()
	mat.albedo_color = glass_edge_color
	mat.roughness = 0.15
	mat.metallic_specular = 0.8
	edge.material_override = mat
	edge.layers = layers  # The mirror camera never needs to see its own glass
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(edge)

func _measure() -> void:
	"""Work out the mirror's width and height in the world and which way is up
	on it, and size the picture to the same shape."""
	var size := Vector2(2, 2)
	if mesh is PlaneMesh:
		size = (mesh as PlaneMesh).size
	elif mesh is QuadMesh:
		size = (mesh as QuadMesh).size
	var basis := global_transform.basis
	var along_x := basis.x * size.x  # PlaneMesh: width along local X,
	var along_z := basis.z * size.y  # height along local Z, facing local +Y
	# Up on the picture is whichever edge points most upward in the world
	var x_up := along_x.normalized().dot(Vector3.UP)
	var z_up := along_z.normalized().dot(Vector3.UP)
	var up_local: Vector3
	if absf(z_up) >= absf(x_up):
		up_local = Vector3(0, 0, -1 if z_up < 0 else 1)
		_height = along_z.length()
		_width = along_x.length()
	else:
		up_local = Vector3(-1 if x_up < 0 else 1, 0, 0)
		_height = along_x.length()
		_width = along_z.length()
	_picture_up_local = up_local
	viewport.size = Vector2i(maxi(64, int(round(512.0 * _width / _height))), 512)

func update_cam(_camera_transform: Transform3D) -> void:
	pass  # The player still announces its camera to the "mirrors" group; we read it directly

func _process(delta: float) -> void:
	var eye_camera := get_viewport().get_camera_3d()
	if eye_camera == null or eye_camera == mirror_camera or not is_visible_in_tree():
		viewport.disable_3d = true
		return

	var t := global_transform
	var normal := t.basis.y.normalized()
	var center := t.origin
	var eye := eye_camera.global_position
	var dist := normal.dot(eye - center)

	# Behind the mirror, or the glass is off screen: nothing to draw
	if dist < 0.005 or not _on_screen(eye_camera):
		viewport.disable_3d = true
		return
	viewport.disable_3d = false

	# The picture's directions in the world. Up is along the mirror, right is
	# right as seen from the camera behind the glass looking out of it (which
	# is the player's left: that's the left/right swap of a real mirror)
	var up := (t.basis * _picture_up_local).normalized()
	var back := -normal  # The mirror camera looks along +normal, so its +Z is -normal
	var right := up.cross(back).normalized()
	up = back.cross(right).normalized()

	var cam_pos := eye - 2.0 * dist * normal
	mirror_camera.global_transform = Transform3D(Basis(right, up, back), cam_pos)

	# Only the part of the glass that's on screen gets drawn, at about the
	# screen's own pixel size: sharp up close, cheap from across the room
	var rect := _visible_rect(eye_camera, center, right, up)  # (left, bottom, right, top) in metres from the centre
	var rect_size := Vector2(rect.z - rect.x, rect.w - rect.y)
	_fit_resolution(eye_camera, center, right, up, rect, rect_size)

	# Cut the view to that part of the glass: the frustum's near plane is the mirror itself
	var rect_center := center + right * (rect.x + rect.z) * 0.5 + up * (rect.y + rect.w) * 0.5
	var to_center := rect_center - cam_pos
	var offset := Vector2(to_center.dot(right), to_center.dot(up))
	var near := maxf(dist, 0.01)
	mirror_camera.set_frustum(rect_size.y, offset, near, maxf(eye_camera.far, near + 1.0))

	# Where the picture sits on the glass, in the mesh's own space: dot(VERTEX, axis)
	# gives metres along that axis from the mirror's centre
	var to_world_t := t.basis.transposed()
	_material.set_shader_parameter("picture_right", to_world_t * right)
	_material.set_shader_parameter("picture_up", to_world_t * up)
	_material.set_shader_parameter("picture_rect", rect)

	if show_debug_logs:
		_debug_timer += delta
		if _debug_timer >= 1.0:
			_debug_timer = 0.0
			print("[Mirror] dist %.2f rect %s view %s" % [dist, rect, viewport.size])

func _visible_rect(cam: Camera3D, center: Vector3, right: Vector3, up: Vector3) -> Vector4:
	"""The part of the glass the player can see, as (left, bottom, right, top)
	in metres from its centre along the picture's right/up. Where the screen's
	corners land on the mirror's plane bounds it; if a corner looks away from
	the plane the whole glass is used."""
	var full := Vector4(-_width * 0.5, -_height * 0.5, _width * 0.5, _height * 0.5)
	var normal := right.cross(up).normalized()
	var screen := cam.get_viewport().get_visible_rect().size
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for corner in [Vector2.ZERO, Vector2(screen.x, 0), Vector2(0, screen.y), screen]:
		var from := cam.project_ray_origin(corner)
		var dir := cam.project_ray_normal(corner)
		var denom := dir.dot(normal)
		if absf(denom) < 0.0001:
			return full
		var hit_t := (center - from).dot(normal) / denom
		if hit_t <= 0.0:
			return full
		var hit := from + dir * hit_t - center
		var p := Vector2(hit.dot(right), hit.dot(up))
		lo = lo.min(p)
		hi = hi.max(p)
	var margin := 0.02 * maxf(_width, _height)
	var r := Vector4(maxf(lo.x - margin, full.x), maxf(lo.y - margin, full.y),
		minf(hi.x + margin, full.z), minf(hi.y + margin, full.w))
	if r.z - r.x < 0.01 or r.w - r.y < 0.01:
		return full
	return r

func _fit_resolution(cam: Camera3D, center: Vector3, right: Vector3, up: Vector3, rect: Vector4, rect_size: Vector2) -> void:
	"""Size the picture so one of its pixels is about one screen pixel. It
	only changes in steps, since resizing the picture every frame would be slow."""
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c in [Vector2(rect.x, rect.y), Vector2(rect.z, rect.y), Vector2(rect.x, rect.w), Vector2(rect.z, rect.w)]:
		var sp := cam.unproject_position(center + right * c.x + up * c.y)
		lo = lo.min(sp)
		hi = hi.max(sp)
	var screen := cam.get_viewport().get_visible_rect().size
	var cap := maxf(64.0, minf(float(max_resolution), maxf(screen.x, screen.y)) * resolution_scale)
	var px := clampf(maxf(hi.y - lo.y, (hi.x - lo.x) * rect_size.y / rect_size.x) * resolution_scale, 64.0, cap)
	var aspect := rect_size.x / rect_size.y
	if px * aspect > cap:
		px = cap / aspect  # A wide strip of glass: keep the long side under the cap too
	var h := maxi(16, int(ceil(px / 32.0) * 32.0))
	var w := maxi(16, int(round(h * aspect)))
	var size := Vector2i(w, h)
	var current := viewport.size
	if current == size:
		return
	# Grow straight away (no blur up close); shrink only once well past the step
	if h > current.y or h < current.y * 0.75 or absf(float(w) / h - float(current.x) / current.y) > 0.02:
		viewport.size = size

func _on_screen(cam: Camera3D) -> bool:
	"""True unless all four corners of the glass are outside one edge of the
	player's view (cheap, and never hides a mirror that's actually visible)"""
	var size := Vector2(2, 2)
	if mesh is PlaneMesh:
		size = (mesh as PlaneMesh).size
	elif mesh is QuadMesh:
		size = (mesh as QuadMesh).size
	var corners: Array[Vector3] = []
	for sx in [-0.5, 0.5]:
		for sz in [-0.5, 0.5]:
			corners.append(global_transform * Vector3(sx * size.x, 0, sz * size.y))
	for plane in cam.get_frustum():
		var outside := true
		for c in corners:
			if not plane.is_point_over(c):
				outside = false
				break
		if outside:
			return false
	return true
