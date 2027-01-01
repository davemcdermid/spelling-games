import MetalKit
extension Box {
    static func groupByMesh(_ boxes:inout [Box])->Int {
        boxes.partition { $0.style.x <= 0 }
    }
}

class Scene:MTKView {
    let g:Game
    var pipeline:MTLRenderPipelineState!, depth:MTLDepthStencilState!, queue:MTLCommandQueue!
    var shadowPipeline:MTLRenderPipelineState!,sky:MTLRenderPipelineState!,shadowMap:MTLTexture!
    private var terrain:Scenery!,rounded:Scenery!
    private var lights:MTLBuffer!
    private var swimMask:MTLTexture!
    private let tunnels:Scenery
    private let indices:MTLBuffer
    private var actorBuffers=[MTLBuffer?](repeating:nil,count:3)
    private var frameSlot=0
    private let slots=DispatchSemaphore(value:3)
    private var boxes=[Box]()
    var targetIndex:Int?
    required init(coder:NSCoder){fatalError()}
    init(_ game:Game,_ gpu:MTLDevice){
        g=game
        tunnels=Scenery(Sewer.scenery,gpu)
        indices=Scenery.roundedIndices(gpu)
        super.init(frame:CGRect(x:0,y:0,width:1100,height:700),device:gpu)
        // MTKView resolves multisampled colour to the drawable. Keep the
        // separate shadow texture single-sampled for depth comparisons.
        sampleCount=[4,2].first{$0<=Tuning.antialiasingSamples && gpu.supportsTextureSampleCount($0)} ?? 1
        depthStencilPixelFormat = .depth32Float
        clearColor=MTLClearColorMake(0.54,0.83,1,1)
        isPaused=true
        queue=gpu.makeCommandQueue()
        let desc=MTLRenderPipelineDescriptor()
        desc.rasterSampleCount=sampleCount
        do {
            let lib=try gpu.makeLibrary(source:shader,options:nil)
            desc.vertexFunction=lib.makeFunction(name:"drawBox")
            desc.fragmentFunction=lib.makeFunction(name:"paint")
            desc.colorAttachments[0].pixelFormat=colorPixelFormat
            desc.depthAttachmentPixelFormat=depthStencilPixelFormat
            pipeline=try gpu.makeRenderPipelineState(descriptor:desc)
            desc.vertexFunction=lib.makeFunction(name:"skyVertex")
            desc.fragmentFunction=lib.makeFunction(name:"skyColor")
            sky=try gpu.makeRenderPipelineState(descriptor:desc)
            let light=MTLRenderPipelineDescriptor()
            light.vertexFunction=lib.makeFunction(name:"castShadow")
            light.depthAttachmentPixelFormat=depthStencilPixelFormat
            shadowPipeline=try gpu.makeRenderPipelineState(descriptor:light)
            let map=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.depth32Float,width:2048,height:2048,mipmapped:false)
            map.storageMode = .private
            map.usage=[.renderTarget,.shaderRead]
            shadowMap=gpu.makeTexture(descriptor:map)
        } catch {fatalError("\(error)")}
        let state=MTLDepthStencilDescriptor()
        state.depthCompareFunction = .less
        state.isDepthWriteEnabled=true
        depth=gpu.makeDepthStencilState(descriptor:state)
    }
    private var loadedSeed:UInt64?
    private var loadedSeason:Season?
    private func loadIsland(_ gpu:MTLDevice){
        let scenery=g.world.blocks.map{g.season.decorate($0)}
        if loadedSeed != g.world.seed {
            let size=Island.swimMapSize
            let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r8Unorm,width:size,height:size,mipmapped:false)
            desc.usage = .shaderRead
            swimMask=gpu.makeTexture(descriptor:desc)
            g.world.swimMap().withUnsafeBytes { data in
                swimMask.replace(region:MTLRegionMake2D(0,0,size,size),mipmapLevel:0,withBytes:data.baseAddress!,bytesPerRow:size)
            }
        }
        let grid=LightGrid(g.world)
        lights=gpu.makeBuffer(bytes:grid.cells,length:grid.cells.count*MemoryLayout<LightGrid.Cell>.stride,options:[])
        loadedSeason=g.season
        let flat=scenery.filter{$0.style.x==0}
        let curves=scenery.filter{$0.style.x>0}
        loadedSeed=g.world.seed
        terrain=Scenery(flat,gpu)
        rounded=Scenery(curves,gpu)
    }
    private var follow=CameraFollow()
    private var lastCameraTime:Float=0
    var aimPoint:P?
    func render(){
        let cameraTime=g.launchCount>0 ? -g.jumpHeight/Tuning.Player.descentSpeed:g.time
        if loadedSeed != g.world.seed || loadedSeason != g.season {
            loadIsland(device!)
            follow=CameraFollow();lastCameraTime=cameraTime
        }
        targetIndex=nil
        guard let pass=currentRenderPassDescriptor,let drawable=currentDrawable,let cmd=queue.makeCommandBuffer() else{return}
        let f=g.forward,r=g.right
        let view=follow.view(g,dt:cameraTime-lastCameraTime)
        var distance=view.distance
        lastCameraTime=cameraTime
        let aiming=g.scoped && g.mode == .play
        let scopeZoom:Float=g.sniper ? 6.8:3.4
        var scopeMix:Float=aiming ? 1:0
        var pitch=g.scopePitch
        if !aiming,g.ride != nil,let initialPitch=g.boardingScope {
            scopeMix=1-smoothProgress(g.rideTime/ZipLine.boarding)
            pitch=initialPitch
            distance*=1-scopeMix
        }
        let dead=g.mode == .dead || g.downed
        let pan=dead ? smoothProgress(g.deathTime/3.2):0
        let limit=dead ? g.deathCameraLimit():P.zero
        let initialDistance=distance
        if dead {distance+=(limit.x-distance)*pan}
        let eye=g.pos+(-f+r*view.arm.x)*distance
        let close=g.underground ? smoothProgress(1-distance/3.25):0
        let normalTilt:Float=g.underground ? 0.23+0.21*close:0.09+0.19*min(1,distance/2)
        // Reframe the avatar without changing the player's aim or movement heading.
        let lift=atan(view.arm.y)-atan(CameraView.normal.y)
        let turn=(view.arm.x-CameraView.normal.x)*0.55*(1-scopeMix)
        let viewForward=normalize(f-r*turn),viewRight=normalize(r+f*turn)
        var tilt=sin(asin(normalTilt)+lift*0.72-g.cameraPitch)*(1-scopeMix)-sin(pitch)*scopeMix
        // Widen the elevated view so the distant aim point stays in frame.
        let zoom:Float=(g.underground ? 1.42-0.42*close:1.7-lift*0.86)*(1-scopeMix)+scopeZoom*scopeMix
        let swimming=g.swimming,immersion=g.immersion
        let offset=g.underground ? Sewer.cameraHeight:1.75-1.2*immersion+distance*view.arm.y
        var height=g.feet+(offset+g.cameraStepOffset)*(1-scopeMix)+1.2*(1-immersion)*scopeMix
        if dead {
            let startHeight=g.feet+(g.underground ? Sewer.cameraHeight:1.75-1.2*immersion+initialDistance*0.35)
            height=startHeight+(g.ground+limit.y-startHeight)*pan
            let focus=smoothProgress(g.deathTime/1.3)
            let down=height-g.ground-0.38
            let targetTilt=sin(atan2(down,max(0.04,distance-0.32)))
            tilt+=(targetTilt-tilt)*focus
        }
        var camera=[V(eye.x,height,eye.y,Float(drawableSize.width/drawableSize.height)),V(viewRight.x,0,viewRight.y,tilt),V(viewForward.x,0,viewForward.y,zoom)]
        camera.append(V(round(g.pos.x*16)/16,round(g.pos.y*16)/16,g.time,g.underground ? 1:0))
        let daylight=Daylight(g.time)
        camera.append(contentsOf:[daylight.sun,daylight.shadow,daylight.moon])
        let angle:Float=aiming ? pitch:g.cameraPitch-0.17
        camera.append(V(g.pos.x,g.feet+2.13,g.pos.y,0))
        camera.append(V(f.x*cos(angle),sin(angle),f.y*cos(angle),0))
        camera.append(Lighthouse.lamp)
        camera.append(Lighthouse.beam(g.time,night:daylight.moon.w))
        camera.append(V(Stadium.center.x,Stadium.center.y,Stadium.mastOffset.x,Stadium.mastOffset.y))
        camera.append(V(Stadium.aim,Stadium.lampHeight))
        let cameraBytes=camera.count*MemoryLayout<V>.stride
        boxes.removeAll(keepingCapacity:true)
        if !g.underground {
            for car in g.world.traffic {car.draw(into:&boxes)}
            for item in g.world.furniture where abs(item.base-g.feet)<6 && length_squared(item.position-g.pos)<32*32 {
                item.draw(into:&boxes,time:g.time)
            }
            g.drawWildlife(into:&boxes)
            g.drawCrates(&boxes)
        }
        if let grenade=g.grenade,(grenade.height<Island.beachLevel)==g.underground {grenade.draw(into:&boxes)}
        func person(_ p:P,_ a:Float,_ enemy:Bool,_ marked:Bool,_ hp:Int=0,_ elevation:Float=0,held:Bool=false,guide:Guide?=nil,climbing:Bool=false,rise:Float=1,look:ZombieLook?=nil,mate:Teammate?=nil,teamColour:Int?=nil,fallenFor:Float?=nil){
            let skin=look?.skin ?? 0xffbb80
            let powers=mate?.powerUps ?? g.bag.powerUps
            let boots = !enemy && guide==nil && powers.contains(.highJump)
            let shirt=guide?.color ?? look?.shirt ?? Bag.shirtColor
            let dark=0x192744
            let stride=g.strideDistance/1.45+(g.leftFoot ? 0:1)
            let phase:Float
            if let look {phase=g.time*look.cadence+look.phase}
            else if let guide {phase=guide.direction == .zero ? 0:g.time*6}
            else {phase=stride*Float.pi}
            let swing:Float=held ? 0:sin(phase)*smoothProgress((rise-0.84)/0.16)*(enemy ? 0.46:0.46+0.05*(g.pace.speed-5))
            let player = mate==nil && !enemy && guide==nil && g.ride==nil
            let falling=fallenFor != nil
            let elapsed=fallenFor ?? 0
            let fall=smoothProgress((elapsed-0.13)/0.84)
            let buckle=sin(Float.pi*smoothProgress(elapsed/0.82))
            let roll=fall*1.61-0.17*buckle
            let hip=P(0.8-0.31*fall-0.24*buckle,0.16*buckle-0.36*fall)
            let exiting=player && g.climbingOut && !dead
            let batting = !enemy && guide==nil && !falling && !exiting &&
                !(mate?.swimming ?? swimming) && !(mate?.climbing ?? (g.ladder != nil)) &&
                (mate?.gun ?? g.bag.gun)==Weapon.batIndex
            let pull:Float=exiting ? (g.waterMotion?.progress ?? 0):0
            let air:Float=player ? smoothProgress(g.jumpHeight/0.55):0
            let landing:Float=player ? sin(Float.pi*g.landingTime/0.18):0
            let reach:Float=climbing ? sin(elevation*4.2):0
            let bob=falling ? elevation:elevation+(climbing ? 0:abs(swing)*0.12*(1-air))-0.14*landing
            func part(_ x:Float,_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ c:Int,_ radius:Float=0.04,_ tilt:Float=0,_ glow:Float=0){
                var y=y,z=z,tilt=tilt
                if falling {
                    let dy=y-0.8
                    y=hip.x+dy*cos(roll)-z*sin(roll)
                    z=hip.y+dy*sin(roll)+z*cos(roll)
                    tilt+=roll
                }
                let offset=P(cos(a),sin(a))*x+P(-sin(a),cos(a))*z
                boxes.append(Box(p+offset,y+bob,w,h,d,c,a,radius:radius,material:glow,pitch:tilt))
            }
            // Joint positions use local (height, depth), with negative depth facing forward.
            func limb(_ x:Float,_ start:P,_ end:P,_ width:Float,_ color:Int){
                let mid=(start+end)*0.5, delta=end-start
                part(x,mid.x,mid.y,width,length(delta)+0.09,width,color,0.075,atan2(delta.y,delta.x))
            }
            for side:Float in [-1,1] {
                let step=side*swing, x=side*0.205
                if falling {
                    // Keep the feet planted as the knees buckle, then slide them out.
                    let right=P(cos(a),sin(a)),forward=P(sin(a),-cos(a))
                    let knee=P(0.45-0.21*fall,-0.34*buckle-0.68*fall)
                    let foot=P(0.14+0.06*fall,-(1+side*0.07)*fall)
                    func segment(_ from:P,_ to:P){
                        let mid=(from+to)*0.5,d=to-from
                        boxes.append(Box(p+right*x-forward*mid.y,bob+mid.x,0.37,length(d)+0.1,0.36,0x294878,a,radius:0.08,pitch:atan2(d.y,d.x)))
                    }
                    segment(hip,knee);segment(knee,foot)
                    boxes.append(Box(p+right*x-forward*(foot.y-0.06),bob+foot.x,0.4,0.26,0.51,dark,a,radius:0.07,pitch:0.25*fall))
                } else if rise<1 {
                    let tuck=sin(Float.pi*smoothProgress((rise-(side>0 ? 0.4:0.55))/0.6))
                    let knee=P(0.45+0.25*tuck,-0.5*tuck)
                    let foot=P(0.14+0.39*tuck,-0.12*tuck)
                    limb(x,P(0.8,0),knee,0.34,0x294878)
                    limb(x,knee,foot,0.3,0x294878)
                    part(x,foot.x,foot.y-0.06,0.4,0.23,0.52,dark,0.07)
                } else if exiting {
                    let lift=sin(Float.pi*smoothProgress((pull-(side>0 ? 0.06:0.27))/0.72))
                    let knee=P(0.45+0.4*lift,-0.48*lift)
                    let foot=P(0.15+0.48*lift,-0.2*lift)
                    limb(x,P(0.8,0),knee,0.34,0x294878)
                    limb(x,knee,foot,0.3,0x294878)
                    part(x,foot.x,foot.y-0.06,0.4,0.23,0.52,dark,0.07)
                    if boots {PlayerGear.springBoot(x,foot,0,part)}
                } else if climbing || air>0 || landing>0 {
                    let high:Float=(1-side*reach)*0.5
                    let lead:Float=side*(0.13+0.08*tanh(g.verticalSpeed/4))
                    let tuck:Float=climbing ? 0.12+high*0.36:air*(0.34+lead)+landing*0.14
                    let knee=P(0.45+tuck*0.61,-0.06-tuck*0.65)
                    let ankle=P(0.15+tuck,climbing ? -0.18:air*(0.17-lead))
                    limb(x,P(0.8,0),knee,0.34,0x294878)
                    limb(x,knee,ankle,0.3,0x294878)
                    part(x,ankle.x,ankle.y-0.06,0.4,0.23,0.52,dark,0.07)
                    if boots {PlayerGear.springBoot(x,ankle,0,part)}
                    else {part(x,ankle.x-0.1,ankle.y-0.06,0.41,0.08,0.54,0xecf2fa)}
                } else {
                    part(x,0.45,-sin(step)*0.31,0.386,0.64,0.42,0x294878,0.065,step)
                    part(x,0.14,-sin(step)*0.6-0.06,0.4,0.23,0.56,dark,0.07,step)
                    if boots {PlayerGear.springBoot(x,P(0.14,-sin(step)*0.6),step,part)}
                    else {part(x,0.054,-sin(step)*0.6-0.08,0.41,0.088,0.56,0xecf2fa,0.038,step)}
                }
                if batting {continue} // The bat pose supplies both arms and hands.
                let arm=side*0.55
                if falling {
                    let elbow=P(1.12,0.22*fall-0.24*buckle)
                    let hand=P(0.82,0.34*fall-0.36*buckle)
                    limb(arm,P(1.43,0),elbow,0.29,shirt)
                    limb(arm,elbow,hand,0.25,skin)
                    part(arm,hand.x,hand.y,0.29,0.26,0.28,skin,0.08)
                } else if rise<1 {
                    // Stagger the reaching hands, then brace them at ground level.
                    let delay:Float=side>0 ? 0:0.11
                    let grab=smoothProgress((rise-delay)/0.16)
                    let plant=smoothProgress((rise-delay-0.15)/0.21)
                    let release=smoothProgress((rise-0.6-delay)/0.28)
                    let reachY:Float=1.35+1.12*grab
                    let planted=reachY+(0.12-bob-reachY)*plant
                    let hand=P(planted+(1.34-planted)*release,-0.18-0.58*plant)
                    let elbow=P((1.42+hand.x)/2+0.16*plant,-0.1-0.3*release)
                    limb(arm,P(1.42,0),elbow,0.3,shirt)
                    limb(arm,elbow,hand,0.26,skin)
                    part(arm,hand.x,hand.y,0.34,0.3,0.31,skin,0.08)
                } else if exiting {
                    let release=smoothProgress((pull-0.56)/0.4)
                    let hand=P(max(0.65,0.12-bob)+0.34*release,-0.69+0.44*release)
                    let elbow=P(0.76+hand.x*0.43,-0.24+0.22*sin(pull*Float.pi))
                    limb(arm,P(1.4,0),elbow,0.29,shirt)
                    limb(arm,elbow,hand,0.24,skin)
                    part(arm,hand.x,hand.y,0.29,0.24,0.27,skin,0.08)
                } else if !g.underground && ((player && swimming) || (enemy && elevation<0)) {
                    let stroke=g.time*4+side*Float.pi/2
                    let elbow=P(1.36+0.22*sin(stroke),0.3*cos(stroke))
                    let hand=P(1.28+0.34*sin(stroke),0.71*cos(stroke))
                    limb(arm,P(1.39,0),elbow,0.29,shirt)
                    limb(arm,elbow,hand,0.24,skin)
                } else if climbing {
                    let grip:Float=(1+side*reach)*0.5
                    let elbow=P(1.16+0.6*grip,-0.24)
                    let hand=P(1.55+0.68*grip,-0.48)
                    limb(arm,P(1.39,0),elbow,0.29,shirt)
                    limb(arm,elbow,hand,0.24,skin)
                    part(arm,hand.x,hand.y,0.31,0.29,0.24,skin,0.09)
                } else if air>0 && side<0 {
                    let elbow=P(1.07,0.24*air)
                    limb(arm,P(1.4,0),elbow,0.31,shirt)
                    limb(arm,elbow,P(0.83+0.27*air,0.57*air),0.26,skin)
                } else {
                    let lift:Float=enemy ? 0.1*side*sin(phase):0
                    part(side*0.55,1.25+lift,-0.05,0.34,0.38,0.48,shirt,0.085)
                    if guide != nil {
                        let wave:Float=side>0 ? 0.8+0.24*sin(g.time*5):0
                        part(side*0.56,0.94+wave,-0.29,0.3,0.4,0.32,skin,0.09)
                    } else if enemy || side>0 {
                        part(side*0.55,1.24+lift,-0.42,0.31,0.32,0.49,skin,0.075)
                        part(side*0.55,1.24+lift,-0.76,0.34,0.35,0.33,enemy ? skin:dark,0.115)
                    }
                }
                part(side*0.172,1.86,-0.357,0.15,0.18,0.061,dark,0.03)
                part(side*0.172,1.86,-0.39,0.078,0.093,0.02,enemy ? 0xffeb45:0xffffff,0.01,0,4)
                if !enemy {part(side*0.25,1.18,0.265,0.115,0.65,0.12,dark)}
            }
            part(0,1.105,0,0.82,0.78,0.51,shirt,0.09)
            part(0,0.8,0,0.84,0.14,0.53,dark)
            part(0,1.82,0,0.79,0.72,0.73,skin,0.19)
            if let look {
                part(0,1.65,-0.36,0.29,0.095,0.04,0x2d4232,0.018)
                part(-0.08,1.67,-0.385,0.06,0.075,0.025,0xfff6d2)
                part(0,2.13,0.02,0.81,0.24,0.75,look.hair,0.11)
                switch look.fringe {
                case 0,1:
                    part(look.fringe==0 ? -0.21:0.21,2.05,-0.32,0.23,0.21,0.13,look.hair,0.05)
                case 2:
                    for x:Float in [-0.26,0,0.26] {
                        part(x,2.04,-0.32,0.14,0.16,0.14,look.hair,0.04)
                    }
                default:
                    part(0,2.23,0,0.16,0.13,0.6,look.hair,0.06)
                }
                switch look.patch {
                case 0:part(0,1.26,-0.26,0.21,0.2,0.04,0xffbf27)
                case 1:part(-0.2,1.24,-0.26,0.23,0.18,0.04,0xbca6ed)
                case 2:
                    for y:Float in [1.09,1.23] {part(0,y,-0.26,0.8,0.065,0.04,0xffbc62)}
                default:part(0,1.42,-0.26,0.48,0.11,0.04,0xfce4a4)
                }
                if marked || hp<Zombie.maxHP {
                    let fill=1.16*Float(hp)/Float(Zombie.maxHP)
                    let axis=g.right
                    boxes.append(Box(p,elevation+2.58,1.26,0.2,0.055,dark,g.yaw,radius:0.025,material:4))
                    let bar=p+axis*((fill-1.16)*0.5)-g.forward*0.04
                    boxes.append(Box(bar,elevation+2.58,fill,0.12,0.025,marked ? 0xff3535:0xffb335,g.yaw,radius:0.01,material:4))
                }
            } else {
                part(0,1.94,0.25,0.78,0.38,0.32,0x462b27,0.115)
                part(0,2.12,0,0.87,0.39,0.84,teamColour ?? shirt,0.19)
                part(0,2.01,-0.26,0.9,0.105,0.88,teamColour ?? dark)
                part(0,2.33,0,0.15,0.075,0.15,0xffce37)
                part(0,2.095,0.407,0.32,0.086,0.046,dark)
                if guide != nil {
                    part(0,1.67,-0.36,0.21,0.05,0.035,dark)
                    part(0,1.3,-0.26,0.22,0.15,0.04,0xffffff)
                    let y:Float=2.76+0.06*sin(g.time*3)
                    part(0,y,0,0.13,0.34,0.13,0x47ffcb,0.04,0,4)
                    part(0,y-0.3,0,0.13,0.13,0.13,0x47ffcb,0.04,0,4)
                    return
                }
                // Headtorch sits above the brim on every player outfit.
                part(0,2.15,-0.44,0.34,0.23,0.21,dark,0.06)
                part(0,2.15,-0.56,0.23,0.16,0.06,0xffdb86,0.03,0,7)
                // A fixed harness anchors the gear, even when all seven pieces are worn.
                part(0,1.115,0.36,0.69,0.72,0.36,0x843918,0.093)
                part(0,1.17,0.4,0.635,0.64,0.35,0xff9227,0.085)
                part(0,1,0.585,0.49,0.29,0.12,0xffb037,0.052)
                part(0,1.32,0.583,0.19,0.16,0.04,0xfff3cf)
                part(0,1.32,0.61,0.09,0.09,0.025,shirt)
                PlayerGear.draw(powers,open:mate?.parachute ?? g.parachute,
                                thrust:falling ? 0:(mate?.boosterThrust ?? g.boosterThrust),time:g.time,part:part)
                if !falling && !(mate?.swimming ?? swimming) && !exiting && !(mate?.climbing ?? (g.ladder != nil)) {
                    g.drawWeapon(at:p,elevation:bob,mate:mate,into:&boxes)
                }
            }
        }
        if dead || distance>1.7 || (g.underground && !aiming) {
            let bank=g.waterMotion?.exitDirection
            let facing=bank.map{atan2($0.x,-$0.y)} ?? g.yaw
            let position=g.pos-(bank ?? .zero)*(0.57*immersion)
            let base=g.feet-(dead ? g.jumpHeight*smoothProgress(g.deathTime/0.48):0)
            person(dead ? g.pos:position,dead ? g.yaw:facing,false,false,0,base+immersion*Island.swimBase(g.time),climbing:g.ladder != nil,teamColour:g.coop.map{$0.colour($0.player)},fallenFor:dead ? g.deathTime:nil)
            if !dead {g.drawGear(into:&boxes)}
        }
        let shot=g.mode == .play && g.launchCount==0 && !g.downed ? g.shotTarget():nil
        let aim=shot?.index
        targetIndex=aim
        // Project the same shot used for damage, accounting for shoulder offset.
        let sightRange:Float=g.bag.gun==Weapon.grenadeIndex ? 12:g.weapon.range
        let sightPoint=shot?.point ?? (g.pos+f*sightRange)
        let sightHeight=shot?.height ?? (g.scopeEye+sightRange*tan(g.cameraPitch))
        aimPoint=aiming ? .zero:projectAim(sightPoint,camera:camera,height:sightHeight)
        if !g.underground {
            for guide in g.world.guides where length(guide.pos-g.pos)<36 {
                let d=guide.direction == .zero ? g.pos-guide.pos:guide.direction
                person(guide.pos,atan2(d.x,-d.y),false,false,guide:guide)
            }
        }
        if g.underground {
            for rat in Sewer.rats(at:g.time) {rat.draw(at:g.time,into:&boxes)}
        }
        if let team=g.coop {
            for (id,mate) in team.teammates where mate.underground==g.underground {
                let elapsed=team.fallTime[team.slot(id)]
                let settle=smoothProgress((elapsed ?? 0)/0.48)
                let base=mate.feet+(mate.ground-mate.feet)*settle
                if mate.parachute==true && elapsed==nil {
                    g.drawParachute(at:mate.pos,feet:mate.feet,yaw:mate.yaw,canopy:mate.powerUps.canopy,into:&boxes)
                }
                person(mate.pos,mate.yaw,false,false,0,base,climbing:mate.climbing,mate:mate,teamColour:team.colour(team.slot(id)),fallenFor:elapsed)
            }
        }
        for (i,zombie) in g.foes.enumerated() where zombie.underground==g.underground {
            let rise=zombie.emergence(g.time)
            if rise<1 {
                // A broken rim and two bursts of earth settle as the feet emerge.
                let fade=1-smoothProgress((rise-0.64)/0.36)
                for j in 0..<16 {
                    let angle=Float(j)*2.4
                    let radial=P(cos(angle),sin(angle))
                    let t=smoothProgress((rise-Float(j%4)*0.06)/0.48)
                    let arc=4*t*(1-t)
                    let size=(0.14+Float(j%3)*0.05)*fade
                    let distance=0.38+t*(0.36+0.13*Float(j%5))
                    let y=g.world.beachHeight(zombie.pos)+0.045*fade+arc*(0.35+Float(j%4)*0.17)
                    boxes.append(Box(zombie.pos+radial*distance,y,size,size*0.8,size,j%2==0 ? 0x704129:0xb37845,angle,pitch:angle+t*5))
                }
            }
            person(zombie.pos,zombie.facing(zombie.focus?.pos ?? zombie.remoteFocus ?? g.pos),true,i==aim,zombie.hp,zombie.bodyBase(in:g.world,time:g.time),held:g.immobilized(zombie),climbing:zombie.climb != nil || zombie.lighthouseWall != nil || zombie.ladder != nil,rise:rise,look:zombie.look)
        }
        if !g.underground {
            for office in g.world.buildings where office.office && length_squared(office.center-g.pos)<80*80 {
                office.drawLift(at:g.time,into:&boxes)
            }
            g.splash?.draw(into:&boxes)
            g.animatePlaza(into:&boxes)
            g.drawSeason(into:&boxes)
        }
        for burst in g.explosions where (burst.floor<Island.beachLevel)==g.underground {burst.draw(at:g.time,into:&boxes)}
        // Moving objects mix flat and rounded parts. The shader decodes
        // vertex IDs differently for each mesh in both render passes.
        let roundedCount=Box.groupByMesh(&boxes)
        // Reuse a buffer only after the corresponding GPU work has finished.
        slots.wait()
        var submitted=false
        defer {if !submitted {slots.signal()}}
        let bytes=boxes.count*MemoryLayout<Box>.stride
        if (actorBuffers[frameSlot]?.length ?? 0)<bytes {
            actorBuffers[frameSlot]=device!.makeBuffer(length:max(65536,bytes*2),options:.storageModeShared)
        }
        let actors=actorBuffers[frameSlot]
        if bytes>0,let actors=actors {
            boxes.withUnsafeBytes {actors.contents().copyMemory(from:$0.baseAddress!,byteCount:bytes)}
        }
        func geometry(_ enc:MTLRenderCommandEncoder,shadow:Bool){
            enc.setDepthStencilState(depth)
            enc.setVertexBytes(&camera,length:cameraBytes,index:0)
            if g.underground {
                tunnels.draw(enc,camera,shadow:shadow,indices:nil)
            } else {
                terrain.draw(enc,camera,shadow:shadow,indices:nil)
                rounded.draw(enc,camera,shadow:shadow,indices:indices)
            }
            if bytes>0,let people=actors {
                enc.setVertexBuffer(people,offset:0,index:1)
                if roundedCount>0 {
                    enc.drawIndexedPrimitives(type:.triangle,indexCount:576,indexType:.uint16,indexBuffer:indices,indexBufferOffset:0,instanceCount:roundedCount)
                }
                if boxes.count>roundedCount {
                    enc.setVertexBufferOffset(roundedCount*MemoryLayout<Box>.stride,index:1)
                    enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:36,instanceCount:boxes.count-roundedCount)
                }
            }
        }
        let light=MTLRenderPassDescriptor()
        light.depthAttachment.texture=shadowMap
        light.depthAttachment.loadAction = .clear
        light.depthAttachment.clearDepth=1
        light.depthAttachment.storeAction = .store
        guard let caster=cmd.makeRenderCommandEncoder(descriptor:light) else{return}
        caster.setRenderPipelineState(shadowPipeline)
        geometry(caster,shadow:true)
        caster.endEncoding()
        guard let enc=cmd.makeRenderCommandEncoder(descriptor:pass) else{return}
        enc.setFragmentBytes(&camera,length:cameraBytes,index:0)
        enc.setRenderPipelineState(sky)
        enc.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        enc.setRenderPipelineState(pipeline)
        enc.setFragmentTexture(shadowMap,index:0)
        enc.setFragmentTexture(swimMask,index:1)
        enc.setFragmentBuffer(lights,offset:0,index:1)
        geometry(enc,shadow:false)
        frameSlot=(frameSlot+1)%actorBuffers.count
        cmd.addCompletedHandler{ [slots] _ in slots.signal() }
        submitted=true
        enc.endEncoding();cmd.present(drawable);cmd.commit()
#if os(macOS)
        if smoke {cmd.waitUntilCompleted();precondition(cmd.status == .completed);completedFrames+=1}
#endif
    }
}

extension Season {
    // Change only the render copy. Positions, collision and pickups stay intact.
    func decorate(_ original:Box)->Box {
        guard self != .summer,let surface=Landscape(rawValue:original.style.w),surface != .fixed else{return original}
        var b=original
        let c=original.center
        let variant=abs(Int(c.x*3+c.z*7))%4
        let color:Int
        switch (self,surface) {
        case (.winter,.grass):color=0xe2f2ff
        case (.winter,.roof):color=0xc5dff2
        case (.winter,.evergreen):color=0x7ab8b8
        case (.winter,.canopy),(.winter,.shrub):color=variant==0 ? 0xc1dfed:0xeaf8ff
        case (.autumn,.grass):color=0xbbbd4c
        case (.autumn,.canopy),(.autumn,.shrub):color=[0xe35129,0xf89024,0xffbf29,0xbc3b22][variant]
        case (.spring,.grass):color=0x98d957
        case (.spring,.canopy):color=[0xffabcd,0x6dcc54,0xffd5dd,0xa8df53][variant]
        case (.spring,.shrub):color=0x58bd55
        default:return original
        }
        b.size.w=Float(color)
        return b
    }
}

extension Game {
    func drawSeason(into boxes:inout [Box]){
        guard season != .summer else{return}
        let snow=season == .winter
        let color=snow ? 0xf4fbff:season == .spring ? 0xffbad6:0xf99836
        let speed:Float=snow ? 1.45:1.05
        // Repeat a world-space field around the player, never below a roof.
        func wrap(_ n:Float,_ width:Float)->Float {n-width*floor(n/width)}
        for i in 0..<(snow ? 180:38) {
            let k=Float(i)
            let wave=time*1.4+k*3.23
            let x=wrap(k*11.017+sin(wave)*0.7-pos.x,26)-13
            let z=wrap(k*17.663+cos(wave*0.8)*0.57-pos.y,26)-13
            let delta=P(x,z)
            if dot(delta,forward)<(-4) || length_squared(delta)<1 {continue}
            let p=pos+delta
            let y=feet+wrap(k*7.189-time*speed-feet,12)-2
            if y<0.12 || y<(world.house(p)?.roof ?? 0) {continue}
            let size:Float=snow ? 0.055:0.1
            boxes.append(Box(p,y,size,snow ? size:0.035,size,color,wave,material:snow ? 4:0,pitch:wave*1.6))
        }
    }
}

// Parts use the same local space and fall animation as the character.
enum PlayerGear {
    typealias DrawPart=(Float,Float,Float,Float,Float,Float,Int,Float,Float,Float)->Void
    // Follow each animated ankle. The piston and its rings sit behind the heel.
    static func springBoot(_ x:Float,_ ankle:P,_ tilt:Float,_ part:DrawPart){
        func piece(_ y:Float,_ z:Float,_ w:Float,_ h:Float,_ d:Float,_ color:Int,_ glow:Float=0){
            part(x,ankle.x+y*cos(tilt)-z*sin(tilt),ankle.y-0.06+y*sin(tilt)+z*cos(tilt),
                 w,h,d,color,0.025,tilt,glow)
        }
        let lime=PowerUp.highJump.info.color
        piece(-0.085,0,0.405,0.09,0.66,lime,4)
        piece(0.04,-0.23,0.405,0.16,0.18,0x24785f)
        piece(0.15,0.29,0.11,0.39,0.1,0x35445d)
        for i in 0..<3 {piece(0.03+Float(i)*0.1,0.29,0.22,0.048,0.2,lime)}
        piece(0.32,0.13,0.405,0.09,0.53,0x24785f)
    }
    static func draw(_ powers:Set<PowerUp>,open:Bool,thrust:Float,time:Float,part:DrawPart){
        let navy=0x192744,gold=0xffc128
        if powers.contains(.swim) {
            // Mask strap and a breathing tube above the right ear.
            part(0,1.86,0,0.84,0.085,0.75,0x147f90,0.035,0,0)
            part(0.46,2.08,0.08,0.1,0.69,0.11,0x21c7e5,0.04,0,0)
            part(0.46,2.45,0.08,0.14,0.13,0.15,0xff752b,0.04,0,0)
            part(0.46,1.72,-0.11,0.1,0.11,0.46,0x21c7e5,0.04,0,0)
        }
        if powers.contains(.rapidFire) {
            part(0,0.79,0,0.94,0.18,0.6,0xc53b21,0.04,0,0)
            for side:Float in [-1,1] {
                for i in 0..<3 {
                    let x=side*(0.26+Float(i)*0.105)
                    part(x,0.81,0.32,0.085,0.21,0.1,0xff722e,0.02,0,0)
                    part(x,0.94,0.32,0.08,0.07,0.09,0xffdf72,0.03,0,0)
                }
            }
        }
        if powers.contains(.ammoRig) {
            // Diagonal bandolier with violet cartridge sleeves and brass caps.
            for i in 0..<6 {
                let t=Float(i)/5
                let x=0.37-t*0.74,y=1.49-t*0.54
                for face:Float in [-1,1] {
                    part(x,y,face*0.31,0.2,0.22,0.09,navy,0.03,0,0)
                    part(x,y,face*0.38,0.105,0.16,0.1,0xb286ff,0.03,0,0)
                    part(x,y+0.1,face*0.38,0.1,0.055,0.09,gold,0.02,0,0)
                }
            }
        }
        if powers.contains(.shield) {
            // Tapered gold shield with a turquoise sun, fixed to the pack.
            for i in 0..<5 {
                let t=Float(i)
                part(0,1.38-t*0.126,0.68,0.76-t*t*0.033,0.14,0.11,gold,0.035,0,0)
            }
            part(0,1.23,0.75,0.45,0.41,0.07,0xb65418,0.08,0,0)
            part(0,1.23,0.8,0.29,0.29,0.09,0x37ebff,0.13,0,4)
        }
        for side:Float in [-1,1] {
            if powers.contains(.sprint) {
                let x=side*0.49
                part(x,1.03,0.47,0.24,0.57,0.28,navy,0.1,0,0)
                part(x,1.12,0.47,0.26,0.14,0.3,0x39efff,0.055,0,4)
                part(x,0.76,0.47,0.25,0.13,0.27,0x949fb8,0.04,0,0)
                if thrust>0 {
                    let flame=thrust*(0.41+0.07*sin(time*28))
                    part(x,0.71-flame/2,0.47,0.16,flame,0.17,0x50fbff,0.07,0,4)
                }
            }
            if powers.contains(.flight) && !open {
                // Fold the wings outboard of the pack until takeoff.
                for i in 0...5 {
                    let t=Float(i)
                    let z:Float=0.32+t*(0.04+0.02*sin(time*4))
                    let y:Float=1.47+t*0.105
                    part(side*(0.38+t*0.16),y-0.23,z,0.18,0.68-t*0.075,0.1,0x9625e6,0.04,0,0)
                    part(side*(0.38+t*0.16),y+0.1-t*0.038,z,0.2,0.11,0.14,0xff70ea,0.04,0,4)
                }
            }
        }
    }
}
