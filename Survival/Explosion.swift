import simd

// The game clock stops during spelling and shopping, freezing each burst in place.
struct Explosion {
    static let lifetime:Float=0.78
    let center:P, floor:Float, start:Float
    let rotation=Float.random(in:0..<(2 * .pi))
    init(_ zombie:Zombie,at time:Float){
        center=zombie.pos;floor=zombie.height;start=time
    }
    func draw(at time:Float,into boxes:inout [Box]){
        let t=time-start
        guard t>=0 && t<Self.lifetime else{return}
        if t<0.16 {
            let size=1.26*(1-t/0.16)
            boxes.append(Box(center,floor+1.18,size,size,size,0xfff391,rotation+t*8,material:4,pitch:t*6))
        }
        // A ring of golden sparks expands around the impact.
        if t<0.34 {
            let phase=t/0.34
            for i in 0..<16 {
                let a=rotation+Float(i)*Float.pi/8
                let p=center+P(sin(a),cos(a))*(0.35+1.6*phase)
                let w=0.135*(1-phase)
                boxes.append(Box(p,floor+1.1+0.25*phase,w,w,0.32,0xffce39,a,material:4))
            }
        }
        let palette=[0x9bea43,0x6cc62d,0xa460ff,0xfee157,0x37d9ad,0x773beb]
        for i in 0..<32 {
            let a=rotation+Float(i)*2.39996
            let speed=1.3+Float(i*7%11)*0.32
            let rise=Float(i*13%17)*0.48-1.4
            let size=(0.15+Float(i%5)*0.054)*min(1,(Self.lifetime-t)*3.2)
            let p=center+P(sin(a),cos(a))*speed*t*(1-0.54*t)
            let initial=0.85+Float(i%4)*0.22
            let impactSpeed=sqrt(rise*rise+36*initial)
            let afterImpact=t-(rise+impactSpeed)/18
            let bounce=afterImpact>0 ? max(0,afterImpact*(0.32*impactSpeed-9*afterImpact)) : initial+rise*t-9*t*t
            let spin=t*Float(5+i%9)
            boxes.append(Box(p,floor+size+min(bounce,2.95),size,size,size,palette[i%6],a+spin,material:i%6==3 ? 4:0,pitch:spin))
        }
    }
}
