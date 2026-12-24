// Analytic studies. All distances are in half screen heights unless noted.
static float2 hxDir(float a) { return float2(cos(a),sin(a)); }
static float hxStripe(float x, float w) { return exp2(-abs(x)/w); }
static float hxGrid(float x) { return abs(fract(x+.5)-.5); }
static float3 hxNight(float2 p) {
    return float3(.002,.004,.012) + float3(.009,.011,.026)*exp(-1.8*dot(p,p));
}

// 42. A kick punches a hole. At each of the five clock positions, a missing
// downstroke raises a fluted brass diaphragm instead. Read just AFTER onset.
fragment float4 fs_missing_drum(VOut in [[stage_in]], constant U& u [[buffer(0)]],
                                constant float4* hist [[buffer(2)]]) {
    float2 p = centred(in.uv,u.res) - .25*u.mouse;
    float t = u.beat, phase = fract(t), spin = .032*t;
    float3 c = hxNight(p);
    for(int j=0;j<5;j++) {
        float id = float(j), a = PI*.5 - id*TAU/5.0 + spin;
        float age = gmod(t-id,5.0);
        float fired = smoothstep(.22,.55,ago(hist,max(0.0,(age-.075)*60.0/u.bpm)).x);
        fired *= step(id,t);
        float rest = 1.0-fired;
        float2 q = rot2(-a)*(p*float2(.74,1)) - float2(.57,0);
        float r = length(q), theta = r>1e-7 ? atan2(q.y,q.x) : 0.0;
        float pulse = exp(-age*1.4), r0 = .225 + rest*(.055+.052*pulse);
        float h = r/r0;
        float flutes = 27.0*theta + 5.0*sin(h*5.0-age*1.8);
        float f = 0.5+.5*cos(flutes);
        float metal = pow(.5+.5*cos(3.0*theta+a+1.4*h+f*.7),6.0);
        float press = (h-.4*age+.03*f)*9.0;
        float3 brass = mix(float3(.7,.14,.018),float3(1,.66,.23),metal);
        float3 steel = float3(.07,.55,1);
        float inside = 1.0-smoothstep(.97,1.0,h);
        float3 face = rest*brass*(.05+.45*metal+.14*f + (.2+1.4*pulse)*hxStripe(hxGrid(press),.06));
        face += steel*(.15+fired*2.1)*hxStripe(h-1.0,.018);
        c = mix(c,face,inside);
        c += mix(brass,steel,fired)*(.8+2.0*pulse)*hxStripe(h-1.0,.009);
        c += brass*rest*pulse*hxStripe(h-age*1.6,.046);
        c += steel*(.1+fired)*hxStripe(h-1.09,.006)*(0.2+.8*step(.52,f));
    }
    float a = (dot(p,p)>1e-12 ? atan2(p.y,p.x*.74) : 0.0)-spin;
    float hand = pow(max(cos(a-PI*.5+t*TAU/5.0),0.0),120.0);
    float r = length(p*float2(.74,1));
    c += float3(.65,.81,1)*((.14+hand*3.0)*hxStripe(r-.937,.004)
        + (.18+u.arp)*hxStripe(r-.125-.022*phase,.009) + .003/(.002+r*r));
    return float4(c,1);
}

// 44. Shoot two tides at the same relief. Only the symmetric difference of
// their flood maps becomes land. Where the shores meet, it has zero width.
fragment float4 fs_third_shore(VOut in [[stage_in]], constant U& u [[buffer(0)]],
                              constant float4* hist [[buffer(2)]]) {
    float2 p = centred(in.uv,u.res);
    float2 q = rot2(.14*sin(u.st*.18))*(p+u.mouse*.43);
    q.y *= 1.65;
    float t = u.st*.32;
    float2 a = q-float2(-.88,.36*sin(t)), b = q-float2(.82,.48*cos(1.3*t));
    float ra = length(a), rb = length(b);
    float terrain = fbm3(float3(q*2.1,t*.21))-.48;
    float left = terrain+.23*cos(7*ra-t*4.0)+.08*sin(3*q.y+t)+.16*ago(hist,ra*.9).x;
    float right = terrain+.23*sin(6*rb-t*3.0)+.14*cos(4*q.x-t)+.18*ago(hist,rb*.8).z;
    float d = min(abs(left),abs(right));
    float dry = smoothstep(-.002,.002,-left*right);
    float3 pigment = left>right ? float3(.08,.83,.71) : float3(.98,.32,.105);
    float ridge = hxGrid(d*23.0+.21*sin(u.st));
    float3 n = normalize(float3(-dfdx(d),-dfdy(d),3.0/u.res.y));
    float shade = .5+.5*dot(n,normalize(float3(-.7,-.6,.3)));
    float3 c = hxNight(p) + float3(.006,.024,.048)*terrain;
    c += dry*pigment*(.045+.40*shade*shade+hxStripe(ridge,.085)*(.22+.44*shade));
    c += float3(.68,.95,1)*hxStripe(d,.0045)*(.75+.5*u.arp);
    c += float3(1,.56,.14)*hxStripe(abs(left)+abs(right),.024)*3.8;
    return float4(c,1);
}

// 45. Compare the commutator of two sinusoidal shears to a sheet left untouched.
// A,B,-B,-A cancels. A,B,-A,-B grows folds, even with exactly zero net commands.
static float2 hxUndo(float2 q,float a,float b) {
    q.x += a*sin(3*q.y);
    q.y += b*sin(3*q.x);
    q.x -= a*sin(3*q.y);
    q.y -= b*sin(3*q.x);
    return q;
}
fragment float4 fs_after_the_undo(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 p = centred(in.uv,u.res);
    float2 q = rot2(.3*sin(.13*u.st)+u.mouse.x)*(p+u.mouse.y*.4);
    float bar = u.beat/4, turn = sin(PI*fract(bar*.25));
    float A = turn*turn*(.46+.06*u.kick), B = .36+.08*sin(u.st*.4)+.025*u.snare;
    float3 c = hxNight(p);
    for(int i=0;i<4;i++) {
        float2 next = hxUndo(q,A,B);
        float delta = length(next-q);
        float time = float(i)*.19+u.st*.14;
        float stripe = next.y*11+time;
        float px = max(.005,fwidth(stripe));
        float h = hxGrid(stripe);
        float3 dye = mix(float3(.11,.035,.9),float3(1,.065,.22),smoothstep(-.25,.25,next.x-q.x));
        float glint = pow(.5+.5*cos(8.0*next.x-u.st*1.7),9.0);
        c += (.18+delta*1.5)*dye*(.15+glint)*hxStripe(h,max(.042,px*.56))*min(1.0,.14/px);
        c += (.08+.45*glint)*float3(.55,.78,1)*hxStripe(hxGrid(next.x*2.0),.013);
        q = next;
    }
    return float4(c,1);
}

// 46. A letter gets descendants exclusively on the unprinted side of its boundary.
// The index of a child depends on the address of the preceding blank.
constant uchar hxWild[7] = {'U','N','T','A','M','E','D'};
fragment float4 fs_wild_type(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 p = centred(in.uv,u.res);
    float turn = smoothstep(.13, .98, .5-.5*cos(u.beat*TAU/16.0));
    float2 pivot = float2(.018,.119) + u.mouse*.13;
    p = p*exp(-3.65*turn)+pivot*turn;
    float2 q = float2(p.x*2.17+3.5, .5-p.y*1.21);
    float3 c = hxNight(p);
    int letter = int(clamp(floor(q.x),0.0,6.0));
    if(any(q<0.0) || q.x>=7.0 || q.y>=1.0) return float4(c,1);
    q = fract(q);
    float size = u.res.y*exp(3.65*turn)/28.0;
    for(int layer=0;layer<4;layer++) {
        float2 cell = q*float2(6,8);
        float2 box = floor(cell);
        q = fract(cell);
        float edge = max(abs(q.x-.5),abs(q.y-.5));
        float depth = float(layer);
        if(glyphBit(hxWild[letter],box)>.5) {
            float3 dye = layer==0 ? float3(.69,.85,.93) : layer==1 ? float3(.78,.085,.012) :
                         layer==2 ? float3(.025,.34,.62) : float3(.87,.46,.09);
            float trim = 1-smoothstep(.42,.5,edge);
            float lit = .5+.5*cos(TAU*(.13*float(letter)+.43*q.y+.25*depth-u.beat*.25));
            if(layer>0) dye*=.24+.76*turn;
            c += dye*mix(.11,trim*(.16+.95*lit+.23*u.arp+.32*u.kick),smoothstep(.45,2.4,size));
            c += dye*hxStripe(edge-.4,.018)*(.5+u.hat)*smoothstep(1.5,4.0,size);
            break;
        }
        letter = (letter+int(box.x)+3*int(box.y)+1+int(u.chord))%7;
        size /= 7;
    }
    return float4(c,1);
}

// 48. Seven transmitters. A ridge marks a change of the median arrival's
// identity. The nearest and farthest voices never get to decide the boundary.
fragment float4 fs_quorum(VOut in [[stage_in]], constant U& u [[buffer(0)]],
                         constant float4* hist [[buffer(2)]]) {
    float2 p = centred(in.uv,u.res);
    float3 c = hxNight(p);
    float2 order[7];
    for(int j=0;j<7;j++) {
        float k=float(j), a=k*TAU/7.0+u.st*.12+u.mouse.x;
        float2 pos = hxDir(a)*float2(1.35,.77)*(.77+.24*sin(k*2.7+u.st*.53));
        pos += .11*hxDir(k+u.beat*.51)+u.mouse.y*.23;
        float d=length(p-pos);
        float delay=ago(hist,k*.31).x*.18;
        float2 cur=float2(d+.1*cos(k*4+u.st*.7)+delay,k);
        for(int m=0;m<j;m++) {
            float2 prior=order[m];
            bool first=cur.x<prior.x;
            order[m]=first ? cur : prior;
            cur=first ? prior : cur;
        }
        order[j]=cur;
        c += float3(1,.82,.38)*(.0003+delay*.004)/(.00018+d*d);
    }
    float2 mid=order[3];
    float margin=min(mid.x-order[2].x,order[4].x-mid.x);
    float age=mid.x*9-u.beat*.5, w=hxGrid(age);
    float3 hue=cosPal(mid.y/7.0+.06,float3(.14,.46,.62));
    float beam=pow(.5+.5*cos(TAU*age),5.0);
    c += hue*hue*(.04+.28*beam+.95*hxStripe(w,.04))*(.33+margin*4);
    c += float3(.76,.91,1)*hxStripe(margin,.004)*(.38+.6*beam+u.arp);
    c += float3(1,.23,.09)*hxStripe(order[4].x-order[2].x,.026)*1.6;
    return float4(c,1);
}

// 49. A harp with no strings. For disjoint discs the unique shortest segment
// shrinks to zero at tangency. Through overlap it becomes the common chord.
// One GPU thread per pair per shutter instant. 9 * 16 + 36 * 48 = 1872 bytes.
struct HxString { float4 ends, normal, bounds; };
struct HxHarp { float4 discs[9]; HxString strings[36]; };
static float3 hxDisc(int j, constant U& u) {
    float k=float(j), a=k*TAU/9.0 + u.st*.19;
    float b=3.0*a + .9*sin(u.beat*.46)+u.mouse.x;
    float2 p=float2(1.1,.57)*hxDir(a)+.27*hxDir(b)+.16*u.mouse;
    return float3(p,.26+.11*cos(k*4.0+u.beat*PI/3.0)+.055*u.kick);
}
kernel void harp_setup(constant U* samples [[buffer(0)]], device uchar* dst [[buffer(1)]],
                        uint2 g [[thread_position_in_grid]]) {
    constant U& u=samples[g.y];
    device HxHarp& harp=*reinterpret_cast<device HxHarp*>(dst+2048*g.y);
    if(g.x<9) harp.discs[g.x]=float4(hxDisc(int(g.x),u),0);
    int j=1;
    while(j*(j+1)/2<=int(g.x)) j++;
    int i=int(g.x)-j*(j-1)/2;
    float3 a=hxDisc(i,u), b=hxDisc(j,u);
    float2 delta=b.xy-a.xy;
    float L=length(delta), gap=L-a.z-b.z;
    device HxString& str=harp.strings[g.x];
    if(gap>=.52 || L<=abs(a.z-b.z)) { str=HxString{float4(0),float4(0),float4(0)}; return; }
    float2 dir=delta/L, n=float2(-dir.y,dir.x);
    float2 A=a.xy+a.z*dir, B=b.xy-b.z*dir;
    if(gap<0) {
        float x=(L*L+a.z*a.z-b.z*b.z)/(2*L);
        float2 mid=a.xy+x*dir, offset=n*sqrt(max(0.0,a.z*a.z-x*x));
        A=mid-offset; B=mid+offset;
    }
    float power=(.35+2.4*exp(-abs(gap)*7.0))*(1-smoothstep(.30,.52,gap));
    str.ends=float4(A,B);
    str.normal=float4((gap<0 ? dir : n)*(.022*u.arp*sin(23*u.st+float(i))),
                      1.0/max(1e-8,dot(B-A,B-A)),gap<0 ? -power : power);
    str.bounds=float4(min(A,B)-.21,max(A,B)+.21);
}
fragment float4 fs_near_miss(VOut in [[stage_in]], constant U& u [[buffer(0)]],
                             constant HxHarp& harp [[buffer(5)]]) {
    float2 p=centred(in.uv,u.res);
    float3 c=hxNight(p);
    for(int j=0;j<9;j++) {
        float3 disc=harp.discs[j].xyz;
        float d=length(p-disc.xy)/disc.z;
        c+=float3(.024,.12,.3)*(.54*hxStripe(d-1,.025)+.18*smoothstep(.45,1.0,d)*step(d,1.0));
    }
    for(int i=0;i<36;i++) {
        constant HxString& str=harp.strings[i];
        if(str.normal.w==0 || any(p<str.bounds.xy) || any(p>str.bounds.zw)) continue;
        float2 a=p-str.ends.xy, b=p-str.ends.zw, path=a-b;
        float place=saturate(dot(a,path)*str.normal.z);
        float d=length(a-path*place-str.normal.xy*sin(PI*place));
        float tip2=min(dot(a,a),dot(b,b));
        float3 hue=str.normal.w<0 ? float3(1,.32,.045) : float3(.06,.55,.94);
        float fade=1-smoothstep(.14,.20,d);
        c+=fade*abs(str.normal.w)*(hue*(hxStripe(d,.003)+.12*hxStripe(d,.03))
                                   +(hue+.18)*.00004/(.000024+tip2));
    }
    return float4(c,1);
}

// 50. A buried bell sends an expanding sphere upward. Its cross section at
// a given stratum has radius sqrt(R*R - dz*dz). Stack the survey plates.
fragment float4 fs_buried_bells(VOut in [[stage_in]], constant U& u [[buffer(0)]],
                               constant float4* hist [[buffer(2)]]) {
    float2 p=centred(in.uv,u.res);
    float an=u.st*.22+u.mouse.x*2;
    float tilt=.48+.19*cos(u.st*.21)+.16*u.mouse.y;
    float3 c=hxNight(p);
    for(int l=0;l<23;l++) {
        float z=float(l)/22, h=z-.5;
        float2 q=rot2(an)*float2(p.x*1.035,(p.y*1.13-h*1.22)/max(.2,tilt));
        float border=max(abs(q.x)*.84,abs(q.y));
        if(border>1.045)continue;
        float3 layer=float3(.012,.034,.07)*hxStripe(border-1.0,.012);
        float grain=hash21(floor(q*120));
        for(int k=0;k<3;k++) {
            float f=float(k);
            float2 pos=.63*hxDir(f*TAU/3+1.2);
            float dist=length(float3(q-pos,z+.18+.14*f));
            float4 s=ago(hist,dist*1.07);
            float hit=k==0 ? s.x : k==1 ? s.y : s.z;
            float3 pigment=k==0 ? float3(.99,.25,.035) : k==1 ? float3(.08,.83,1) : float3(.42,.11,1);
            layer+=pigment*(.13+.87*grain)*(hit*hit*hit)*(.4+.8*z);
        }
        c+=layer*(1.0-smoothstep(1.0,1.045,border));
    }
    return float4(c,1);
}
