shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 shade : source_color;
uniform bool base_layer;
varying vec3 pos;

void vertex(){
    pos = VERTEX;
}

void fragment(){
    float root = 1.0-UV.y;
    float x = UV.x*6.283185+0.04*sin(root*6.0+UV.x*7.0);
    if(base_layer){
        x = 43.0*pos.z+3.2*sin(14.0*pos.y+pos.x*4.0);
    }
    // Derivatfilter glätten die Fasern in der Strategieansicht.
    float fine = 1.0-smoothstep(0.012,0.10,fwidth(x));
    float streak = 0.17*sin(5.0*x)+fine*(0.25*sin(29.0*x)+0.21*sin(47.0*x+root));
    ALBEDO = shade*COLOR.rgb*(1.05+streak)*(base_layer ? 0.53 : 1.0);
    ROUGHNESS = 0.58-0.17*streak;
    SPECULAR = 0.29;
    ANISOTROPY = 0.64;
    ANISOTROPY_FLOW = vec2(0.0,1.0);
    if (!FRONT_FACING) NORMAL = -NORMAL;
}
