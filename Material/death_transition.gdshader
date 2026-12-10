shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 blurred = textureLod(screen_texture, SCREEN_UV, progress * 4.0).rgb;
	float darkness = smoothstep(0.15, 1.0, progress);
	COLOR = vec4(blurred * (1.0 - darkness), 1.0);
}
