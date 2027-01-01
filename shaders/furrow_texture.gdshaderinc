uniform sampler2DArray furrow_map : filter_linear, repeat_disable;
uniform vec3 furrow_grid = vec3(0.0);

vec4 furrow_at(vec2 p) {
	vec2 at = p/furrow_grid.x;
	vec2 tile = clamp(floor(at),vec2(0.0),vec2(furrow_grid.z-1.0));
	vec2 uv = ((at-tile)*furrow_grid.y+1.0)/(furrow_grid.y+2.0);
	vec4 bed = textureLod(furrow_map,vec3(uv,tile.x+tile.y*furrow_grid.z),0.0);
	// Leere Texel haben keine Richtung. Am Ufer den linearen Übergang
	// zu transparentem Schwarz nicht als Rückstrom interpretieren.
	vec2 flow = (bed.ba*255.0-128.0)/127.0;
	return vec4(bed.rg*0.30,flow*smoothstep(0.0,0.055,bed.g));
}
