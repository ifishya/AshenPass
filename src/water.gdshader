shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ripple:hint_normal,repeat_enable,filter_linear_mipmap;
void fragment(){
 vec3 a=texture(ripple,UV*3.+TIME*vec2(.012,.007)).rgb;
 vec3 b=texture(ripple,UV*6.-TIME*vec2(.01,.018)).rgb;
 NORMAL_MAP=mix(a,b,.46);
 NORMAL_MAP_DEPTH=.45;
 ROUGHNESS=.13;
 METALLIC=.38;
 ALBEDO=vec3(.025,.145,.156);
}
