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

// Oclusión/tejado: ya no se aplica al suelo. El cutaway estilo Project Zomboid
// conserva el suelo y el mobiliario del edificio; solo se ocultan tejado y
// muros. Estos uniforms se dejaron fuera para no pagar comparaciones por píxel
// en la capa de suelo, que es la más extensa.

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
	COLOR = col;
}
