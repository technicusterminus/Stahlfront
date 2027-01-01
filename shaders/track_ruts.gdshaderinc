// Kachelgröße in Metern, Pixel ohne Rand, Kacheln je Zeile.
uniform sampler2DArray rut_map : filter_linear, repeat_disable;
uniform vec3 rut_grid = vec3(0.0);

vec4 rut_at(vec2 xz) {
	if (rut_grid.z < 1.0) {
		return vec4(0.0);
	}
	vec2 p = (xz + 0.5 * world_size) / rut_grid.x;
	vec2 tile = clamp(floor(p),vec2(0.0),vec2(rut_grid.z - 1.0));
	vec2 uv = ((p - tile) * rut_grid.y + 1.0) / (rut_grid.y + 2.0);
	return textureLod(rut_map, vec3(uv, tile.x + tile.y * rut_grid.z), 0.0);
}
