import simd

// The innermost towers always face each other across the avenue.
// Put both platforms on the rear landing, clear of the stair opening.
struct ZipLine {
    static let boarding:Float=0.7, landing:Float=0.45
    let start,end:P
    let from,to:Float
    var reversed:ZipLine {ZipLine(start:end,end:start,from:to,to:from)}
    var span:Float {length(end-start)}
    var duration:Float {hypot(span,to-from)/11}
    var lift:Float {1.25+abs(to-from)*1.6/span}
    var cableHeight:Float {lift+2.75}
}

extension Island {
    mutating func connectRoofs(){
        for west in buildings where west.center.x == -12 && west.floors>1 {
            guard let east=buildings.first(where:{$0.center==west.center+P(24,0)}) else{continue}
            let line=ZipLine(start:west.center+P(4.8,-4.3),end:east.center+P(-4.8,-4.3),from:west.roof,to:east.roof)
            guard line.from != line.to else {continue}
            // Draw west to east, but store the ride from the higher platform.
            lines.append(line.from>line.to ? line:line.reversed)
            let h=line.cableHeight
            for end in [line,line.reversed] {
                let p=end.start,y=end.from
                blocks.append(Box(p,y+0.04,1.8,0.08,1.7,0xffbe23,material:4))
                for side:Float in [-1,1] {
                    let foot=p+P(0,side*0.94)
                    blocks.append(Box(foot,y+h/2,0.16,h,0.16,0x174760))
                    blocks.append(Box(foot,y+1,0.2,0.6,0.2,0xffbf16,material:4))
                }
                blocks.append(Box(p,y+h,0.35,0.35,2.2,0x12e2c1,material:4))
            }
            let rise=line.to-line.from
            blocks.append(Box((line.start+line.end)/2,(line.from+line.to)/2+h,
                              0.12,0.12,hypot(line.span,rise),0xffbd20,-Float.pi/2,
                              material:4,pitch:-atan2(rise,line.span)))
        }
    }
}

extension Game {
    var nearbyLine:ZipLine? {
        guard ride==nil,jumpHeight==0,verticalSpeed==0 else{return nil}
        for line in world.lines where line.from>line.to {
            if ground==line.from && length(pos-line.start)<2 {return line}
        }
        return nil
    }
    func zip(){
        guard mode == .play,let line=nearbyLine else{return}
        ride=line;rideTime=0;boardingOrigin=pos
        let heading:Float=line.end.x>line.start.x ? .pi/2 : -.pi/2
        boardingTurn=atan2(sin(heading-yaw),cos(heading-yaw))
        boardingScope=scoped ? scopePitch:nil
        scoped=false
    }
    func advanceRide(_ line:ZipLine,_ dt:Float){
        let boarding=ZipLine.boarding,landing=ZipLine.landing
        let previous=smoothProgress(rideTime/boarding)
        rideTime+=dt
        let progress=smoothProgress(rideTime/boarding)
        // Add only this frame's turn so manual aiming remains responsive.
        yaw+=boardingTurn*(progress-previous)
        let t=smoothProgress((rideTime-boarding)/line.duration)
        let finish=boarding+line.duration+landing
        let lift=progress*smoothProgress((finish-rideTime)/landing)
        let mounting=boardingOrigin+(line.start-boardingOrigin)*progress
        pos=mounting+(line.end-line.start)*t
        ground=line.from+(line.to-line.from)*t
        jumpHeight=line.lift*lift
        if rideTime>=finish {
            pos=line.end;ground=line.to;jumpHeight=0;ride=nil
        }
    }
    func drawGear(into boxes:inout [Box]){
        if let line=ride {
            let h=ground+line.cableHeight
            boxes.append(Box(pos,h,0.45,0.38,0.35,0x203452))
            let strap=h-feet-1.23
            boxes.append(Box(pos,h-strap/2,0.07,strap,0.07,0xff9c22))
        }
        guard parachute else{return}
        for i in -4...4 {
            let x=Float(i)*0.52
            let y=feet+3.7-x*x*0.17
            boxes.append(Box(pos+right*x,y,0.55,0.49,2.4-0.14*x*x,
                             i%2==0 ? 0xff5830:0xffe988,yaw,radius:0.22))
        }
        for side:Float in [-1,1] {
            for edge:Float in [-1,1] {
                let offset=right*(side*1.65)+forward*(edge*0.78)
                let rise:Float=1.7
                boxes.append(Box(pos+offset/2,feet+2.12,0.035,0.035,hypot(length(offset),rise),
                                 0x162639,atan2(-offset.x,offset.y),pitch:-atan2(rise,length(offset))))
            }
        }
    }
}
