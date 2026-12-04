shader_type canvas_item;

// World position of the player's feet, updated each frame.
uniform vec2 player_world_pos = vec2(0.0, 0.0);
uniform bool cutaway_enabled = true;
uniform float cutaway_radius = 280.0;
uniform float near_alpha = 0.14;
// Transición entre plantas: funde los muros de la planta que entra o sale.
// Con máscara, solo afecta a los muros de la vivienda y no a las casas vecinas.
uniform float climb_reveal : hint_range(0.0, 1.0) = 1.0;
uniform bool climb_mask_enabled = false;
uniform vec2 climb_min = vec2(-10000.0, -10000.0);
uniform vec2 climb_max = vec2(10000.0, 10000.0);
uniform vec2 climb_map_origin = vec2(0.0, 0.0);
uniform float climb_half_w = 64.0;
uniform float climb_half_h = 32.0;

varying vec2 v_world_pos;
varying vec2 v_piece_base;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_piece_base = MODEL_MATRIX[3].xy;
}

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV) * COLOR;
	if (cutaway_enabled && tex_color.a > 0.01) {
		// En modo aristas (Polygon2D) v_piece_base es la base real de la pieza
		// (sort_anchor.x siempre es 64*k +/- 32, nunca 0). En el TileMapLayer
		// legacy MODEL_MATRIX[3].x es 0, así que usamos v_world_pos por píxel.
		bool is_edge_piece = abs(v_piece_base.x) > 1.0;
		vec2 sample_pos = is_edge_piece ? v_piece_base : v_world_pos;
		float dy = sample_pos.y - player_world_pos.y;
		float dx = sample_pos.x - player_world_pos.x;

		// Solo fundimos muros cuya base está delante del jugador (lado cámara)
		// para evitar que las paredes de 192 px tapen al personaje o el interior,
		// manteniendo opacos los muros traseros (norte/oeste) para dar volumen.
		float y_threshold = is_edge_piece ? -20.0 : -36.0;
		if (dy > y_threshold) {
			float dist = length(vec2(dx * 0.78, dy));
			if (dist < cutaway_radius) {
				float t = smoothstep(48.0, cutaway_radius, dist);
				tex_color.a *= mix(near_alpha, 1.0, t);
			}
		}
	}
	if (climb_mask_enabled) {
		vec2 p = v_world_pos - climb_map_origin;
		vec2 tile = vec2(
			(p.x / climb_half_w + p.y / climb_half_h) * 0.5,
			(p.y / climb_half_h - p.x / climb_half_w) * 0.5
		);
		float inside = step(climb_min.x, tile.x) * step(tile.x, climb_max.x)
			* step(climb_min.y, tile.y) * step(tile.y, climb_max.y);
		tex_color.a *= mix(1.0, climb_reveal, inside);
	} else {
		tex_color.a *= climb_reveal;
	}
	COLOR = tex_color;
}
