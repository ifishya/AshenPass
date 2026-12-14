shader_type sky;
uniform sampler2D pano:source_color,filter_linear_mipmap,repeat_enable;
uniform vec3 sun;
uniform float dusk;
void sky(){
 vec2 uv=SKY_COORDS;
 vec3 clouds=texture(pano,vec2(uv.x+.29,min(.435,uv.y*.96))).rgb;
 float dist=length(EYEDIR-sun);
 float power=pow(max(0.,dot(EYEDIR,sun)),6.);
 vec3 blue=mix(vec3(.145,.36,.79),vec3(.023,.091,.24),smoothstep(.03,.85,EYEDIR.y));
 vec3 sky=mix(blue,clouds*vec3(.95,1.16,1.38),.33);
 sky=mix(vec3(.58,.72,.87),sky,smoothstep(-.055,.26,EYEDIR.y));
 sky+=vec3(1.,.92,.77)*(.16*power+.005/(dist*dist+.0006)+14.*(1.-smoothstep(.013,.016,dist)));
 vec3 twilight=mix(vec3(.58,.171,.067),vec3(.047,.057,.154),smoothstep(.025,.44,EYEDIR.y));
 twilight+=clouds*vec3(.077,.043,.048)+vec3(1.,.33,.059)*(.59*power+.004/(dist*dist+.0007)+15.*(1.-smoothstep(.021,.024,dist)));
 COLOR=mix(sky,twilight,dusk);
}

