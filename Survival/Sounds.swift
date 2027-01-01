import AVFoundation

enum Cue:Int, CaseIterable {
    case countdown, go, bark, splash, leftStep, rightStep, success, burst, incorrect
    case pistol, carbine, blaster, smg, shotgun, sniper, arc, batThud
    var duration:Double {
        switch self {
        case .go:return 0.24
        case .bark:return 1
        case .splash:return 0.72
        case .incorrect:return 0.33
        case .success:return 0.46
        case .burst:return 0.32
        case .pistol:return 0.15
        case .carbine:return 0.18
        case .blaster:return 0.29
        case .smg:return 0.08
        case .shotgun:return 0.5
        case .sniper:return 0.73
        case .arc:return 0.25
        case .batThud:return 0.18
        default:return 0.115
        }
    }
    // Generate the clips once. Short attack and release ramps prevent clicks.
    func makeBuffer(_ format:AVAudioFormat)->AVAudioPCMBuffer {
        if self == .bark {
            let url=Bundle.main.url(forResource:"Woof",withExtension:"wav") ?? URL(fileURLWithPath:"Woof.wav")
            if let file=try? AVAudioFile(forReading:url),file.processingFormat==format,
               let clip=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(file.length)),
               (try? file.read(into:clip)) != nil {return clip}
        }
        let count=Int(duration*format.sampleRate)
        let buffer=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(count))!
        buffer.frameLength=buffer.frameCapacity
        let samples=buffer.floatChannelData![0]
        let tau=2*Double.pi
        let notes=[523.25,659.25,783.99,1046.50]
        var seed:UInt32=1241
        var softNoise=0.0
        for i in 0..<count {
            let t=Double(i)/format.sampleRate
            seed=seed &* 1664525 &+ 1013904223
            let noise=Double(seed)/Double(UInt32.max)*2-1
            softNoise += 0.18*(noise-softNoise)
            var sample=0.0
            switch self {
            case .countdown,.go:
                let hz:Double=self == .go ? 980:540
                sample=0.28*sin(tau*hz*t)*exp(-3*t/duration)
            case .bark:break
            case .splash:
                let wash=0.48*softNoise+0.12*noise
                sample=wash*min(1,t*40)*exp(-5*t)
                sample+=0.24*sin(tau*(105*t-160*t*t))*exp(-22*t)
                for j in 0..<8 {
                    let u=t-0.069*Double(j)-0.04
                    if u<0 {continue}
                    let hz=Double(390+(j*317)%820)
                    sample+=0.07*sin(tau*hz*u*(1+3*u))*exp(-64*u)
                }
            case .leftStep,.rightStep:
                let pitch:Double=self == .leftStep ? 142:122
                let tap=sin(tau*(pitch*t-275*t*t))
                sample=(0.105*tap+0.19*softNoise)*exp(-35*t)
            case .batThud:
                // A short wooden knock over a low, rapidly falling impact tone.
                let body=sin(tau*(91*t+1.15*(1-exp(-95*t))))
                let knock=sin(tau*248*t)
                sample=0.43*body*exp(-31*t)+0.19*knock*exp(-58*t)
                sample+=0.34*softNoise*exp(-83*t)
            case .pistol:
                let pop=sin(tau*(104*t+9*(1-exp(-47*t))))
                sample=0.32*pop*exp(-24*t)+0.25*noise*exp(-61*t)
            case .carbine:
                let snap=sin(tau*(155*t+2*(1-exp(-105*t))))
                sample=(0.23*snap+0.3*noise)*exp(-38*t)
                let u=t-0.058
                if u>0 {sample+=0.13*(sin(tau*905*u)+noise)*exp(-62*u)}
            case .blaster:
                let sweep=tau*(126*t+57*(1-exp(-19*t)))
                sample=(0.24*sin(sweep)+0.065*sin(sweep*2))*exp(-11*t)
            case .smg:
                let tick=sin(tau*(330*t-1350*t*t))
                sample=(0.19*tick+0.19*noise)*exp(-49*t)
            case .shotgun:
                let boom=sin(tau*(73*t+2.2*(1-exp(-48*t))))
                sample=(0.28*boom+0.42*softNoise)*exp(-14*t)
                for onset in [0.235,0.335] where t>onset {
                    let u=t-onset
                    sample+=0.18*(noise+softNoise)*sin(min(u*85,1.57))*exp(-35*u)
                }
            case .sniper:
                for (onset,gain) in [(0.0,1.0),(0.16,0.34),(0.33,0.13)] where t>=onset {
                    let u=t-onset
                    let ping=sin(tau*(685*u-310*u*u))
                    let crack=(0.36*noise+0.22*sin(tau*112*u))*exp(-34*u)
                    sample+=gain*(crack+0.085*ping*exp(-9*u))
                }
            case .arc:
                let buzz=sin(tau*195*t+2.8*sin(tau*87*t))
                let pulse=0.68+0.32*cos(tau*26*t)
                sample=(0.21*buzz+0.16*noise)*pulse*exp(-7*t)
            case .burst:
                let thump=sin(tau*(66*t+4*(1-exp(-36*t))))
                sample=(0.26*thump+0.34*softNoise)*exp(-13*t)
            case .incorrect:
                for (onset,hz) in [(0.0,392.0),(0.135,293.66)] {
                    let u=t-onset
                    if u<0 {continue}
                    let phase=tau*hz*u
                    let tone=sin(phase)+0.12*sin(2*phase)
                    sample+=0.165*tone*min(1,u*125)*exp(-16*u)
                }
            case .success:
                for (index,hz) in notes.enumerated(){
                    let u=t-0.075*Double(index)
                    if u<0 {continue}
                    let phase=tau*hz*u
                    let bell=sin(phase)+0.16*sin(2*phase)
                    sample+=0.18*bell*min(1,u*210)*exp(-12*u)
                }
            }
            samples[i]=Float(sample*min(1,t*700)*min(1,(duration-t)*85))
        }
        return buffer
    }
}

extension Game {
    var moanVolume:Float {
        guard mode == .play else{return 0}
        var nearest:Float=9
        for zombie in foes {
            let d=zombie.pos-pos
            nearest=min(nearest,sqrt(d.x*d.x+d.y*d.y+pow(zombie.height-feet,2)))
        }
        return 0.065*smoothProgress((9-nearest)/7)
    }
}

final class GameSounds {
    private let moan=Bundle.main.url(forResource:"ZombieMoan",withExtension:"wav")
        .flatMap {try? AVAudioPlayer(contentsOf:$0)}
    private var nextMoan:Float=0
    func updateMoan(_ game:Game){
        guard let player=moan else{return}
        let gain=game.effects ? game.moanVolume:0
        if gain==0 {
            if player.isPlaying {player.stop();player.currentTime=0}
            if game.mode != .play {nextMoan=0}
            return
        }
        player.volume=gain
        if !player.isPlaying && game.time>=nextMoan {
            player.currentTime=0
            player.play()
            nextMoan=game.time+Float.random(in:4.5...7)
        }
    }

    let engine=AVAudioEngine()
    let format=AVAudioFormat(standardFormatWithSampleRate:44100,channels:1)!
    let nodes=(0..<6).map{_ in AVAudioPlayerNode()}
    var clips=[AVAudioPCMBuffer]()
    var nextFire=1
    init(){
        nodes[0].volume=0.25 // Dedicated footstep channel
        clips=Cue.allCases.map{$0.makeBuffer(format)}
        for node in nodes {
            engine.attach(node)
            engine.connect(node,to:engine.mainMixerNode,format:format)
        }
    }
    func play(_ cue:Cue){
        if !engine.isRunning {
            do {try engine.start()} catch {return}
        }
        let index:Int
        switch cue {
        case .pistol,.carbine,.blaster,.smg,.shotgun,.sniper,.arc,.batThud:
            index=nextFire;nextFire=3-nextFire
        case .bark:index=5
        case .burst,.splash:index=4
        case .success,.incorrect:index=3
        default:index=0
        }
        let node=nodes[index]
        node.scheduleBuffer(clips[cue.rawValue],at:nil,options:.interrupts,completionHandler:nil)
        if !node.isPlaying {node.play()}
    }
}

func testSounds(){
    let game=Game()
    game.testing=true;game.start()
    let probe=Game()
    probe.mode = .play
    probe.foes=[Zombie(probe.pos+P(0,10))]
    precondition(probe.moanVolume==0)
    probe.foes[0].pos=probe.pos+P(0,5)
    let distant=probe.moanVolume
    probe.foes[0].pos=probe.pos
    let close=probe.moanVolume
    precondition(distant>0 && close>distant && close<0.1)
    probe.foes.append(Zombie(probe.pos))
    precondition(probe.moanVolume==close)
    probe.mode = .pause
    precondition(probe.moanVolume==0)
    if Bundle.main.bundleURL.pathExtension=="app" {
        let url=Bundle.main.url(forResource:"ZombieMoan",withExtension:"wav")!
        precondition((try! AVAudioFile(forReading:url)).length>0)
    }
    var cues=[Cue]()
    game.playSound={cues.append($0)}
    game.tick(0.1);precondition(cues.isEmpty)
    game.keys=["up"]
    for _ in 0..<6 {game.tick(0.1)}
    precondition(cues == [.leftStep,.rightStep])
    game.jump();game.tick(0.1);precondition(cues.count==2)
    game.bag.ammo=1;game.shoot();game.cooldown=0;game.shoot()
    precondition(cues.count==3 && cues.last == .pistol)
    game.answer="x";game.check();precondition(cues.count==4 && cues.last == .incorrect)
    game.answer=game.word.text;game.check()
    game.remainingBoxes=[0,1]
    game.pos=game.world.crates[0];game.openBox()
    game.answer=game.word.text;game.finishBox()
    precondition(cues.suffix(2)==[.success,.success] && cues.count==6)
    game.mode = .play;game.pos=game.world.crates[1];game.openBox()
    game.answer="x";game.finishBox();precondition(cues.count==7 && cues.last == .incorrect)
    game.foes=[]
    cues.removeAll()
    game.bag.ammo=1;game.cooldown=0
    game.shoot()
    precondition(game.mode == .result && game.bag.ammo==1 && cues.isEmpty)
    game.mode = .play
    for i in Weapon.catalog.indices where i != Weapon.grenadeIndex {
        game.bag.gun=i; game.bag.ammo=1; game.cooldown=0; game.shoot()
    }
    precondition(cues == [.pistol,.carbine,.blaster,.smg,.shotgun,.sniper,.arc])
    game.start(seed:1);cues.removeAll()
    game.equip(Weapon.batIndex)
    game.shoot()
    precondition(cues.isEmpty)
    game.foes=[Zombie(game.pos+game.forward*1.2)]
    game.cooldown=0;game.shoot();game.shoot()
    precondition(cues == [.batThud] && game.foes[0].hp==Zombie.maxHP-1)
    game.foes[0].pos=game.pos+game.forward*3
    game.cooldown=0;game.shoot()
    precondition(cues == [.batThud])
    print("Passed silent bat misses and single contact thud checks")
    let format=AVAudioFormat(standardFormatWithSampleRate:44100,channels:1)!
    for sound in Cue.allCases {
        let clip=sound.makeBuffer(format)
        let samples=UnsafeBufferPointer(start:clip.floatChannelData![0],count:Int(clip.frameLength))
        let peak=samples.map{abs($0)}.max()!
        precondition(peak>0.04 && peak<1 && abs(samples.last!)<0.001)
    }
    game.start();cues.removeAll()
    let dogStart=game.dog.pose(0).0
    game.foes=[Zombie(dogStart+P(0,-6))]
    game.updateDog(0.05)
    precondition(!game.dog.following && cues.isEmpty)
    game.pos=dogStart+P(0,Tuning.Dog.approach)
    game.updateDog(0.05);game.updateDog(0.05)
    precondition(game.dog.following && cues == [.bark] && abs(length(game.pos-game.dog.position)-Tuning.Dog.followingGap)<0.001)
    game.time+=Tuning.Dog.barkInterval
    game.effects=false;game.updateDog(0.05)
    precondition(cues == [.bark])
    game.effects=true;game.updateDog(0.05)
    precondition(cues == [.bark,.bark])
    let waiting=game.dog.position
    game.pos=waiting+P(0,Tuning.Dog.separation+1)
    game.updateDog(0.1)
    game.time+=5
    game.pos=waiting+P(0,Tuning.Dog.approach+1)
    game.updateDog(0.1)
    precondition(!game.dog.following && game.dog.pose(game.time).0==waiting && game.dog.trail.isEmpty)
    game.pos=waiting+P(0,2);game.updateDog(0.1)
    precondition(game.dog.following)
    let house=game.world.buildings[0]
    game.dog.position=house.point(P(0,9))
    game.pos=house.point(P(0,5));game.updateDog(0.1)
    precondition(!game.dog.following && game.dog.position==house.point(P(0,9)))
    game.pos=house.point(P(0,7));game.updateDog(0.1)
    precondition(game.dog.following)
    game.start();precondition(!game.dog.following)
    print("Passed sound generation and playback event checks")
}
