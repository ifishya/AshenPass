shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grass:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D pathtex:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grasn:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D pathn:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rockn:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 w;
varying vec3 wn;
void vertex(){
 w=VERTEX;
 wn=NORMAL;
 TANGENT=normalize(cross(NORMAL,vec3(0.,0.,1.)));
 BINORMAL=normalize(cross(TANGENT,NORMAL));
}
void fragment(){
 vec2 uv=w.xz;
 vec3 a=texture(grass,uv*.37).rgb;
 vec3 b=texture(pathtex,uv*.34).rgb;
 vec3 large=texture(grass,uv*.055).rgb;
 float dirt=smoothstep(.06,.94,COLOR.r+(a.g-b.r)*.6+(large.b-.06)*.75);
 vec2 ru=uv*.12+vec2(w.y*.077,w.y*.129);
 vec3 c=texture(rock,ru).rgb;
 float cliffs=smoothstep(.05,.40,1.-wn.y+.45*COLOR.b+c.r*.18);
 vec3 turf=a*vec3(.27,.87,.47)*(.67+large.g*2.);
 vec3 earth=b*vec3(.83,.89,.94);
 vec3 ground=mix(turf,earth,dirt);
 vec3 base=mix(ground,c*vec3(.71,.81,1.04),cliffs);
 base*=mix(vec3(.55,.74,.65),vec3(1.08,1.09,.99),COLOR.g);
 float snow=smoothstep(66.,86.,w.y+c.r*9.)*smoothstep(.32,.96,wn.y);
 ALBEDO=mix(base,vec3(.51,.60,.70),snow);
 ROUGHNESS=.91;
 SPECULAR=.26;
 NORMAL_MAP=mix(mix(texture(grasn,uv*.37).rgb,texture(pathn,uv*.34).rgb,dirt),texture(rockn,ru).rgb,cliffs);
 NORMAL_MAP_DEPTH=.96;
}

