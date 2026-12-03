shader_type canvas_item;
// Oscurece el mundo fuera del cono de visión y de la memoria reciente.
//
// El Polygon2D que usa este material cubre una zona grande del mundo. El
// vertex shader pasa la posición de mundo y el fragment shader la convierte a
// celda isométrica para muestrear la máscara de percepción. La máscara guarda
// en R: 1 = visible ahora, memoria = valor intermedio, 0 = desconocido.

render_mode unshaded, blend_mix;

uniform sampler2D visibility_mask : filter_linear, repeat_disable;
uniform vec2 grid_origin = vec2(-32.0, -32.0);
uniform vec2 grid_size = vec2(64.0, 64.0);
uniform float half_tile_w = 64.0;
uniform float half_tile_h = 32.0;
uniform float unseen_darkness = 0.88;

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// Inversa de la proyección 2:1: posición de pantalla -> celda continua.
	vec2 grid = vec2(
		(v_world_pos.x / half_tile_w + v_world_pos.y / half_tile_h) * 0.5,
		(v_world_pos.y / half_tile_h - v_world_pos.x / half_tile_w) * 0.5
	);
	vec2 mask_uv = (grid - grid_origin + vec2(0.5)) / grid_size;
	float inside = step(0.0, mask_uv.x) * step(mask_uv.x, 1.0)
		* step(0.0, mask_uv.y) * step(mask_uv.y, 1.0);
	float visibility = texture(visibility_mask, mask_uv).r * inside;
	COLOR = vec4(0.0, 0.0, 0.0, unseen_darkness * (1.0 - visibility));
}
