shader_type spatial;
render_mode cull_disabled;
global uniform float world_size;
global uniform float wetness;
uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform sampler2D occ_tex : filter_linear, repeat_disable;
uniform sampler2D ground_scars : hint_default_transparent, filter_linear, repeat_disable;
uniform sampler2D stone_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D slate_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 crater_shape;
uniform bool organic;
#include "res://shaders/track_ruts.gdshaderinc"
#include "res://shaders/furrow.gdshaderinc"
varying vec3 world;
varying float shade;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 uv = origin.xz/world_size+0.5;
	vec4 scar = textureLod(ground_scars,uv,0.0);
	vec4 base = textureLod(occ_tex,uv,0.0);
	float crush = smoothstep(0.08,0.49,rut_at(origin.xz).r);
	float lost = max(max(base.r,base.g),max(base.b,scar.a));
	if (organic) {
		lost = max(lost,max(scar.b,crush));
	}
	VERTEX *= 1.0-smoothstep(0.03,0.51,lost);
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec2 at = world.xz+0.5*world_size;
	vec4 ground = base_triangle(at);
	vec2 rut = furrow_grid.z>0.0 ? furrow_at(at).xy : vec2(0.0);
	world.y = max(min(-0.6,ground.r),ground.r-rut.x+rut.y)+(world.y-origin.y)*(1.0-0.8*crush);
	shade = mix(0.51,1.0,ground.a)*(1.0-0.5*scar.b);
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.0);
}

void fragment() {
	vec2 f = texture(fog_tex,world.xz/world_size+0.5).rg;
	float vis = mix(0.38*f.g,1.0,smoothstep(0.15,0.85,f.r));
	float grain = texture(stone_tex,world.xz*0.83+world.y*0.35).g;
	float bed = texture(slate_tex,world.xz*0.95+world.y*vec2(0.43,1.31)).r;
	vec3 c = COLOR.rgb*(0.12+grain*0.92+bed*0.91)*shade;
	if (!organic) {
		c *= 1.0-0.36*smoothstep(0.74,0.98,cos(66.0*world.y+5.0*bed+7.0*grain));
		NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(grain-0.42,0.13,bed-0.5)*0.74);
	}
	ALBEDO = c*vis*mix(1.0,organic ? 0.52 : 0.65,wetness);
	ROUGHNESS = mix(0.92,0.4,wetness);
	SPECULAR = 0.24*vis;
}
