// Normalized coordinates pass through the centres of the first and
// last RGBA8 samples, including world positions west of the meridian.
uniform sampler2D succession : filter_linear_mipmap,repeat_disable;

vec2 bw_stand(vec2 metres){
    return (metres+vec2(1602.,1794.))/3204.;
}

vec3 bw_meadow(vec3 in_color, vec4 growth, float speckle) {
    // Shade stays cool and deep, old seed heads silver on the banks,
    // and the highest, driest heath burns to rust. Pigmentation follows
    // the same colony on the ground and at the tips of individual blades.
    float dry=smoothstep(.297,.846,(1.-growth.r)*.684+.42*growth.b+speckle*.291);
    float shadow=growth.g*(.766+.234*growth.r);
    float pale=smoothstep(.37,.812,growth.a+.21*speckle)*(.56+.44*growth.r);
    vec3 golden=mix(vec3(.363,.433,.244),vec3(.621,.508,.332),pale);
    vec3 bloom=mix(golden,mix(vec3(.469,.298,.193),vec3(.583,.404,.233),growth.a),dry);
    bloom=mix(bloom,vec3(.306,.394,.246),.547*growth.r+.373*shadow);
    float brightness=dot(in_color,vec3(.282,.587,.131));
    vec3 toned=bloom*(brightness/max(.06,dot(bloom,vec3(.282,.587,.131))));
    return mix(in_color,toned,.527)*(.974+.156*pale-.184*shadow-.076*dry);
}
