import simd

// One revolution per five minutes of active play. Keep celestial motion and
// shadow projection in the same frame data for both platforms.
struct Daylight {
    static let period=Tuning.dayLength
    let sun,shadow,moon:V
    init(_ seconds:Float){
        let phase=seconds.truncatingRemainder(dividingBy:Self.period)*(2*Float.pi/Self.period)
        let h=sin(phase), east=cos(phase)
        let day=smoothProgress((h+0.26)/0.62)
        let twilight=1-smoothProgress(abs(h)/0.45)
        let lamps=1-smoothProgress((h+0.16)/0.33)
        let solar=normalize(SIMD3<Float>(east,h,-0.36))
        let lunar=normalize(SIMD3<Float>(-east,-0.21*h,-0.94))
        sun=V(solar,day)
        moon=V(lunar,lamps)
        // Limit the length of shadows at the horizon. Crossfade at dusk.
        let sunSlope=P(-east,0.36)/max(0.55,h)
        let moonSlope=P(east,0.94)/1.35
        let slope=moonSlope+(sunSlope-moonSlope)*day
        shadow=V(slope.x,slope.y,twilight,h)
    }
}

// The main avenue has one row of lamps on each side. Index those and the
// aligned building footprints by terrain tile once, rather than searching
// every light for every pixel.
struct LightGrid {
    static let half=60, width=2*half+1
    static let streetRadius:Float=5.9
    struct Cell {
        var room=V.zero,ceiling=V.zero,left=V.zero,right=V.zero
    }
    var cells=Array(repeating:Cell(),count:width*width)
    static func index(_ p:P)->Int {
        let x=Int(floor(p.x/Island.tileSize+0.5))+half
        let z=Int(floor(p.y/Island.tileSize+0.5))+half
        return z*width+x
    }
    init(_ world:Island){
        for house in world.buildings {
            for center in house.lightingCenters {
                let light=center+house.vector(Building.lightOffset)
                // Village centres can fall halfway between tile centres.
                let corner=P(repeating:house.office ? 6.72:5.76)
                let first=Self.index(center-corner),last=Self.index(center+corner)
                for row in (first/Self.width)...(last/Self.width) {
                    for column in (first%Self.width)...(last%Self.width) {
                        let i=row*Self.width+column
                        if house.use == .church || house.use == .mansion {
                            let tile=P(Float(column-Self.half),Float(row-Self.half))*Island.tileSize
                            guard house.contains(tile,margin:1.9) else{continue}
                            let old=cells[i].room
                            if old.z>0 && length_squared(tile-P(old.x,old.y))<=length_squared(tile-center) {continue}
                        }
                        cells[i].room=V(center.x,center.y,house.roof,house.office ? 1:0)
                        cells[i].ceiling=V(light.x,house.storeyHeight-Building.lightInset,light.y,house.storeyHeight)
                    }
                }
            }
        }
        for lamp in world.streetLights {
            for x in -2...2 {
                for z in -1...1 {
                    let i=Self.index(P(lamp.x,lamp.z)+P(Float(x),Float(z))*Island.tileSize)
                    if lamp.x<0 {cells[i].left=lamp} else {cells[i].right=lamp}
                }
            }
        }
    }
}

let shader="""
#include <metal_stdlib>
using namespace metal;
struct Box {float4 center,size,style;};
struct Out {float4 pos [[position]];float3 world,normal,color,view;float dist,material,time;};
struct Sky {float4 pos [[position]];float2 uv;};
vertex Sky skyVertex(uint id [[vertex_id]]){
    float2 v=float2(id==1?3:-1,id==2?3:-1);
    return {float4(v,0.99999,1),v};
}
float hashCell(float2 p){
    float3 q=fract(p.xyx*float3(0.1031,0.1030,0.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float3 horizon(float3 ray,constant float4 *cam){
    float3 base=mix(float3(0.088,0.15,0.31),float3(0.76,0.935,1),cam[4].w);
    float toward=saturate(dot(ray,cam[4].xyz));
    float3 dusk=mix(float3(0.78,0.36,0.59),float3(1,0.73,0.32),toward*toward);
    return mix(base,dusk,cam[5].z);
}
// Approximate light scattered through sea mist at the closest point between
// the viewing ray and the finite beam. Stop at the first visible surface.
float3 beaconMist(float3 ray,float depth,constant float4 *cam){
    float3 axis=cam[10].xyz,delta=cam[9].xyz-cam[0].xyz;
    float c=dot(ray,axis),along=dot(delta,ray);
    float t=clamp((along-c*dot(delta,axis))/max(0.0001,1-c*c),0.0,depth);
    float3 p=ray*t-delta;
    float d=dot(p,axis);
    float width=0.72+max(0.0,d)*0.085;
    float radius=length(p-axis*d)/width;
    float shaft=(1-smoothstep(0.12,1.0,radius))*smoothstep(0.5,2.5,d);
    shaft*=(1-smoothstep(12.0,cam[9].w,d))*smoothstep(0.0,2.0,t);
    float halo=length(ray*clamp(along,0.0,depth)-delta);
    return float3(1,0.89,0.58)*cam[10].w*(0.52*shaft+0.72*exp(-halo*0.72));
}
fragment float4 skyColor(Sky in [[stage_in]],constant float4 *cam [[buffer(0)]]){
    if(cam[3].w>0.5)return float4(0.025,0.09,0.11,1);
    float tilt=cam[1].w, level=sqrt(1-tilt*tilt);
    float2 screen=in.uv*float2(cam[0].w,1)/cam[2].w;
    float3 ray=normalize(cam[1].xyz*screen.x+cam[2].xyz*(level+tilt*screen.y)+float3(0,screen.y*level-tilt,0));
    float day=cam[4].w, dusk=cam[5].z, h=max(ray.y,0.0);
    float3 high=mix(float3(0.017,0.027,0.115),float3(0.12,0.54,0.98),day);
    high=mix(high,float3(0.19,0.12,0.43),dusk);
    float3 band=mix(float3(0.055,0.088,0.22),float3(0.42,0.77,1),day);
    band=mix(band,float3(0.95,0.37,0.48),dusk);
    float3 sky=mix(horizon(ray,cam),band,smoothstep(0.0,0.135,h));
    sky=mix(sky,high,smoothstep(0.06,0.46,h));
    float sunDist=length(ray-cam[4].xyz);
    float moonDist=length(ray-cam[6].xyz);
    float sunrise=smoothstep(-0.16,0.02,cam[5].w);
    sky+=float3(1,0.59,0.19)*exp(-sunDist*5.5)*(0.44+0.54*dusk)*sunrise;
    sky=mix(sky,float3(1,0.98,0.79),1-smoothstep(0.052,0.055,sunDist));
    if(day<1 && h>0){
        // Project star cells onto a dome so stars stay fixed while turning.
        float2 stars=ray.xz/(1+h)*155;
        float seed=hashCell(floor(stars));
        float sparkle=0.78+0.22*sin(cam[3].z*1.7+seed*360);
        float point=1-smoothstep(0.025,0.16,length(fract(stars)-0.5));
        sky+=float3(0.82,0.89,1)*point*step(0.956,seed)*sparkle*(1-day)*smoothstep(0.02,0.15,h);
        sky+=float3(0.44,0.66,1)*exp(-moonDist*10)*cam[6].w;
        sky=mix(sky,float3(0.91,0.97,1),cam[6].w*(1-smoothstep(0.04,0.043,moonDist)));
    }
    return float4(sky+beaconMist(ray,320.0,cam),1);
}
float2 rotateXZ(float2 p,float a){
    return float2(cos(a)*p.x-sin(a)*p.y,sin(a)*p.x+cos(a)*p.y);
}
struct Point {float3 world,normal;};
Point surface(Box b,uint id){
    // A rounded primitive has four intervals per axis, with a tangent at each edge.
    bool rounded=b.style.x>0;
    int cell=id/6, face=rounded?cell/16:cell, axis=face/2;
    int corners[]={0,1,2,2,1,3};
    int k=corners[id%6];
    float3 v=0,n=0;
    v[axis]=n[axis]=face%2?1:-1;
    v[(axis+1)%3]=rounded ? (cell%4+(k&1))*0.5-1 : (k&1)*2-1;
    v[(axis+2)%3]=rounded ? ((cell/4)%4+(k>>1))*0.5-1 : (k>>1)*2-1;
    float3 extent=b.size.xyz*0.5;
    if(rounded){
        float radius=min(b.style.x,min(extent.x,min(extent.y,extent.z)));
        n=normalize(v);
        v=sign(v)*(extent-radius)+radius*n;
    }else v*=extent;
    if(b.style.z!=0){
        v.yz=rotateXZ(v.yz,b.style.z);
        n.yz=rotateXZ(n.yz,b.style.z);
    }
    v.xz=rotateXZ(v.xz,b.center.w);
    n.xz=rotateXZ(n.xz,b.center.w);
    return {v+b.center.xyz,n};
}
float3 lightSpace(float3 p,float2 origin,float2 slope){
    return float3((p.xz+slope*p.y-origin)/36.0,0.85-p.y/40.0);
}
vertex float4 castShadow(uint id [[vertex_id]],uint i [[instance_id]],constant float4 *cam [[buffer(0)]],device const Box *boxes [[buffer(1)]]){
    if(boxes[i].style.y==4 && boxes[i].size.z<0.06)return float4(2,2,2,1);
    return float4(lightSpace(surface(boxes[i],id).world,cam[3].xy,cam[5].xy),1);
}
vertex Out drawBox(uint id [[vertex_id]],uint i [[instance_id]],constant float4 *cam [[buffer(0)]],device const Box *boxes [[buffer(1)]]){
    Box b=boxes[i];
    Point pt=surface(b,id);
    Out o;
    o.world=pt.world;o.normal=pt.normal;
    float3 p=pt.world-cam[0].xyz;
    float x=dot(p,cam[1].xyz),z=dot(p,cam[2].xyz);
    float tilt=cam[1].w,level=sqrt(1.0-tilt*tilt),zoom=cam[2].w;
    float d=z*level-p.y*tilt;
    o.pos=float4(x*zoom/cam[0].w,(p.y*level+z*tilt)*zoom,(d-0.06)*1.00025,d);
    uint rgb=uint(b.size.w);
    o.color=float3(rgb>>16,(rgb>>8)&255,rgb&255)/255.0;
    o.dist=d;o.view=-p;o.material=b.style.y;o.time=cam[3].z;
    return o;
}
struct LightCell {float4 room,ceiling,left,right;};
float3 streetLight(float4 lamp,float3 p,float3 n,float3 col){
    float3 delta=lamp.xyz-p;
    if(lamp.w==0 || delta.y<=0)return float3(0);
    float radius=length(delta.xz);
    float3 L=delta/max(length(delta),0.001);
    float cone=smoothstep(0.40,0.89,L.y);
    float pool=1-smoothstep(0.65,lamp.w,radius);
    float diffuse=0.16+0.84*saturate(dot(n,L));
    return float3(1,0.78,0.44)*(col+0.13)*pool*cone*diffuse*1.65;
}
float3 localLighting(device const LightCell *grid,float3 p,float3 n,float3 col){
    int2 tile=int2(floor(p.xz/\(Island.tileSize)+0.5));
    if(any(abs(tile)>\(LightGrid.half)))return float3(0);
    int index=(tile.y+\(LightGrid.half))*\(LightGrid.width)+tile.x+\(LightGrid.half);
    device const LightCell &cell=grid[index];
    float4 room=cell.room;
    if(p.y>=0 && p.y<room.z && all(abs(p.xz-room.xy)<(room.w>0.5 ? 6.72:5.76))){
        // Use the ceiling of the current storey, never a light across a slab.
        float4 lamp=cell.ceiling;
        float3 delta=lamp.xyz-p;
        delta.y+=floor(p.y/lamp.w)*lamp.w;
        float distance2=dot(delta,delta);
        float facing=saturate(dot(n,delta*rsqrt(max(distance2,0.01))));
        float3 tint=mix(float3(1,0.80,0.55),float3(0.94,0.96,1),room.w);
        float direct=(0.15+0.85*facing)/(1+0.035*distance2);
        return tint*(col+0.06)*(0.31+1.05*direct);
    }
    if(p.y<3.8 && abs(p.x)<9.5)
        return streetLight(cell.left,p,n,col)+streetLight(cell.right,p,n,col);
    return float3(0);
}
// The four banks share a beam profile, reflected across the two pitch axes.
float3 stadiumLighting(float3 p,float3 n,float3 col,float4 layoutData,float4 aim){
    float2 localPos=p.xz-layoutData.xy;
    if(any(abs(localPos)>layoutData.zw) || p.y>=aim.w || p.y<0) return float3(0);
    float power=0;
    for(int i=0;i<4;i++){
        float2 side=float2((i&1)?1.0:-1.0,(i&2)?1.0:-1.0);
        float2 d=localPos-side*layoutData.zw;
        float3 ray=float3(d.x,p.y-aim.w,d.y);
        float r2=max(dot(ray,ray),0.01);
        ray*=rsqrt(r2);
        float3 axis=aim.xyz*float3(side.x,1,side.y);
        float beam=smoothstep(0.66,0.91,dot(ray,axis));
        power+=beam*(0.18+0.82*saturate(dot(n,-ray)))/(1.0+r2/1100.0);
    }
    return float3(0.91,0.97,1.0)*(col+0.045)*min(power,1.3)*0.88;
}
fragment float4 paint(Out o [[stage_in]],device const LightCell *grid [[buffer(1)]],depth2d<float> shadows [[texture(0)]],texture2d<float> swimMask [[texture(1)]],constant float4 *cam [[buffer(0)]]){
    float3 n=normalize(o.normal),v=normalize(o.view);
    float day=cam[4].w, dusk=cam[5].z, lamps=cam[6].w;
    float3 sun=normalize(float3(-cam[5].x,1,-cam[5].y));
    float3 sp=lightSpace(o.world+n*0.035,cam[3].xy,cam[5].xy);
    float2 uv=sp.xy*float2(0.5,-0.5)+0.5;
    constexpr sampler samp(coord::normalized,filter::linear,address::clamp_to_edge,compare_func::less_equal);
    float border=max(abs(sp.x),abs(sp.y));
    float lit=1;
    if(border<0.99){
        // Pair the four contributing texels on each axis. Linear comparison
        // filtering reproduces the 3x3 average with four samples instead of nine.
        float2 f=fract(uv*2048.0-0.5);
        float2 lo=2.0-f,hi=1.0+f;
        float2 a=uv+(-1.0+1.0/lo-f)/2048.0;
        float2 b=uv+(1.0+f/hi-f)/2048.0;
        float ref=sp.z-0.0011;
        float sum=lo.x*lo.y*shadows.sample_compare(samp,a,ref)
                 +hi.x*lo.y*shadows.sample_compare(samp,float2(b.x,a.y),ref)
                 +lo.x*hi.y*shadows.sample_compare(samp,float2(a.x,b.y),ref)
                 +hi.x*hi.y*shadows.sample_compare(samp,b,ref);
        lit=mix(sum/9.0,1.0,smoothstep(0.85,0.99,border));
    }
    float3 col=o.color;
    float2 p=o.world.xz;
    if(o.material==1){
        // Moulded studs on grass, fading out before they alias.
        float2 cell=fract(p*2)-0.5;
        float ring=smoothstep(0.15,0.19,length(cell))*(1-smoothstep(0.19,0.23,length(cell)));
        col*=1+ring*cell.y*0.85*(1-smoothstep(5.0,16.0,o.dist));
    }
    if(o.material==2){
        float wave=sin(p.y*4+sin(p.x*1.7+o.time)+o.time*1.5);
        col+=0.19*smoothstep(0.86,1.0,wave)*smoothstep(0.2,1.0,sin(p.x*2.3+p.y));
    }
    float diffuse=max(dot(n,sun),0.0);
    float spec=pow(saturate(dot(n,normalize(v+sun))),36.0);
    float rim=pow(1-saturate(dot(v,n)),3.0);
    float3 ambient=mix(float3(0.26,0.34,0.55),float3(0.61,0.69,0.81),day)+n.y*0.06;
    float3 key=mix(float3(0.21,0.31,0.49),float3(0.51,0.43,0.31),day);
    key=mix(key,float3(0.79,0.36,0.16),dusk);
    float3 color=col*(ambient+key*lit*diffuse);
    color+=lit*spec*key*0.53+rim*float3(0.05,0.085,0.12);
    if(o.material==3 || o.material==5){
        color=mix(color,float3(0.82,0.97,1),0.18+0.45*rim+0.08*sin(o.world.y*2));
        if(o.material==5){
            float room=hashCell(floor(o.world.xz/3)+floor(o.world.y/4.5)*17);
            float3 bulb=mix(float3(1,0.64,0.24),float3(1,0.94,0.68),room);
            color=mix(color,bulb*(0.84+0.16*room),smoothstep(0.0,0.65,lamps-0.3*room));
        }
    }
    if(o.material==6){
        color=mix(ambient*0.48,float3(1),day);
        color=mix(color,mix(float3(1,0.49,0.39),float3(0.51,0.3,0.58),saturate(n.y+0.4)),dusk);
    }
    if(lamps>0 && o.material!=6){
        float3 delta=o.world-cam[7].xyz;
        float range=length(delta);
        float3 beam=delta/max(range,0.001);
        float cone=dot(beam,cam[8].xyz);
        float strength=(0.36*smoothstep(0.82,0.956,cone)+0.64*smoothstep(0.94,0.995,cone));
        strength*=smoothstep(0.3,1.0,range)*(1-smoothstep(5.0,24.0,range));
        color+=lamps*strength*(0.48+0.52*saturate(dot(n,-beam)))*(col+0.16)*float3(1.15,1.03,0.73);
    }
    if(cam[3].w>0.5) {
        float light=0.54+0.32*max(0.0,dot(n,v))+0.12*cos(o.world.x*1.57)*cos(o.world.z*1.57);
        color=col*light;
        if(o.material==4)color=col*1.4;
        return float4(mix(color,float3(0.025,0.09,0.11),smoothstep(4.0,38.0,o.dist)),1);
    }
    if(lamps>0 && o.material!=6){
        color+=lamps*localLighting(grid,o.world,n,col);
        color+=lamps*stadiumLighting(o.world,n,col,cam[11],cam[12]);
    }
    if(o.material==4)color=col;
    if(o.material==7)color=mix(color,float3(1,0.97,0.76),lamps);
    float3 haze=horizon(-v,cam);
    float fog=smoothstep(12.0,118.0,o.dist);
    if(o.material==9){
        color=mix(color,float3(1.12,1.16,1.2),lamps);
        fog*=1-0.85*lamps;
    }
    if(o.material==5)fog*=1-0.45*lamps;
    if(o.material==2 && n.y>0.9){
        float wave=sin(p.y*3.2+sin(p.x*1.7+o.time)+o.time*1.5);
        float3 reflection=reflect(-v,n);
        float sunPath=length(reflection-cam[4].xyz);
        float moonPath=length(reflection-cam[6].xyz);
        float glitter=0.35+0.65*smoothstep(-0.3,0.9,wave);
        color=mix(color,haze,0.38+rim*0.34);
        if(o.world.y<0.0){
            constexpr sampler coast(coord::normalized,filter::linear,address::clamp_to_edge);
            float safe=swimMask.sample(coast,0.5+p*(2.0/float(swimMask.get_width())),level(0)).r;
            color=mix(color*float3(0.22,0.38,0.72),color,safe);
        }
        color+=glitter*(float3(1,0.65,0.27)*exp(-sunPath*9)*day*2+float3(0.53,0.8,1)*exp(-moonPath*8)*lamps);
        fog*=0.48;
    }
    float3 fromLamp=o.world-cam[9].xyz;
    float reach=length(fromLamp);
    float3 direction=fromLamp/max(0.001,reach);
    float cone=smoothstep(0.991,0.999,dot(direction,cam[10].xyz));
    float intensity=cam[10].w*cone*(1-smoothstep(45.0,cam[9].w,reach));
    color+=float3(1,0.91,0.64)*intensity*(0.38+0.8*saturate(dot(n,-direction)));
    if(o.material==8){
        float flash=pow(saturate(dot(v,cam[10].xyz)),26.0);
        color=mix(col,float3(1,0.99,0.81),lamps)+flash*cam[10].w;
        fog*=1-0.9*lamps;
    }
    return float4(mix(color,haze,fog)+beaconMist(-v,length(o.view),cam),1);
}
"""
