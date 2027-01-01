import simd

// Conservative world bounds for each rotated or pitched piece of scenery.
struct CameraObstacle {
    let center:P, halfSize:P, bottom:Float, top:Float
    init(_ b:Box){
        center=P(b.center.x,b.center.z)
        let sine=abs(sin(b.style.z)), cosine=abs(cos(b.style.z))
        let height=(cosine*b.size.y+sine*b.size.z)/2
        let depth=(sine*b.size.y+cosine*b.size.z)/2
        let yaw=b.center.w
        let u=P(abs(cos(yaw)),abs(sin(yaw)))
        halfSize=u*(b.size.x/2)+P(u.y,u.x)*depth
        bottom=b.center.y-height;top=b.center.y+height
    }
    // Sweep a padded sight line from the avatar's torso and head towards the camera.
    func limit(from pos:P,along direction:P,maximum:Float,elevation:Float=0,level:Bool=false,clearance:Float=0.92,slope:Float=0.35)->Float {
        let delta=center-pos
        if abs(delta.x)>halfSize.x+maximum*abs(direction.x)+0.23 || abs(delta.y)>halfSize.y+maximum*abs(direction.y)+0.23 {return maximum}
        var near:Float=0,far=maximum
        for axis in 0...1 {
            let extent=halfSize[axis]+0.23
            if abs(direction[axis])<0.0001 {
                if abs(delta[axis])>extent {return maximum}
            } else {
                let a=(delta[axis]-extent)/direction[axis]
                let b=(delta[axis]+extent)/direction[axis]
                near=max(near,min(a,b));far=min(far,max(a,b))
            }
        }
        if !level {
            near=max(near,(bottom-elevation-2.38)/slope)
            far=min(far,(top-elevation-clearance)/slope)
        }
        return near<=far ? min(maximum,max(0,near-0.08)):maximum
    }
}
// Static scenery is built once per island. Index the full footprint so a
// query beside a cell boundary still sees walls centred in the next cell.
struct ObstacleGrid {
    private var cells=[SIMD2<Int>:[CameraObstacle]]()
    private static func cell(_ point:P)->SIMD2<Int> {
        SIMD2(Int(floor(point.x/12)),Int(floor(point.y/12)))
    }
    init(_ obstacles:[CameraObstacle]=[]){
        for box in obstacles {
            let lo=Self.cell(box.center-box.halfSize),hi=Self.cell(box.center+box.halfSize)
            for x in lo.x...hi.x {
                for y in lo.y...hi.y {cells[SIMD2(x,y),default:[]].append(box)}
            }
        }
    }
    // A box may appear in multiple cells. Both queries are idempotent and
    // can exit early without allocating a list of nearby geometry each frame.
    func contains(from a:P,to b:P,padding:Float=0,where matches:(CameraObstacle)->Bool)->Bool {
        let margin=P(repeating:padding)
        let lo=Self.cell(simd_min(a,b)-margin),hi=Self.cell(simd_max(a,b)+margin)
        for x in lo.x...hi.x {
            for y in lo.y...hi.y {
                if let boxes=cells[SIMD2(x,y)],boxes.contains(where:matches) {return true}
            }
        }
        return false
    }
}

extension Sewer {
    static let cameraHeight:Float=2.43
    private static let obstacles=ObstacleGrid(scenery.map(CameraObstacle.init))
    static func cameraDistance(from p:P,along direction:P,feet:Float,climbing:Bool)->Float {
        // Keep the eye inside the shaft while passing through the tunnel ceiling.
        var distance:Float=climbing ? 1.48:3.25
        let eye=feet+cameraHeight
        _=obstacles.contains(from:p,to:p+direction*distance,padding:0.3) { piece in
            guard piece.top>feet+0.92 && piece.bottom<eye+0.2 else{return false}
            distance=piece.limit(from:p,along:direction,maximum:distance,level:true)
            return distance==0
        }
        return distance
    }
}

extension Game {
    var cameraDirection:P {-forward+right*0.19}
    // Sweep the retreat separately from the shoulder camera. Stay under
    // ceilings and stop short of walls even when the player died in scope.
    func deathCameraLimit()->P {
        if underground {return P(cameraDistance(),3.18)}
        var back:Float=7.6, rise:Float=7
        let direction=cameraDirection
        _=world.obstacles.contains(from:pos,to:pos+direction*back,padding:0.3) { piece in
            guard piece.top>ground+1.2 && piece.bottom<ground+7.3 else{return false}
            let limit=piece.limit(from:pos,along:direction,maximum:back,level:true)
            if piece.bottom>ground+2.6 {
                if limit<back || limit==0 {rise=min(rise,piece.bottom-ground-0.3)}
            } else {back=limit}
            return false
        }
        return P(back,rise)
    }
    // Follow a continuous slope through the row centres, including the curved
    // corners. Keep the actual treads for movement and the scoped sight line.
    var cameraStepOffset:Float {
        guard Stadium.near(pos), !underground, !parachute else{return 0}
        let d=simd_abs(pos-Stadium.center)
        let edge=d-P(16,24)
        let depth=edge.x>0 && edge.y>0 ? length(edge):max(edge.x,edge.y)
        guard depth >= -Stadium.rowDepth/2, d.x<22, d.y<30,
              (d.x>3 && d.y>3 && ground==Stadium.terrace(pos)) ||
              (ground==Stadium.gateTop && Stadium.onHeader(pos)) else{return 0}
        let slope=min(5,depth/Stadium.rowDepth+0.5)*Stadium.rowRise
        return (slope-ground)*max(0,1-jumpHeight/Stadium.rowRise)
    }
    func cameraDistance()->Float {cameraView().distance}

    func cameraView(previous:P=CameraView.normal)->CameraView {
        if scoped && mode == .play {return CameraView(distance:0)}
        if underground {
            return CameraView(distance:Sewer.cameraDistance(from:pos,along:cameraDirection,feet:feet,climbing:ladder != nil))
        }
        var best=CameraView(distance:cameraClearance(CameraView.normal))
        guard best.distance<3.4 && mode != .dead && !downed else{return best}
        // Prefer small corrections and avoid swapping shoulders at every corner.
        func score(_ view:CameraView)->Float {
            view.distance-length(view.arm-CameraView.normal)-0.6*length(view.arm-previous)
        }
        for arm in CameraView.alternatives {
            let candidate=CameraView(distance:cameraClearance(arm),arm:arm)
            if candidate.distance>0 && (best.distance==0 || score(candidate)>score(best)) {
                best=candidate
                if best.distance==4.8 {break}
            }
        }
        return best
    }

    func cameraClearance(_ arm:P)->Float {
        let direction = -forward+right*arm.x
        let slope=arm.y
        // The lookout rail is below the lens even at the closest camera position.
        // Padded bounds overlap on curved seat backs. Sweep above them while
        // climbing so a single corner cannot force a first-person frame.
        let seatClearance:Float=Stadium.blocked(pos,0.6) ? 1.4:0.92
        let clearance:Float=ground==Lighthouse.top && Lighthouse.near(pos) ? 1.2:seatClearance
        let eyeBase=feet+cameraStepOffset-1.2*immersion
        var distance:Float=4.8
        let blocked=world.obstacles.contains(from:pos,to:pos+direction*distance,padding:0.23) { obstacle in
            guard obstacle.top>eyeBase+clearance && obstacle.bottom<eyeBase+2.38+distance*slope else{return false}
            distance=obstacle.limit(from:pos,along:direction,maximum:distance,elevation:eyeBase,clearance:seatClearance,slope:slope)
            return distance<1.85
        }
        if blocked {return 0}
        if let room=world.house(pos),room.liftBlocks(from:pos,height:feet+1.2,
            to:pos+direction*distance,height:eyeBase+1.75+distance*slope,time:time) {return 0}
        // Keep pursuing zombies from filling the lens when they approach from behind.
        // At the steepest angle the lens is above a close pursuer. Pulling
        // through it would hide the avatar just as the player takes a hit.
        if slope>=1 {return distance}
        for foe in foes where abs(foe.height-feet)<2.4 {
            let d=foe.pos-pos, behind = -dot(d,forward)
            if behind>0 && behind<distance+0.7 && abs(dot(d,right)-behind*arm.x)<0.8,
               eyeBase+1.4+max(0,behind-0.4)*slope<foe.height+2.5 {
                distance=min(distance,behind-0.85)
            }
        }
        return distance<1.85 ? 0:distance
    }
}

// Match drawBox's projection. The HUD uses a downward-positive Y axis.
func projectAim(_ target:P,camera:[V],height:Float=1.22)->P? {
    let eye=camera[0],right=camera[1],forward=camera[2]
    let delta=target-P(eye.x,eye.z)
    let x=dot(delta,P(right.x,right.z)),z=dot(delta,P(forward.x,forward.z))
    let tilt=right.w,level=sqrt(1-tilt*tilt),y=height-eye.y
    let depth=z*level-y*tilt
    guard depth>0.06 else{return nil}
    let point=P(x/eye.w,-(y*level+z*tilt))*(forward.w/depth)
    return abs(point.x)<1 && abs(point.y)<1 ? point:nil
}

struct ShotTarget {
    let headshot:Bool
    let index:Int,point:P,height:Float,error:Float,distance:Float
}

extension Game {
    var shotPitch:Float {scoped ? scopePitch:cameraPitch}
    func shotTarget(excluding hits:[Int]=[],assist:Float=Tuning.autoAimFactor)->ShotTarget? {
        guard ladder==nil,bag.gun != Weapon.grenadeIndex else{return nil}
        if bag.usingBat {
            // A level swing reaches the closest exposed body in a 100° arc.
            var closest:ShotTarget?
            for (i,z) in foes.enumerated() where z.underground==underground && !hits.contains(i) {
                let delta=z.pos-pos,d=length(delta)
                guard d<=weapon.range,d<(closest?.distance ?? .infinity),
                      dot(delta,forward)>=0.643*d else{continue}
                let base=z.bodyBase(in:world,time:time)
                let height=feet+1.2
                guard height>=base,height<=base+2.24,
                      underground || world.meleeClear(pos,z.pos,feet),
                      clearShot(to:z.pos,height:height) else{continue}
                closest=ShotTarget(headshot:false,index:i,point:z.pos,height:height,error:0,distance:d)
            }
            return closest
        }
        let f=forward,side=right,slope=tan(shotPitch),eye=scopeEye
        let spread:Float=scoped ? 0 : bag.gun==4 ? 0.18 : hits.isEmpty ? 0:0.12
        let radius:Float=scoped ? 0.35:0.42
        var candidates=[ShotTarget]()
        for (i,foe) in foes.enumerated() where foe.underground==underground && !hits.contains(i) {
            let offset=foe.pos-pos,ahead=dot(offset,f)
            guard ahead>0.05 && ahead<=weapon.range else{continue}
            let lateral=dot(offset,side)
            let dx=max(0,abs(lateral)-radius)
            let base=foe.bodyBase(in:world,time:time)
            let bottom=foe.emergence(time)<1 ? max(0,base):underground ? base:max(-1,base)
            let top=base+2.24
            guard top>bottom else{continue}
            // A tilted shot can cross the front of the head before it rises
            // above the centre. Clip the ray to the body's depth and height.
            let front=max(0.05,ahead-0.35),back=ahead+0.35
            var depth=front
            if slope>0 {depth=min(back,max(front,(bottom-eye)/slope))}
            if slope<0 {depth=min(back,max(front,(top-eye)/slope))}
            let aimY=eye+depth*slope
            let dy=max(0,bottom-aimY,aimY-top)
            let error=length(P(dx,dy))/ahead
            let tolerance=scoped ? 0:max(0,assist)
            guard dx<=ahead*(spread+tolerance),dy<=ahead*tolerance+0.00001 else{continue}
            let correction=lateral<0 ? -dx:dx
            let point=pos+f*depth+side*correction
            let height=min(top,max(bottom,aimY))
            let distance=length(SIMD3<Float>(point.x-pos.x,height-eye,point.y-pos.y))
            guard distance<=weapon.range else{continue}
            // The rendered head is centred at 1.82 and is 0.72 units tall.
            let headshot=height>=base+1.46
            candidates.append(ShotTarget(headshot:headshot,index:i,point:point,height:height,error:error,distance:distance))
        }
        // Prefer a direct hit over an assisted one, then the nearer zombie.
        candidates.sort{$0.error==$1.error ? $0.distance<$1.distance:$0.error<$1.error}
        return candidates.first{clearShot(to:$0.point,height:$0.height)}
    }
    func clearShot(to point:P,height:Float)->Bool {
        if underground {return Sewer.clear(pos,point)}
        if let room=world.house(pos) ?? world.house(point),
           room.liftBlocks(from:pos,height:scopeEye,to:point,height:height,time:time) {return false}
        let start=SIMD3<Float>(pos.x,scopeEye,pos.y)
        let end=SIMD3<Float>(point.x,height,point.y)
        let ray=end-start
        let low=simd_min(start,end),high=simd_max(start,end)
        // Test the line of fire against the scenery at its actual elevation.
        return !world.obstacles.contains(from:pos,to:point) { obstacle in
            guard obstacle.top>=low.y && obstacle.bottom<=high.y else{return false}
            let a=obstacle.center-obstacle.halfSize,b=obstacle.center+obstacle.halfSize
            if a.x>high.x || a.y>high.z || b.x<low.x || b.y<low.z {return false}
            let minimum=SIMD3(a.x,obstacle.bottom,a.y)
            let maximum=SIMD3(b.x,obstacle.top,b.y)
            var near:Float=0.0001,far:Float=1
            for axis in 0..<3 where abs(ray[axis])>0.000001 {
                let t0=(minimum[axis]-start[axis])/ray[axis]
                let t1=(maximum[axis]-start[axis])/ray[axis]
                near=max(near,min(t0,t1));far=min(far,max(t0,t1))
            }
            return near<=far
        }
    }
}

// The arm stores lateral and vertical offsets per unit of backward travel.
struct CameraView {
    static let normal=P(0.19,0.35)
    static let alternatives=[P(0.19,0.65),P(-0.24,0.35),P(0.52,0.35),
                             P(-0.52,0.35),P(0.19,1.05),P(-0.48,0.81),P(0.52,0.81)]
    var distance:Float
    var arm=normal
}

struct CameraFollow {
    private var arm=CameraView.normal
    mutating func view(_ game:Game,dt:Float)->CameraView {
        let target=game.cameraView(previous:arm)
        var limit=target.distance
        if limit==0 || game.underground || game.downed || game.mode == .dead {
            arm=target.arm
        } else if arm != target.arm {
            let blend=1-exp(-12*max(0,dt))
            let step=arm+(target.arm-arm)*blend
            // Only blend across an arc if the intermediate sight line is clear.
            let safe=game.cameraClearance(step)
            if safe>=min(3,limit) && length_squared(step-target.arm)>0.00001 {
                arm=step;limit=min(limit,safe)
            } else {arm=target.arm}
        }
        return CameraView(distance:update(limit:limit,dt:dt),arm:arm)
    }
    var distance:Float=4.8
    // Pull in immediately for clearance, then ease back as headroom returns.
    mutating func update(limit:Float,dt:Float)->Float {
        if limit<=distance {distance=limit}
        else {distance+=(limit-distance)*(1-exp(-10*max(0,dt)))}
        return distance
    }
}
