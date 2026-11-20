shader_type canvas_item;

uniform float glow_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(0.38, 0.91, 1.0, 1.0);
uniform float aura_spread : hint_range(0.0, 25.0) = 10.0;

void fragment() {
	vec4 base_color = texture(TEXTURE, UV);
	
	if (glow_intensity <= 0.001) {
		COLOR = base_color;
	} else {
		vec2 ps = TEXTURE_PIXEL_SIZE * aura_spread * glow_intensity;
		float aura_alpha = 0.0;
		aura_alpha += texture(TEXTURE, UV + vec2(ps.x, 0.0)).a;
		aura_alpha += texture(TEXTURE, UV - vec2(ps.x, 0.0)).a;
		aura_alpha += texture(TEXTURE, UV + vec2(0.0, ps.y)).a;
		aura_alpha += texture(TEXTURE, UV - vec2(0.0, ps.y)).a;
		aura_alpha += texture(TEXTURE, UV + vec2(ps.x * 0.707, ps.y * 0.707)).a;
		aura_alpha += texture(TEXTURE, UV - vec2(ps.x * 0.707, ps.y * 0.707)).a;
		aura_alpha += texture(TEXTURE, UV + vec2(-ps.x * 0.707, ps.y * 0.707)).a;
		aura_alpha += texture(TEXTURE, UV + vec2(ps.x * 0.707, -ps.y * 0.707)).a;
		aura_alpha = clamp(aura_alpha * 0.25, 0.0, 1.0);

		vec3 glow_tint = mix(base_color.rgb, glow_color.rgb, glow_intensity * 0.75);
		glow_tint += glow_color.rgb * (glow_intensity * 1.4);
		glow_tint = mix(glow_tint, vec3(1.0, 1.0, 1.0), glow_intensity * glow_intensity * 0.65);

		vec4 result = vec4(0.0);
		if (base_color.a > 0.01) {
			result.rgb = glow_tint;
			result.a = base_color.a;
		} else if (aura_alpha > 0.01) {
			result.rgb = mix(glow_color.rgb, vec3(1.0, 1.0, 1.0), glow_intensity * 0.4);
			result.a = aura_alpha * glow_intensity * 0.85;
		}
		COLOR = result;
	}
}
