extension Island {
    mutating func landmarks(){
        let red=0xe53e45,cream=0xfff2d2,navy=0x223c59,wood=0xa45b30
        // The beacon marks the north end of the main road.
        let beacon=P(0,-106)
        walls.append((beacon,2.5))
        for i in 0..<6 {
            let width:Float=5-Float(i)*0.38
            blocks.append(Box(beacon,1.2+Float(i)*2.4,width,2.42,width,i%2==0 ? cream:red,radius:0.36))
        }
        blocks.append(Box(beacon+P(0,2.5),1.22,1.45,2.44,0.16,navy))
        for y:Float in [4,8.7,13.3] {
            blocks.append(Box(beacon+P(0,2.59-y*0.08),y,0.86,1.13,0.21,navy,radius:0.1))
        }
        blocks.append(Box(beacon,14.45,5,0.48,5,navy))
        blocks.append(Box(beacon,15.87,2.85,2.58,2.85,0xffdb54,radius:0.52,material:4))
        for x:Float in [-1.45,1.45] {
            for z:Float in [-1.45,1.45] {
                blocks.append(Box(beacon+P(x,z),15.87,0.22,2.55,0.22,navy))
            }
        }
        for i in 0..<4 {
            let w=4.5-Float(i)
            blocks.append(Box(beacon,17.25+Float(i)*0.45,w,0.48,w,red))
        }
        // City plaza, fountains and benches.
        for side:Float in [-1,1] {
            let plaza=P(side*10,-2)
            blocks.append(Box(plaza,0.025,11.5,0.05,11.5,0xdabda3))
            walls.append((plaza,2.38))
            blocks.append(Box(plaza,0.32,4.8,0.64,4.8,0xffe1bb,radius:0.26))
            blocks.append(Box(plaza,0.67,4.3,0.12,4.3,0x1abce8,material:2))
            blocks.append(Box(plaza,1.36,0.64,1.5,0.64,cream))
            blocks.append(Box(plaza,2,2.42,0.32,2.42,cream,radius:0.15))
            blocks.append(Box(plaza,2.23,2.18,0.18,2.18,0x33caff,material:2))
            blocks.append(Box(plaza,2.84,0.34,1.26,0.34,0x52dfff,radius:0.16))
            for dir:Float in [-1,1] {
                for cross:Float in [-1,1] {
                    blocks.append(Box(plaza+P(dir,cross),1.35,0.17,1.38,0.17,0x62ddff,radius:0.08))
                }
                let seat=plaza+P(0,dir*4.2)
                blocks.append(Box(seat,0.57,3,0.15,0.9,wood))
                blocks.append(Box(seat+P(0,dir*0.4),1.01,3,0.64,0.14,wood))
                for n:Float in [-1,0,1] {
                    walls.append((seat+P(n,0),0.48))
                    blocks.append(Box(seat+P(n,0),0.3,0.14,0.6,0.74,navy))
                }
            }
            let pole=P(2.75*side,-24+side*2.78)
            walls.append((pole,0.24))
            blocks.append(Box(pole,1.65,0.18,3.3,0.18,navy))
            blocks.append(Box(pole,3.58,0.65,1.58,0.54,navy,radius:0.09))
            for i in 0...2 {
                blocks.append(Box(pole+P(0,0.28*side),4.04-Float(i)*0.46,0.37,0.37,0.14,[red,0xffbf26,0x30ff9d][i],radius:0.07,material:4))
            }
            for j in -3...3 {
                blocks.append(Box(P(Float(j)*0.52,-24+side*3.6),0.04,0.29,0.035,1.45,cream))
            }
            // Produce stands between the two rows of village cottages.
            for i in 0...2 {
                let stall=villages[side<0 ? 0:1]+P(side*Float(i-1)*15,0)
                let color=[red,0x1eac88,0xffae25][i]
                for n:Float in [-1,0,1] {
                    walls.append((stall+P(n,0),0.66))
                    if n != 0 {blocks.append(Box(stall+P(n*1.38,0),1.27,0.14,2.54,0.14,wood))}
                }
                blocks.append(Box(stall,0.56,3.2,1.12,1.32,wood))
                for j in -3...3 {
                    let x=Float(j)*0.5
                    blocks.append(Box(stall+P(x,0),2.62,0.5,0.26,2.1,j%2==0 ? color:cream,pitch:0.13))
                    for k:Float in [-0.29,0.22] {
                        blocks.append(Box(stall+P(x*0.86,k),1.28,0.41,0.37,0.41,[0xff4535,0x87dd32,0xffab16][(j+3)/3],radius:0.18))
                    }
                }
            }
            // Fishing boats moored alongside the wooden pier.
            let boat=P(4.5*side,122)
            blocks.append(Box(boat,-0.62,2.8,1.3,5.9,side>0 ? red:0x2279d7,radius:0.61))
            blocks.append(Box(boat,0.04,2.72,0.22,5.54,cream))
            blocks.append(Box(boat,0.77,2.1,1.36,2,0x236386,material:3))
            blocks.append(Box(boat,1.52,2.5,0.2,2.46,cream))
            blocks.append(Box(boat,2.35,0.09,1.68,0.09,navy))
            blocks.append(Box(boat+P(0.48,0),2.86,0.94,0.55,0.09,red))
        }
        for i in 0..<24 {
            let z=112+Float(i)*0.55
            blocks.append(Box(P(0,z),0.05,4,0.1,0.53,i%2==0 ? 0xce8347:0xe8a663))
            if i%4==0 {
                for side:Float in [-1,1] {
                    let post=P(side*1.88,z)
                    walls.append((post,0.16))
                    blocks.append(Box(post,-0.1,0.31,2.34,0.31,wood))
                    blocks.append(Box(post,0.9,0.36,0.14,0.36,cream))
                }
            }
        }
    }
}
