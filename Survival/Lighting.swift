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
fragment float4 skyColor(Sky in [[stage_in]],constant float4 *cam [[buffer(0)]]){
    float height=in.uv.y/cam[2].w-cam[1].w;
    float3 sky=mix(float3(0.76,0.935,1),float3(0.16,0.62,1),smoothstep(-0.07,0.38,height));
    return float4(sky,1);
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
float3 lightSpace(float3 p,float2 origin){
    return float3((p.xz+float2(0.55,0.42)*p.y-origin)/36.0,0.85-p.y/40.0);
}
vertex float4 castShadow(uint id [[vertex_id]],uint i [[instance_id]],constant float4 *cam [[buffer(0)]],device const Box *boxes [[buffer(1)]]){
    if(boxes[i].style.y==4 && boxes[i].size.z<0.06)return float4(2,2,2,1);
    return float4(lightSpace(surface(boxes[i],id).world,cam[3].xy),1);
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
fragment float4 paint(Out o [[stage_in]],depth2d<float> shadows [[texture(0)]],constant float4 *cam [[buffer(0)]]){
    float3 n=normalize(o.normal),v=normalize(o.view);
    float3 sun=normalize(float3(-0.55,1,-0.42));
    float3 sp=lightSpace(o.world+n*0.035,cam[3].xy);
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
    float3 ambient=float3(0.61,0.69,0.81)+n.y*0.07;
    float3 color=col*(ambient+float3(0.51,0.43,0.31)*lit*diffuse);
    color+=lit*spec*0.26+rim*float3(0.05,0.085,0.12);
    if(o.material==3)color=mix(color,float3(0.82,0.97,1),0.18+0.45*rim+0.08*sin(o.world.y*2));
    if(o.material==4)color=col;
    float fog=smoothstep(12.0,118.0,o.dist);
    return float4(mix(color,float3(0.76,0.935,1),fog),1);
}
"""
