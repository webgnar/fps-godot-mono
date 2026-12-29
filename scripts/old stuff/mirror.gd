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
## screen, so it costs nothing elsewhere in the studio (Steam Deck).

const MIRROR_SHADER := preload("res://shaders/mirror_surface.gdshader")
const GLASS_LAYER: int = 19  ## Render layer only the glass is on, so the mirror camera doesn't see itself

@onready var mirror_camera: Camera3D = $SubViewport/Camera3D
@onready var viewport: SubViewport = $SubViewport

@export var resolution_height: int = 640  ## Pixels down the mirror; the width follows its shape
@export var glass_tint: Color = Color(0.96, 0.97, 0.97)  ## A real mirror loses a little light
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

	var h := maxi(64, resolution_height)
	viewport.size = Vector2i(maxi(64, int(round(h * _width / _height))), h)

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

	# Cut the view to the glass: the frustum's near plane is the mirror itself
	var to_center := center - cam_pos
	var offset := Vector2(to_center.dot(right), to_center.dot(up))
	var near := maxf(dist, 0.01)
	mirror_camera.set_frustum(_height, offset, near, maxf(eye_camera.far, near + 1.0))

	# Which way the picture runs over the glass, in the mesh's own space
	var to_local := t.basis.inverse()
	var right_local := to_local * right
	var up_local := to_local * up
	right_local = right_local.normalized() / _local_length(right_local.normalized(), _width)
	up_local = up_local.normalized() / _local_length(up_local.normalized(), _height)
	_material.set_shader_parameter("picture_right", right_local)
	_material.set_shader_parameter("picture_up", up_local)

	if show_debug_logs:
		_debug_timer += delta
		if _debug_timer >= 1.0:
			_debug_timer = 0.0
			print("[Mirror] dist %.2f cam %s offset %s view %s" % [dist, cam_pos, offset, viewport.size])

func _local_length(dir_local: Vector3, world_length: float) -> float:
	"""How long, in the mesh's own units, the mirror's side along dir_local is"""
	var world_per_local := (global_transform.basis * dir_local).length()
	return world_length / maxf(world_per_local, 0.0001)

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
