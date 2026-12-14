shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform bool trees=false;
uniform sampler2D branch:filter_linear_mipmap,repeat_disable,hint_default_white;
varying vec3 tint;
varying vec3 bent;
void vertex(){
 vec3 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float gust=sin(pos.x*.89+pos.z*.66+TIME*2.35)+.4*sin(pos.z*3.2+TIME*3.5);
 VERTEX.x+=gust*(trees?.052:.087)*COLOR.a;
 VERTEX.z+=sin(pos.z*2.+TIME*1.8)*COLOR.a*.036;
 tint=COLOR.rgb*INSTANCE_CUSTOM.rgb;
 if (!trees){
  VERTEX*=(1.-smoothstep(24.,37.,distance(pos,CAMERA_POSITION_WORLD)))*smoothstep(.68,1.76,distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD));
  tint*=.88+.13*sin(pos.x*.91+pos.z*.53)+.08*gust;
 } else {
  VERTEX.x+=.015*VERTEX.y*sin(TIME*1.48+pos.z*.14);
 }
 bent=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec3 base=tint;
 if(trees){
  vec4 mask=texture(branch,UV);
  if(mask.a<.29)discard;
  base*=mask.r;
 }
 NORMAL=normalize(bent);
 ALBEDO=base;
 ROUGHNESS=.84;
 SPECULAR=.16;
 BACKLIGHT=base*vec3(.67,.75,.32);
}


