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

// Occlusion cutaway (PZ-style): when player is BEHIND a building, fade the
// building surfaces that cover the player. Se hace en espacio de pantalla
// alrededor del personaje: un agujero suave en muros, tejados y techos deja ver
// al jugador y lo que hay detrás sin abrir el edificio entero.
uniform bool occlusion_cutaway_enabled = false;
uniform vec2 occlusion_min = vec2(-10000.0, -10000.0);  // footprint min (tile coords)
uniform vec2 occlusion_max = vec2(10000.0, 10000.0);    // footprint max (tile coords)
uniform vec2 occlusion_map_origin = vec2(0.0, 0.0);
uniform float occlusion_half_w = 64.0;
uniform float occlusion_half_h = 32.0;
uniform float occlusion_near_alpha = 0.10;
// Agujero de oclusión en pantalla (0..1). Centro en UV de pantalla.
uniform bool occlusion_hole_enabled = false;
uniform float occlusion_hole_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec2 occlusion_hole_center = vec2(0.5, 0.5);
uniform float occlusion_hole_radius = 0.18;
uniform float occlusion_hole_aspect = 1.777;
uniform float occlusion_hole_near_alpha = 0.04;

varying vec2 v_world_pos;
varying vec2 v_piece_base;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_piece_base = MODEL_MATRIX[3].xy;
}

void fragment() {
	vec4 tex_color = texture(TEXTURE, UV) * COLOR;

	// --- Interior cutaway (dentro del edificio): funde muros DELANTEROS ---
	if (cutaway_enabled && tex_color.a > 0.01) {
		bool is_edge_piece = abs(v_piece_base.x) > 1.0;
		vec2 sample_pos = is_edge_piece ? v_piece_base : v_world_pos;
		float dy = sample_pos.y - player_world_pos.y;
		float dx = sample_pos.x - player_world_pos.x;

		// Solo fundimos muros cuya base está delante del jugador (lado cámara)
		float y_threshold = is_edge_piece ? -20.0 : -36.0;
		if (dy > y_threshold) {
			float dist = length(vec2(dx * 0.78, dy));
			if (dist < cutaway_radius) {
				float t = smoothstep(48.0, cutaway_radius, dist);
				tex_color.a *= mix(near_alpha, 1.0, t);
			}
		}
	}

	// --- Occlusion hole (detrás del edificio): abertura suave alrededor del jugador ---
	if (occlusion_hole_enabled && occlusion_hole_strength > 0.001 && tex_color.a > 0.01) {
		vec2 delta = (SCREEN_UV - occlusion_hole_center) * vec2(occlusion_hole_aspect, 1.0);
		float hole = 1.0 - smoothstep(occlusion_hole_radius * 0.55, occlusion_hole_radius, length(delta));
		tex_color.a *= mix(1.0, occlusion_hole_near_alpha, hole * occlusion_hole_strength);
	}

	// --- Occlusion cutaway por huella (conservado para depuración) ---
	if (occlusion_cutaway_enabled && tex_color.a > 0.01) {
		// Convertir posición mundo a coordenadas de tile (igual que climb_mask)
		vec2 p = v_world_pos - occlusion_map_origin;
		vec2 tile = vec2(
			(p.x / occlusion_half_w + p.y / occlusion_half_h) * 0.5,
			(p.y / occlusion_half_h - p.x / occlusion_half_w) * 0.5
		);

		// ¿Está dentro de la huella del edificio oclusor?
		float inside = step(occlusion_min.x, tile.x) * step(tile.x, occlusion_max.x)
			* step(occlusion_min.y, tile.y) * step(tile.y, occlusion_max.y);

		if (inside > 0.5) {
			tex_color.a *= occlusion_near_alpha;
		}
	}

	// --- Climb transition (transición escalera) ---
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
