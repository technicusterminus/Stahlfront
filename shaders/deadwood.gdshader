shader_type spatial;
global uniform float world_size;
global uniform float wetness;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ground_detail : hint_default_transparent, repeat_disable, filter_linear;
uniform sampler2D ground_scars : hint_default_transparent, repeat_disable, filter_linear;
uniform sampler2D fog_tex : repeat_disable, filter_linear;
uniform sampler2D occ_tex : repeat_disable, filter_linear;
uniform vec2 crater_shape;
#include "res://shaders/furrow.gdshaderinc"
varying vec3 world;
varying float above;
varying float charred;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec2 uv = center.xz/world_size+0.5;
	vec4 base = textureLod(occ_tex,uv,0.0);
	vec2 way = textureLod(ground_detail,uv,0.0).rg;
	float clear = max(max(way.x,way.y),max(base.r,max(base.g,base.b)));
	VERTEX *= 1.0-smoothstep(0.09,0.37,clear);
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	above = world.y-center.y;
	vec2 at = world.xz+0.5*world_size;
	float h = base_triangle(at).r;
	vec2 rut = furrow_grid.z>0.0 ? furrow_at(at).xy : vec2(0.0);
	world.y = max(min(-0.6,h),h-rut.x+rut.y)+above-0.045;
	charred = textureLod(ground_scars,uv,0.0).b;
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.0);
}

void fragment() {
	vec3 bark_color = texture(bark,UV*vec2(1.52,0.89)).rgb;
	float grit = texture(bark,world.xz*1.72+world.y).r;
	float growth = length(UV)+grit*0.21+0.03*sin(14.0*UV.y+3.0*UV.x);
	float rings = 0.83+0.12*sin(growth*81.0)+0.05*cos(growth*158.0);
	vec3 cut = mix(vec3(0.189,0.083,0.031),vec3(0.40,0.237,0.094),smoothstep(0.31,0.87,growth))*rings;
	float crack = abs(sin(3.0*atan(UV.x,UV.y)+0.4*grit));
	cut *= (0.63+grit*1.98)*(1.0-0.61*smoothstep(0.28,0.88,growth)*(1.0-smoothstep(0.009,0.11,crack)));
	vec3 col = mix(bark_color*1.21,cut,UV2.x*(1.0-smoothstep(0.83,0.97,growth)));
	float moss = (1.0-smoothstep(0.05,0.34,above))*smoothstep(0.05,0.28,grit);
	col = mix(col,vec3(0.082,0.105,0.028)*(0.4+grit),moss);
	col *= (0.53+0.47*smoothstep(0.02,0.28,above))*(1.0-0.39*wetness);
	vec2 f = texture(fog_tex,world.xz/world_size+0.5).rg;
	float vis = mix(0.38*f.g,1.0,smoothstep(0.15,0.85,f.r));
	ALBEDO = col*vis*COLOR.rgb*(1.0-0.92*charred);
	ROUGHNESS = 0.91-0.28*wetness;
	SPECULAR = 0.2*vis;
}
