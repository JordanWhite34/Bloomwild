// Darken the same points where the grass actually comes through the soil.
// The vertices and the terrain agree on cell centres, gust-independent tilt,
// jitter and camera range. No shadow textures or duplicate draw calls.
uniform vec2 turf_layout=vec2(.339,19.);
uniform vec2 turf_observer=vec2(.0);
uniform bool turf_live=false;

float bw_root_patch(sampler2D source,vec2 p,vec2 cell,float inv_scale){
    vec4 hash=textureLod(source,(cell+.5)/256.,0.);
    vec2 at=cell+(hash.rg-.5)*1.179;
    vec2 local=p-at;
    float d=dot(local,local)*inv_scale;
    return (1.-smoothstep(.009,.313+.123*hash.b,d))*(.773+.227*hash.a);
}

float bw_root_shadow(sampler2D source,vec3 at,vec2 focus,float cover){
    vec2 observer=turf_live?turf_observer:focus;
    float distance_to_focus=length(at.xz-observer);
    float extent=turf_layout.y;
    if(distance_to_focus>extent || at.y<-.03 || cover<.041)return 1.;
    float fade=1.-smoothstep(.692*extent,extent-.28,distance_to_focus);
    vec2 p=at.xz/turf_layout.x;
    vec2 cell=floor(p);
    // The four closest lattice points encompass the near-root contact
    // area. The wider flourish lives in the texture of the ground.
    float inv_scale=turf_layout.x*turf_layout.x*11.34;
    float rooted=bw_root_patch(source,p,cell,inv_scale);
    rooted+=bw_root_patch(source,p,cell+vec2(1.,.0),inv_scale);
    rooted+=bw_root_patch(source,p,cell+vec2(.0,1.),inv_scale);
    rooted+=bw_root_patch(source,p,cell+vec2(1.,1.),inv_scale);
    float wet=smoothstep(.0,.217,at.y);
    float growing=smoothstep(.033,.388,cover);
    float clear=smoothstep(1.624,2.813,length(at.xz-vec2(-4.1,4.5)));
    float darkness=.067+.362*min(1.,rooted);
    return 1.-darkness*fade*wet*clear*growing;
}

float bw_root_shadow(sampler2D source,vec3 at,vec2 focus){
    return bw_root_shadow(source,at,focus,1.);
}
