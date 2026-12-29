shader_type spatial;
// Shows the mirror camera's picture on the mirror's face. The camera's
// frustum is fitted to (the on-screen part of) the mirror's rectangle, so the
// picture maps straight onto the glass by position on the mirror, never by
// where the player stands.
// Unshaded because the picture is already lit: lighting it again would make
// the reflection darker or brighter than the room it shows.
render_mode unshaded, cull_back, shadows_disabled;

uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
// The picture's right and up directions in the mesh's own space, scaled so
// dot(VERTEX, axis) is metres along that axis from the mirror's centre
uniform vec3 picture_right = vec3(1.0, 0.0, 0.0);
uniform vec3 picture_up = vec3(0.0, 0.0, -1.0);
// The part of the glass the picture covers: (left, bottom, right, top) in
// metres. Only the part on screen is drawn, so this is often a piece of it.
uniform vec4 picture_rect = vec4(-1.0, -1.0, 1.0, 1.0);
uniform vec3 tint : source_color = vec3(1.0);  // Very slight, like real glass

varying vec2 picture_uv;

void vertex() {
	vec2 p = vec2(dot(VERTEX, picture_right), dot(VERTEX, picture_up));
	picture_uv = vec2((p.x - picture_rect.x) / (picture_rect.z - picture_rect.x),
			(picture_rect.w - p.y) / (picture_rect.w - picture_rect.y));
}

void fragment() {
	ALBEDO = texture(reflection, picture_uv).rgb * tint;
}
