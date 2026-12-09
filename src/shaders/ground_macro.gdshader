shader_type canvas_item;

uniform float macro_strength : hint_range(0.0, 0.16) = 0.08;
uniform float macro_scale : hint_range(0.001, 0.05) = 0.008;
uniform sampler2D macro_noise : repeat_enable;
// Transición entre plantas: 1 = opaco, 0 = invisible. Si la máscara está
// activa, solo se aplica dentro del rectángulo de la vivienda; así la calle
// que comparte la capa de suelo de la planta 0 no desaparece.
uniform float climb_reveal : hint_range(0.0, 1.0) = 1.0;
uniform bool climb_mask_enabled = false;
uniform vec2 climb_min = vec2(-10000.0, -10000.0);
uniform vec2 climb_max = vec2(10000.0, 10000.0);
uniform vec2 climb_map_origin = vec2(0.0, 0.0);
uniform float climb_half_w = 64.0;
uniform float climb_half_h = 32.0;

// Agujero de oclusión en espacio de pantalla: los techos de plantas superiores
// se abren alrededor del jugador cuando un edificio lo tapa desde fuera.
uniform bool occlusion_hole_enabled = false;
uniform float occlusion_hole_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec2 occlusion_hole_center = vec2(0.5, 0.5);
uniform float occlusion_hole_radius = 0.18;
uniform float occlusion_hole_aspect = 1.777;
uniform float occlusion_hole_near_alpha = 0.04;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 col = texture(TEXTURE, UV);
	// Low-frequency noise based on world position (not screen).
	float n = texture(macro_noise, world_pos * macro_scale).r;
	n = n * 2.0 - 1.0;
	col.rgb *= (1.0 + macro_strength * n);
	if (climb_mask_enabled) {
		vec2 p = world_pos - climb_map_origin;
		vec2 tile = vec2(
			(p.x / climb_half_w + p.y / climb_half_h) * 0.5,
			(p.y / climb_half_h - p.x / climb_half_w) * 0.5
		);
		float inside = step(climb_min.x, tile.x) * step(tile.x, climb_max.x)
			* step(climb_min.y, tile.y) * step(tile.y, climb_max.y);
		col.a *= mix(1.0, climb_reveal, inside);
	} else {
		col.a *= climb_reveal;
	}
	if (occlusion_hole_enabled && occlusion_hole_strength > 0.001) {
		vec2 delta = (SCREEN_UV - occlusion_hole_center) * vec2(occlusion_hole_aspect, 1.0);
		float hole = 1.0 - smoothstep(occlusion_hole_radius * 0.55, occlusion_hole_radius, length(delta));
		col.a *= mix(1.0, occlusion_hole_near_alpha, hole * occlusion_hole_strength);
	}
	COLOR = col;
}
