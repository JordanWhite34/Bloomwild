shader_type spatial;
render_mode world_vertex_coords,cull_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://shaders/reef.gdshaderinc"
uniform sampler2D strata_diff : filter_linear_mipmap, repeat_enable;
uniform sampler2D strata_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D shingle_diff : filter_linear_mipmap, repeat_enable;

void fragment(){
    if(missing(FRAGCOORD.xy))discard;
    vec3 n=FRONT_FACING?NORMAL:-NORMAL;
    if(field.w<7.5){
        vec4 scan=texture(tissue,chart,-.173);
        vec3 ink,raised,glow;
        float rough,ao;
        reef_tissue(n,VIEW,scan,mat3(VIEW_MATRIX)*sunlight,VERTEX,ink,raised,glow,rough,ao);
        ALBEDO=ink;
        NORMAL=raised;
        AO=ao;
        ROUGHNESS=rough;
        EMISSION=glow;
        SPECULAR=.291;
    }else{
        // Fracture exposures run through adjacent blocks. Thin bands of
        // ironstone oxidise on the shelves. Lower faces host red and purple
        // coralline algae, pale bryozoans and dark, protected feeding scars.
        vec3 rock=normalize(surface);
        vec3 flat_side=cross(dFdx(at),dFdy(at));
        flat_side*=inversesqrt(max(1.e-24,dot(flat_side,flat_side)));
        rock=normalize(rock+flat_side*(dot(flat_side,rock)<.0?-.477:.477));
        vec3 w=rock*rock;
        w*=w;
        w/=w.x+w.y+w.z;
        vec2 seam=vec2(at.x+at.z*.839,at.y*1.47-at.z*.336);
        float pit=texture(grain,(at.xz*7.147+at.y*vec2(4.611,-4.77)+.5)/256.).r-.5;
        float wrinkle=texture(grain,(seam*2.27+.5)/256.).r-.5;
        float bed=at.y+.148*at.x-.116*at.z+.131*wrinkle+.021*pit;
        vec3 grid=vec3(at.x*.476,bed*.73,at.z*.476)+.029*wrinkle;
        vec2 a=vec2(grid.z,-grid.y)+.167;
        vec2 b=grid.xz;
        vec2 c=vec2(grid.x,-grid.y)-.427;
        vec3 mineral=texture(strata_diff,a).rgb*w.x;
        mineral+=texture(strata_diff,b).rgb*w.y;
        mineral+=texture(strata_diff,c).rgb*w.z;
        vec3 grit=texture(shingle_diff,at.xz*.501+vec2(.114,.341)*at.y).rgb;
        float coarse=dot(mineral,vec3(.24,.63,.13))-.273;
        float grit_value=dot(grit,vec3(.265,.67,.065))-.379;
        float fine=1.-smoothstep(8.87,24.17,length(VERTEX));
        float fault=sin(19.731*bed+.632*wrinkle);
        float chalk=smoothstep(.61,.978,fault)*smoothstep(.0,.164,coarse+.115);
        float notch=smoothstep(.072,.237,-coarse+.047*pit);
        float crust=bed_ink.a+.267*(1.-rock.y)+.394*wrinkle+.39*pit+grit_value*.47;
        float red=smoothstep(.68,.917,crust+.134*marine.y);
        float gold=smoothstep(.849,1.224,crust+.17*marine.z);
        vec3 stone=bed_ink.rgb*clamp(.961+2.618*coarse+.22*wrinkle+.168*pit,.481,1.647);
        stone+=vec3(.108,.091,.063)*chalk;
        stone*=1.-.264*notch;
        vec3 coat=mix(vec3(.442,.204,.226),vec3(.313,.183,.271),.5+.431*marine.y);
        coat=mix(coat,vec3(.677,.521,.328),.837*gold);
        stone=mix(stone,coat*(.887+.911*coarse+.734*grit_value),.761*red);
        float mat=smoothstep(.027,.537,rock.y+.791*pit+.53*wrinkle)*smoothstep(.2,.68,bed_ink.a);
        stone=mix(stone,vec3(.327,.341,.171)*(1.+1.7*grit_value+.81*coarse),.663*mat);
        vec3 micro=vec3(.0);
        if(fine>.003){
            vec2 d=(texture(strata_normal,a).rg-.5)*w.x;
            vec2 e=(texture(strata_normal,b).rg-.5)*w.y;
            vec2 f=(texture(strata_normal,c).rg-.5)*w.z;
            micro=vec3(f.x+e.x,f.y+d.y,d.x-e.y);
            micro-=rock*dot(rock,micro);
        }
        float bump=.493*grit_value+.469*coarse+.096*pit+.056*chalk+.191*red-.124*notch;
        vec3 grit_normal=normalize(mat3(VIEW_MATRIX)*normalize(rock+1.312*fine*micro));
        if(dot(grit_normal,n)<.0)grit_normal=-grit_normal;
        NORMAL=shelf_detail(bump,grit_normal,VERTEX,.013*fine);
        ALBEDO=pow(clamp(stone,vec3(.031),vec3(.927)),vec3(2.16))*marine.x;
        ROUGHNESS=clamp(.654+.106*red+.022*notch+.098*mat-.137*coarse,.414,.913);
        SPECULAR=.214;
        AO=clamp((.939+.143*coarse-.134*notch)*marine.x,.31,1.);
        EMISSION=vec3(.0);
    }
}
