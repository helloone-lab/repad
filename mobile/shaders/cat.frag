#include <flutter/runtime_effect.glsl>
uniform vec2 size;
uniform vec2 gaze;
uniform float breath;
uniform float flick;
uniform float awake;
uniform sampler2D fur;
out vec4 fragColor;
void main(){
 vec2 p=FlutterFragCoord().xy/size;
 // Rib cage expands about the belly, with the chin and paws planted.
 float rib=smoothstep(.45,.69,p.x)*(1.-smoothstep(.84,.99,p.x))*(1.-smoothstep(.14,.72,p.y));
 p.y+=rib*breath*.023;
 float ear=1.-smoothstep(.04,.22,length((p-vec2(.074,.085))*vec2(1.65,1.)));
 p.x+=ear*flick*.016;
 p.y-=ear*flick*.016;
 if(awake>.5){
   vec2 d=min(abs(p-vec2(.211,.598)),vec2(1.));
   vec2 e=abs(p-vec2(.415,.545));
   float iris=1.-smoothstep(.058,.113,min(length(d*vec2(1.95,1.)),length(e*vec2(1.95,1.))));
   p-=gaze*iris*vec2(.006,.009);
 }
 fragColor=texture(fur,p);
}
