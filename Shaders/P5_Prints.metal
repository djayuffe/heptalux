// Ten kinetic prints. Work in half screen heights and filter stroke widths in screen space.
constant float3 PTBRASS = float3(.85,.43,.068);
constant float3 PTBLUE = float3(.025,.098,.54);
static float ptFill(float d) {
    float w = max(.0001, fwidth(d)*.58);
    return 1.0-smoothstep(-w,w,d);
}
static float2 ptUV(VOut v, constant U& u) { return centred(v.uv,u.res)-u.mouse*.24; }
static float2 ptUnit(float a) { return float2(cos(a),sin(a)); }
static float ptRepeat(float v) { return abs(fract(v+.5)-.5); }

// 101. The holes in the second screen change phase inside the type.
constant uchar PTWORD[6]={'S','I','G','N','A','L'};
fragment float4 fs_blind_print(VOut v [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 p=ptUV(v,u), q=p*float2(10.9,-7.4)+float2(17.5,3.5);
    int i=int(floor(q.x/6));
    float bit=i>=0 && i<6 ? glyphBit(PTWORD[clamp(i,0,5)],float2(gmod(q.x,6.0),q.y)) : 0;
    float2 a=p*35;
    float2 b=rot2(.034*sin(u.beat*PI/8))*a+float2(.48*bit+.12*u.kick,.24*cos(u.st));
    float da=length(fract(a)-.5), db=length(fract(b)-.5);
    float3 c=mix(PAPER,PTBLUE,ptFill(da-.345));
    c=mix(c,INK,ptFill(db-.35));
    float bar=abs(p.y-.68*sin(u.beat*PI/8));
    return float4(mix(c,RED*2,ptFill(bar-.014)),1);
}

// 102. Broken reflections on depth-spaced ribbons of water.
fragment float4 fs_undertow(VOut v [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 p=ptUV(v,u); p.y+=.12;
    float x=.45*sin(.2*u.st), h=.24+.19*cos(u.st*.37);
    float3 c=PAPER*(.6+.37*p.y);
    float sun=ptFill(length(p-float2(x,h))-.38);
    if(p.y<0) {
        float z=-p.y, line=floor(32*sqrt(z));
        float w=vnoise2(float2(p.x*6+u.st,line))-.5;
        float s=length(float2(p.x-x+w*(.3+z),z*.58-h));
        float band=abs(fract(32*sqrt(z))-.5);
        return float4(mix(INK,PAPER*.48+RED*1.45*(1-smoothstep(.34,.39,s)),step(band,.26+.17*w)*(.35+.62*step(s,.38)+.2*u.bass)),1);
    }
    return float4(mix(c,RED*(1.4+.35*u.lead),sun),1);
}

// 105. A commuter train lit from inside, cut by faster foreground wires.
fragment float4 fs_night_train(VOut v [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 p=ptUV(v,u); p.y+=.014*u.kick;
    float3 c=mix(ASH,PAPER,ptFill(length(p-float2(-.74,.54))-.23));
    for(int j=0;j<3;j++){
        float k=float(j), x=p.x*5+(.39+k*k*.7)*u.beat;
        float h=hash11(floor(x))*.55-.21*k;
        float window=step(.68,hash21(floor(float2(x*4,p.y*17))))*step(.22,fract(x*4))*step(.3,fract(p.y*17));
        c=mix(c,INK*(6-2*k)+PTBRASS*.48*window,ptFill(p.y-h));
    }
    float x=p.x*2.8-u.beat*2;
    float2 q=abs(float2(fract(x)-.5,p.y+.24));
    c=mix(c,INK,ptFill(abs(p.y+.26)-.34));
    float3 pane=PTBRASS*(.6+.7*hash11(floor(x)));
    pane*=1-.93*ptFill(length((q-float2(.18,0))*float2(.52,1))-.055);
    c=mix(c,pane,ptFill(max(q.x-.425,q.y-.166)));
    c+=RED*2*ptFill(abs(p.y+.505)-.018);
    float pole=ptRepeat(p.x*.46+u.beat*.84);
    return float4(mix(c,INK,ptFill(min(pole-.019,abs(p.y-.49+pole*pole*.7)-.009))),1);
}

// 106. A moving needle closes a slit. The stitch ends are attached to the banks.
fragment float4 fs_suture(VOut v [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 p=ptUV(v,u);
    float x=p.x+.24*u.beat, n=sin(u.beat*PI/8)*1.12, ahead=p.x-n;
    float width=.044+.47*smoothstep(-.65,1.0,ahead);
    float y=p.y-.18*sin(x*3)-.09*sin(x*5.4);
    float d=abs(y)-width-.039*vnoise2(float2(x*44,sign(y)));
    float3 c=mix(PAPER*(.78+.22*cos(x*3)),INK,ptFill(d));
    float t=abs(fract(x*3.5)*2-1)*2-1;
    float line=y-t*(width+.14);
    c=mix(c,RED*1.45,ptFill(max(abs(line)-.033,ahead)));
    float hole=length(float2(ptRepeat(x*7)*.14,abs(y)-width-.14));
    c=mix(c,INK,ptFill(hole-.025));
    float needle=length(float2(ahead,y-t*(width+.14)));
    return float4(c+PAPER*(1+u.arp)*ptFill(needle-.045),1);
}

// 107. The camera passes through successive punched sheets, back to front.
fragment float4 fs_vanishing_point(VOut v [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 p=ptUV(v,u);
    float3 c=PAPER*1.4;
    for(int i=18;i>=0;i--) {
        float z=float(i)+1-fract(u.beat*.75), id=floor(u.beat*.75)+float(i);
        float2 q=rot2(id*.26+.19*u.st)*(p*z*.52+.44*ptUnit(id*.54));
        float2 a=abs(q);
        float edge=max(max(a.x,a.y)-1.08,(a.x+a.y)*.707-1.27);
        float3 card=mix(INK,PAPER,.14+.74*step(.5,fract(id*.5)));
        if(gmod(id,5.0)<.5) card=RED*1.3;
        float holes=length(float2(ptRepeat(q.x*3),abs(q.y)-1.27)*float2(.333,1));
        card*=.42+.58*exp(-max(edge,0.0)*3.0);
        c=mix(c,mix(card,PAPER,z*.026),ptFill(-min(edge,holes-.061)));
    }
    return float4(c,1);
}
