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
    func limit(from pos:P,along direction:P,maximum:Float,elevation:Float=0)->Float {
        let delta=center-pos
        if abs(delta.x)>halfSize.x+6 || abs(delta.y)>halfSize.y+6 {return maximum}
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
        near=max(near,(bottom-elevation-2.38)/0.35)
        far=min(far,(top-elevation-0.92)/0.35)
        return near<=far ? min(maximum,max(0,near-0.08)):maximum
    }
}
extension Game {
    var cameraDirection:P {-forward+right*0.19}
    func cameraDistance()->Float {
        if scoped && mode == .play {return 0}
        let direction=cameraDirection
        var distance:Float=4.8
        for obstacle in world.obstacles where obstacle.top>feet+0.92 && obstacle.bottom<feet+4.1 {
            distance=obstacle.limit(from:pos,along:direction,maximum:distance,elevation:feet)
            if distance<1.85 {return 0}
        }
        // Keep pursuing zombies from filling the lens when they approach from behind.
        for foe in foes where abs(foe.height-feet)<2.4 {
            let d=foe.pos-pos, behind=dot(d,direction)
            if behind>0 && behind<distance+0.7 && abs(dot(d,right)-behind*0.19)<0.8 {
                distance=min(distance,behind-0.85)
            }
        }
        return distance<1.85 ? 0:distance
    }
}

// Match drawBox's projection. The HUD uses a downward-positive Y axis.
func projectAim(_ target:P, camera:[V],elevation:Float=0)->P? {
    let eye=camera[0], right=camera[1], forward=camera[2]
    let delta=target-P(eye.x,eye.z)
    let x=dot(delta,P(right.x,right.z)), z=dot(delta,P(forward.x,forward.z))
    let tilt=right.w, level=sqrt(1-tilt*tilt)
    for height:Float in [1.22,1.82] {
        let y=height+elevation-eye.y
        let depth=z*level-y*tilt
        guard depth>0.06 else {continue}
        let point=P(x/eye.w,-(y*level+z*tilt))*(forward.w/depth)
        if abs(point.x)<1 && abs(point.y)<1 {return point}
    }
    return nil
}
