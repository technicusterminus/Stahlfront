// Die feinen Felder ersetzen jeweils 8 x 8 m. Auf dem Rand wird die
// ursprüngliche Dreiecksfläche einschließlich Kraterschäden rekonstruiert.
instance uniform bool fine_surface = false;
uniform sampler2D coarse_samples : filter_nearest, repeat_disable;
uniform sampler2D fine_cells : hint_default_black, filter_nearest, repeat_disable;
uniform sampler2DArray furrow_map : filter_linear, repeat_disable;
uniform vec3 furrow_grid = vec3(0.0);
uniform vec2 furrow_weather;

vec4 original_vertex(ivec2 cell) {
	vec4 v = texelFetch(coarse_samples,cell,0);
	vec2 cut = textureLod(ground_scars,vec2(cell)/world_size,0.0).rg;
	if (v.r > -0.6) {
		v.r = max(-0.6,v.r+dot(cut,crater_shape));
	}
	return v;
}

vec4 base_triangle(vec2 p) {
	ivec2 cell = ivec2(clamp(floor(p),vec2(0.0),vec2(world_size-1.0)));
	vec2 f = p-vec2(cell);
	ivec2 corner = cell;
	if (f.x+f.y>1.0) {
		corner += ivec2(1);
		f = vec2(1.0-f.y,1.0-f.x);
	}
	return original_vertex(corner)*(1.0-f.x-f.y)
		+original_vertex(cell+ivec2(1,0))*f.x+original_vertex(cell+ivec2(0,1))*f.y;
}

vec2 furrow_at(vec2 p) {
	vec2 at = p/furrow_grid.x;
	vec2 tile = clamp(floor(at),vec2(0.0),vec2(furrow_grid.z-1.0));
	vec2 uv = ((at-tile)*furrow_grid.y+1.0)/(furrow_grid.y+2.0);
	vec4 bed = textureLod(furrow_map,vec3(uv,tile.x+tile.y*furrow_grid.z),0.0);
	float age = max(0.0,furrow_weather.x-(bed.b+256.0*bed.a)*127.5);
	float fill = furrow_weather.y*min(1.0,age/18.0);
	float water = max(0.0,bed.r-mix(max(0.49,bed.r),1.0-bed.g,fill));
	return vec2(bed.r,water)*0.30;
}
