shader_type canvas_item;

// Global lighting from LightGrid (BFS propagation per tile, 1 pixel per tile).
// Sampled in world space and multiplied onto the scene.
//
// The LightGrid texture is 1 pixel = 1 tile. We convert world position to
// tile coordinates (same isometric projection as perception shader) and sample.
//
// Importante: se dibuja con blend_mul para oscurecer la escena, no con
// blend_mix. Con blend_mix el polígono tapaba el mundo entero con un gris
// opaco (pantalla negra).

render_mode unshaded, blend_mul;

uniform sampler2D light_texture : filter_linear, repeat_disable;
uniform vec2 grid_origin = vec2(-32.0, -32.0);
uniform vec2 grid_size = vec2(64.0, 64.0);
uniform float half_tile_w = 64.0;
uniform float half_tile_h = 32.0;
uniform float ambient_min = 0.15;  // Minimum light level (night)

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// Inverse 2:1 projection: world pos -> continuous tile coordinates
	vec2 grid = vec2(
		(v_world_pos.x / half_tile_w + v_world_pos.y / half_tile_h) * 0.5,
		(v_world_pos.y / half_tile_h - v_world_pos.x / half_tile_w) * 0.5
	);
	vec2 mask_uv = (grid - grid_origin + vec2(0.5)) / grid_size;
	float inside = step(0.0, mask_uv.x) * step(mask_uv.x, 1.0)
		* step(0.0, mask_uv.y) * step(mask_uv.y, 1.0);

	// Sample light grid (R channel = 0..1)
	float light = texture(light_texture, mask_uv).r * inside;

	// Clamp to ambient minimum (never fully black)
	light = clamp(max(light, ambient_min), 0.0, 1.0);

	// Multiplica el color ya dibujado debajo (blend_mul).
	COLOR = vec4(light, light, light, 1.0);
}