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

// Oclusión del tejado: cuando el jugador queda detrás de un edificio, su
// tejado se oculta entero sobre la huella para poder mirar dentro, igual que el
// cutaway de Project Zomboid. El suelo y el mobiliario NO se ocultan.
uniform bool occlusion_mask_enabled = false;
uniform float occlusion_visible : hint_range(0.0, 1.0) = 1.0;
uniform vec2 occlusion_mask_min = vec2(-10000.0, -10000.0);
uniform vec2 occlusion_mask_max = vec2(10000.0, 10000.0);
uniform vec2 occlusion_mask_origin = vec2(0.0, 0.0);
uniform float occlusion_mask_half_w = 64.0;
uniform float occlusion_mask_half_h = 32.0;

// Corte estilo Project Zomboid: dentro de la huella del edificio que tapa al
// jugador se elimina la parte alta del muro y se conserva la baja. Dos modos:
//  - slice_height_mode = true  -> corta por altura real del muro (UV), igual
//    para las cuatro caras, como un plano horizontal a ~1 m del suelo. Es el
//    modo de las piezas de arista (Polygon2D con UV 0..1).
//  - slice_height_mode = false -> corte por línea de pantalla (compatibilidad
//    con el TileMapLayer legacy, cuyas UV son de atlas y no 0..1).
uniform bool slice_enabled = false;
uniform bool slice_height_mode = true;
uniform float slice_keep_frac : hint_range(0.0, 1.0) = 0.25;
uniform float slice_cut_y = -100000.0;
uniform vec2 slice_min = vec2(-10000.0, -10000.0);
uniform vec2 slice_max = vec2(10000.0, 10000.0);
uniform vec2 slice_origin = vec2(0.0, 0.0);
uniform float slice_half_w = 64.0;
uniform float slice_half_h = 32.0;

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

	// --- Oclusión total del edificio (jugador detrás): alfa 0 en su huella ---
	if (occlusion_mask_enabled && tex_color.a > 0.01) {
		// Se prueba el píxel y la base de la pieza: los muros se anclan a media
		// celda fuera de la huella y se dibujan hacia arriba, así que ambos
		// puntos deben quedar cubiertos para no dejar restos.
		vec2 p = v_world_pos - occlusion_mask_origin;
		vec2 tile = vec2(
			(p.x / occlusion_mask_half_w + p.y / occlusion_mask_half_h) * 0.5,
			(p.y / occlusion_mask_half_h - p.x / occlusion_mask_half_w) * 0.5
		);
		vec2 cell = floor(tile + 0.5);
		float inside = step(occlusion_mask_min.x, cell.x) * (1.0 - step(occlusion_mask_max.x, cell.x))
			* step(occlusion_mask_min.y, cell.y) * (1.0 - step(occlusion_mask_max.y, cell.y));
		vec2 p_base = v_piece_base - occlusion_mask_origin;
		vec2 tile_base = vec2(
			(p_base.x / occlusion_mask_half_w + p_base.y / occlusion_mask_half_h) * 0.5,
			(p_base.y / occlusion_mask_half_h - p_base.x / occlusion_mask_half_w) * 0.5
		);
		vec2 cell_base = floor(tile_base + 0.5);
		float inside_base = step(occlusion_mask_min.x, cell_base.x) * (1.0 - step(occlusion_mask_max.x, cell_base.x))
			* step(occlusion_mask_min.y, cell_base.y) * (1.0 - step(occlusion_mask_max.y, cell_base.y));
		tex_color.a *= mix(1.0, occlusion_visible, max(inside, inside_base));
	}

	// --- Corte de muros (jugador detrás): solo lo que tapa ---
	if (slice_enabled && tex_color.a > 0.01) {
		vec2 sp = v_world_pos - slice_origin;
		vec2 stile = vec2(
			(sp.x / slice_half_w + sp.y / slice_half_h) * 0.5,
			(sp.y / slice_half_h - sp.x / slice_half_w) * 0.5
		);
		vec2 scell = floor(stile + 0.5);
		float sinside = step(slice_min.x, scell.x) * (1.0 - step(slice_max.x, scell.x))
			* step(slice_min.y, scell.y) * (1.0 - step(slice_max.y, scell.y));
		// La pieza de muro se extruye hacia arriba: los píxeles de su parte alta
		// caen en celdas al norte/oeste de la huella. Hay que probar también la
		// base de la pieza, o el corte no elimina justo lo que tapa al jugador.
		vec2 sp_base = v_piece_base - slice_origin;
		vec2 stile_base = vec2(
			(sp_base.x / slice_half_w + sp_base.y / slice_half_h) * 0.5,
			(sp_base.y / slice_half_h - sp_base.x / slice_half_w) * 0.5
		);
		vec2 scell_base = floor(stile_base + 0.5);
		float sinside_base = step(slice_min.x, scell_base.x) * (1.0 - step(slice_max.x, scell_base.x))
			* step(slice_min.y, scell_base.y) * (1.0 - step(slice_max.y, scell_base.y));
		if (slice_height_mode) {
			// Plano horizontal: cada cara conserva el mismo porcentaje inferior
			// de su altura, esté donde esté. Así el edificio sigue cerrado por
			// las cuatro caras y no se borran las paredes lejanas.
			// Se decide por la base de la pieza: un muro ajeno cuyo tramo alto
			// invada la huella no debe cortarse.
			float keep = step(1.0 - slice_keep_frac, UV.y);
			tex_color.a *= mix(1.0, keep, sinside_base);
		} else {
			// Compatibilidad legacy: línea horizontal de pantalla.
			float cut = 1.0 - step(slice_cut_y, v_world_pos.y);
			tex_color.a *= 1.0 - max(sinside, sinside_base) * cut;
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
