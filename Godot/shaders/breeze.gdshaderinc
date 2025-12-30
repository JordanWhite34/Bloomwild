// xy is downwind in island metres. z is wind pressure and w blends
// the two travelling fronts as the local scent direction turns.
// Fixed phase axes stop distant vegetation whipping around the origin.
uniform vec4 wind=vec4(.638,.77,1.,.5);
uniform float air_phase=0.;
float bw_gust(vec2 at,float lag){
    float a=sin(dot(at,vec2(.484,.1255))-50.*air_phase);
    float b=sin(dot(at,vec2(.041,.631))-64.*air_phase+1.27);
    float ripple=cos(dot(at,vec2(.713,.862))-133.*air_phase+lag);
    return .781+.652*mix(a,b,wind.w)+.233*ripple;
}
