// Heights are stored once per metre. The same half-metre detail charts
// used by the simulation are sampled at river banks and tidal inlets.
uniform sampler2D relief : filter_linear, repeat_disable;
uniform sampler2D micro_relief : filter_linear, repeat_disable;
uniform sampler2D micro_cells : filter_nearest, repeat_disable;
vec2 bw_map_uv(vec2 world_xz) {
    return (world_xz+vec2(1600.5,1792.5))*(1./3201.);
}
float bw_height(vec2 world_xz) {
    vec2 p=clamp(world_xz+vec2(1600.,1792.),vec2(0.),vec2(3199.999));
    ivec2 cell=ivec2(p*(1./64.));
    int id=int(round(texelFetch(micro_cells,cell,0).r*255.))-1;
    if (id>=0) {
        vec2 tile=vec2(float(id%8),float(id/8));
        vec2 local=p-vec2(cell)*64.;
        vec2 uv=(tile*129.+local*2.+.5)*(1./1032.);
        return textureLod(micro_relief,uv,0.).r;
    }
    return textureLod(relief,bw_map_uv(world_xz),0.).r;
}
