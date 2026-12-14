shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, sss_mode_skin;
uniform sampler2D complexion : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
varying vec3 local_point;

void vertex(){
    local_point = VERTEX;
}

float zone(vec2 q){
    return exp(-dot(q,q));
}

void fragment(){
    vec2 p = vec2(abs(local_point.x),local_point.y-1.698)*1000.0;
    float front = smoothstep(0.04,0.09,local_point.z);
    float nose = zone((p-vec2(0.0,-25.0))/vec2(16.0,31.0));
    float forehead = zone((p-vec2(0.0,37.0))/vec2(47.0,22.0));
    float cheeks = zone((p-vec2(43.0,-27.0))/vec2(25.0,16.0));
    // Die Farbkarte enthält bereits Bartstoppeln und Wangenröte.
    // Die gröbere Scheitelpunktfarbe dient vor allem den Augenhöhlen.
    float sockets = zone((p-vec2(35.0,0.0))/vec2(26.0,19.0));
    vec3 skin = texture(complexion,UV).rgb*mix(vec3(1.0),COLOR.rgb,0.26+0.57*sockets*front);
    float roots = smoothstep(78.0,94.0,p.y);
    ALBEDO = mix(skin,vec3(0.015,0.009,0.007),roots);
    NORMAL_MAP = texture(relief,UV).rgb;
    NORMAL_MAP_DEPTH = 0.86;
    ROUGHNESS = 0.61-front*(0.19*nose+0.12*forehead+0.07*cheeks);
    SPECULAR = 0.33;
    SSS_STRENGTH = (0.11+0.08*cheeks*front)*(1.0-roots);
    SSS_TRANSMITTANCE_COLOR = vec4(0.42,0.18,0.11,1.0);
    SSS_TRANSMITTANCE_DEPTH = 0.012;
    SSS_TRANSMITTANCE_BOOST = 0.24;
}
