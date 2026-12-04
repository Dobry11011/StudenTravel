shader_type canvas_item;

uniform sampler2D pose_map : filter_nearest, repeat_disable;
uniform sampler2D fabric : source_color, filter_nearest, repeat_disable;
uniform vec2 map_scale = vec2(1.0);
uniform vec2 map_offset = vec2(0.0);
uniform int outfit;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec4 panel = texture(pose_map, UV * map_scale + map_offset);
	if (panel.a > 0.5) {
		// Red and green locate the fabric on the moving limb. Blue selects its facing.
		float facing = round(panel.b * 255.0 / 64.0) - 1.0;
		vec2 pixel = floor(panel.rg * 63.0 + 0.5) + 0.5;
		vec2 fabric_uv = (vec2(float(outfit), facing) * 64.0 + pixel) / vec2(640.0, 192.0);
		base.rgb = texture(fabric, fabric_uv).rgb * panel.a;
	}
	COLOR = base * tint;
}
