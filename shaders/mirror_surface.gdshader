shader_type spatial;
// Shows the mirror camera's picture on the mirror's face. The camera's
// frustum is fitted to the mirror's rectangle, so each point of the glass
// maps to the same spot of the picture every frame: the mapping only depends
// on where the point is on the mirror, never on where the player stands.
// Unshaded because the picture is already lit: lighting it again would make
// the reflection darker or brighter than the room it shows.
render_mode unshaded, cull_back, shadows_disabled;

uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
// The picture's right and up directions, in the mesh's own space, divided by
// the mirror's width and height (so a dot product gives -0.5..0.5)
uniform vec3 picture_right = vec3(1.0, 0.0, 0.0);
uniform vec3 picture_up = vec3(0.0, 0.0, -1.0);
uniform vec3 tint : source_color = vec3(1.0);  // Very slight, like real glass

varying vec2 picture_uv;

void vertex() {
	picture_uv = vec2(0.5 + dot(VERTEX, picture_right), 0.5 - dot(VERTEX, picture_up));
}

void fragment() {
	ALBEDO = texture(reflection, picture_uv).rgb * tint;
}
