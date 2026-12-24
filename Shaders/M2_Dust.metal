// Three scores for up to 524,288 massless points. Each vertex is seekable by beat.
struct StudyPoint { float4 pos [[position]]; float size [[point_size]]; float3 col; };
struct StudyDust { float3 p, c; };

// 43. Tangent vector parallel transported along latitude. Relative to the local
// east/north frame the tip turns by -sin(latitude)*longitude, including past laps.
static StudyDust hxNorth(float2 uv,float f,constant U& u) {
    float lat=(f-.5)*2.23, y=sin(lat), r=cos(lat);
    float a=u.beat*TAU/12.0 - uv.x*TAU;
    float3 east=float3(-sin(a),0,cos(a)), up=float3(-y*cos(a),r,-y*sin(a));
    float3 radial=float3(r*cos(a),y,r*sin(a));
    float twist=-y*a;
    float3 wing=cos(twist)*east+sin(twist)*up;
    float s=uv.y*2-1, h=sin(PI*uv.x);
    float span=.72*h*(.72+.27*cos(4*a)+.15*u.arp);
    float3 p=radial*(1.03+.084*cos(3*a+twist)+.12*s*s)+wing*s*span;
    float vein=pow(.5+.5*cos(s*58+twist*2),10.0);
    float3 ink=mix(float3(.012,.32,.37),float3(1,.37,.027),.5+.5*sin(twist+s*2));
    float fire=pow(1-uv.x,24.0);
    return {p,ink*(.14+vein*.8+.48*u.lead)+fire*float3(.85,.96,1)*.65};
}

// 47. Every past drop is forced to hit the water again on a second, later
// beat. Both crossings are prescribed. Gravity is whatever joins them.
static StudyDust hxRain(float2 uv,float f,constant U& u,constant float4* hist) {
    // Fast drops and slow drops must all reach an integer beat.
    // Sample the emission interval itself, so rays never share duplicate paths.
    float lane=fract(2*f);
    float now=u.beat;
    float launch=floor(now)-floor(4*uv.x);
    // Draw a short trail behind each packet, sampling past positions. The
    // leading edge still hits its destination exactly on the promised beat.
    float spread=fract(4*uv.x);
    float lag=(fract(uv.y*8.0)-.125)/.75;
    float trail=lag*lag*.46;
    float life=1+floor(3*hash11(lane*131+launch*.13));
    float emission=spread*.79;
    float age=now-launch-emission-trail;
    float t=age/(life-emission);
    if(t<0 || t>=1 || launch<0) return {float3(0),float3(0)};
    float2 A=hxDir(launch*2.4+lane*.57)*.99;
    float2 B=hxDir((launch+life)*2.4+lane*.57)*.99;
    float4 env=ago(hist,(age+trail)*60/u.bpm);
    float fan=floor(uv.y*8.0)/7.0-.5;
    float apex=.44+.82*hash11(lane*69.8)+.25*env.z+.19*fan;
    float height=4*t*(1-t)*apex;
    float2 x=mix(A,B,t)+height*(fan*.35+.15*sin(spread*9+lane*4))*float2(A.y-B.y,B.x-A.x);
    float3 p=float3(x.x*1.52,height-.54,x.y);
    float3 c=mix(float3(.04,.34,1),float3(.97,.06,.22),t);
    c*=(.51+1.4*env.x+.38*env.z+1.5*pow(abs(2*t-1),14.0))*exp(-3.0*trail);
    if(f>.5){p.y=-1.08-p.y; p.x+=.032*sin(120*p.y+u.st*3); c*=.24;}
    return {p,c};
}

// 51. Three cube roots pass the same gate each lap. Carry the unwrapped
// argument across the cut. Every pass takes the next root's position.
static StudyDust hxEnd(float2 uv,float f,constant U& u) {
    float k=floor(3.0*f), band=fract(3*f);
    // The outer fan is a history of the root over the last 3.2 beats.
    float lag=3.2*uv.y*uv.y;
    float a=(u.beat-lag)*TAU/8.0, s=uv.x*TAU;
    float2 d=float2(1,0)+(.81+.17*sin(2*a))*hxDir(s);
    float angle=(a+atan2(d.y,d.x)+TAU*k)/3.0;
    float r=pow(length(d),1.0/3.0);
    float shell=sin(PI*band);
    float2 xy=r*hxDir(angle);
    float z=.44*sin(s*2+angle*3)*shell + .085*cos(13*s+band*7);
    float3 p=float3(xy*float2(1.51,1.04)*(1.0+.18*(band-.5)),z);
    p.xy += (.025+.085*u.kick)*hxDir(8*s+uv.y*TAU)*shell;
    float3 c=k<1 ? float3(.97,.12,.065) : k<2 ? float3(.035,.64,1) : float3(.92,.58,.075);
    float vein=pow(.5+.5*cos(35*s-u.beat*PI+band*6),6.0);
    return {p,(c*(.11+vein*.66+.18*u.arp)+.08*pow(1-uv.y,12.0))*(1.0-.85*uv.y)};
}

vertex StudyPoint vs_dust(uint id [[vertex_id]],constant U& u [[buffer(0)]],
                           constant float4* hist [[buffer(2)]]) {
    float2 uv=(float2(id%1024u,(id/1024u)%32u)+.5)/float2(1024,32);
    float f=(float(id/32768u)+.5)/16.0;
    int scene=int(u.scene)-41; // local study index
    StudyDust dust;
    if(scene==1) dust=hxNorth(uv,f,u);
    else if(scene==5) dust=hxRain(uv,f,u,hist);
    else dust=hxEnd(uv,(float(id/32768u)+.5)/15.0,u);
    if (all(dust.c==0.0)) return {float4(0,0,-1,1),1.0,float3(0)};
    float3 p=dust.p;
    p.xz=rot2(1.8*u.mouse.x+(scene==1 ? .22*u.st : .29*sin(.28*u.st)))*p.xz;
    p.yz=rot2(.8*u.mouse.y+(scene==5 ? -.24 : .32*sin(u.st*.24)))*p.yz;
    float z=max(1.0,4.4+p.z);
    float2 xy=p.xy*(scene==1 ? 3.05 : scene==5 ? 3.35 : 2.94)/z;
    float scale=u.res.y/1080.0;
    StudyPoint o;
    o.size=clamp((2.1+abs(p.z)*1.9)*scale,1.4,9.0);
    o.pos=float4(shake(xy*float2(u.res.y/u.res.x,1),u),.5,1);
    o.col=dust.c*scale*scale*(scene==5 ? 2.1 : 2.7)/(o.size*o.size)*min(2.0,16.0/(z*z));
    return o;
}
fragment float4 fs_dust(StudyPoint s [[stage_in]],float2 pc [[point_coord]]) {
    float2 p=pc-.5;
    return float4(s.col*exp(-10*dot(p,p)),1);
}
fragment float4 fs_borrowed_north(VOut in [[stage_in]],constant U& u [[buffer(0)]]) {
    float2 p=centred(in.uv,u.res);
    return float4(hxNight(p)+float3(.01,.033,.03)*hxStripe(length(p)-.72,.12),1);
}
fragment float4 fs_second_rain(VOut in [[stage_in]],constant U& u [[buffer(0)]]) {
    float2 p=centred(in.uv,u.res);
    return float4(hxNight(p)+float3(.012,.017,.054)*exp(-abs(p.y+.48)*5.0),1);
}
fragment float4 fs_three_endings(VOut in [[stage_in]],constant U& u [[buffer(0)]]) {
    float2 p=centred(in.uv,u.res);
    return float4(hxNight(p)+float3(.038,.014,.003)*exp(-length(p)*4),1);
}
