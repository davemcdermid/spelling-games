import UIKit
import MetalKit
import AVFoundation

@main
final class AppDelegate:UIResponder,UIApplicationDelegate {
    func application(_ application:UIApplication,configurationForConnecting session:UISceneSession,options:UIScene.ConnectionOptions)->UISceneConfiguration {
        let config=UISceneConfiguration(name:nil,sessionRole:session.role)
        config.delegateClass=IslandWindow.self
        return config
    }
}

final class IslandWindow:UIResponder,UIWindowSceneDelegate {
    var window:UIWindow?
    func scene(_ scene:UIScene,willConnectTo session:UISceneSession,options connectionOptions:UIScene.ConnectionOptions){
        guard let screen=scene as? UIWindowScene else{return}
        let window=UIWindow(windowScene:screen)
        window.rootViewController=IslandController()
        self.window=window
        window.makeKeyAndVisible()
    }
    func sceneWillResignActive(_ scene:UIScene){
        (window?.rootViewController as? IslandController)?.suspend()
    }
    func sceneDidBecomeActive(_ scene:UIScene){
        (window?.rootViewController as? IslandController)?.resume()
    }
}

final class IslandController:UIViewController,MTKViewDelegate {
    let game=Game()
    let sounds=GameSounds()
    private var last=CACurrentMediaTime()
    private var scene:Scene!
    private var hud:TouchHUD!
    override var prefersStatusBarHidden:Bool {true}
    override var prefersHomeIndicatorAutoHidden:Bool {true}
    override func viewDidLoad(){
        super.viewDidLoad()
        game.loadSettings(.standard)
        game.playSound=sounds.play
        game.selectList(WordList.selected(.standard),defaults:.standard)
        game.bestTimes=UserDefaults.standard.array(forKey:Game.scoreKey) as? [Int] ?? []
        game.start();game.mode = .intro
        scene=Scene(game,MTLCreateSystemDefaultDevice()!)
        scene.autoResizeDrawable=false
        scene.delegate=self
        scene.preferredFramesPerSecond=60
        hud=TouchHUD(game)
        hud.controller=self
        view.addSubview(scene)
        view.addSubview(hud)
    }
    override func viewDidLayoutSubviews(){
        super.viewDidLayoutSubviews()
        scene.frame=view.bounds;hud.frame=view.bounds
        let scale=min(view.contentScaleFactor,1600/max(1,view.bounds.width))
        scene.drawableSize=CGSize(width:round(view.bounds.width*scale),height:round(view.bounds.height*scale))
        hud.resize()
    }
    func suspend(){
        UIApplication.shared.isIdleTimerDisabled=false
        scene?.isPaused=true
        hud?.resetTouches()
        hud?.stopVoice()
        if game.mode == .play {hud.handle("esc")}
        sounds.updateMoan(game)
    }
    func resume(){
        last=CACurrentMediaTime()
        scene?.isPaused=false
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
    func draw(in view:MTKView){
        let now=CACurrentMediaTime()
        game.tick(Float(min(0.08,now-last)))
        let awake=game.keepDisplayAwake && self.view.window?.windowScene?.activationState == .foregroundActive
        if UIApplication.shared.isIdleTimerDisabled != awake {UIApplication.shared.isIdleTimerDisabled=awake}
        sounds.updateMoan(game)
        last=now
        scene.render()
        hud.aim=scene.aimPoint;hud.target=scene.targetIndex
        if game.mode != .play || game.downed || game.coop?.reconnecting==true {hud.resetTouches()}
        hud.setNeedsDisplay()
    }
}

final class TouchHUD:UIView,GameControls {
    let g:Game, review=Review(), controls=TouchControls()
    weak var controller:UIViewController?
    private let voice=AVSpeechSynthesizer()
    private var promptID=0
    private var scale:CGFloat=1
    private var panel=Panel(width:1024,height:768)
    var aim:P?,target:Int?
    required init?(coder:NSCoder){fatalError()}
    init(_ game:Game){
        g=game
        super.init(frame:.zero)
        isOpaque=false;isMultipleTouchEnabled=true
        contentMode = .redraw
    }
    func resize(){
        guard bounds.width>0,bounds.height>0 else{return}
        resetTouches()
        scale=min(bounds.width/940,bounds.height/680)
        panel=Panel(width:bounds.width/scale,height:bounds.height/scale)
        setNeedsDisplay()
    }
    func activate(_ list:WordList){
        stopVoice()
        g.selectList(list,defaults:.standard)
    }
    func stopVoice(){
        promptID+=1;voice.stopSpeaking(at:.immediate)
    }
    func say(){
        stopVoice()
        guard let speaker=AVSpeechSynthesisVoice(language:g.spanish ? "es-ES":"en-GB") else {
            if g.spanish {g.note="Translate the English clue into Spanish"}
            else if g.mode == .mystery {g.audioUnavailable()}
            else {g.hint=true}
            return
        }
        for (i,text) in [g.word.text,g.word.phrase,g.word.text].enumerated() where !text.isEmpty {
            let speech=AVSpeechUtterance(string:text)
            speech.voice=speaker;speech.rate=g.spanish ? 0.41:0.45
            speech.preUtteranceDelay=i==2 ? 1:i==1 ? 0.35:0
            voice.speak(speech)
        }
    }
    func nextPrompt(){
        let id=promptID
        DispatchQueue.main.asyncAfter(deadline:.now()+Cue.success.duration+0.08){[weak self] in
            guard let self=self,self.g.mode == .spell,self.promptID==id else{return}
            self.say()
        }
    }
    func resetTouches(){controls.clear(g)}
    private func point(_ touch:UITouch)->CGPoint {
        let p=touch.location(in:self)
        return CGPoint(x:p.x/scale,y:p.y/scale)
    }
    private func share(){
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("Spell to Survive "+g.progress.list.rawValue+".csv")
        do {try g.progress.csv.write(to:url,atomically:true,encoding:.utf8)}
        catch {
            let alert=UIAlertController(title:"Could not export progress",message:error.localizedDescription,preferredStyle:.alert)
            alert.addAction(UIAlertAction(title:"OK",style:.default))
            controller?.present(alert,animated:true)
            return
        }
        let sheet=UIActivityViewController(activityItems:[url],applicationActivities:nil)
        sheet.popoverPresentationController?.sourceView=self
        sheet.popoverPresentationController?.sourceRect=CGRect(x:bounds.midX,y:bounds.midY,width:1,height:1)
        controller?.present(sheet,animated:true)
    }
    override func touchesBegan(_ touches:Set<UITouch>,with event:UIEvent?){
        for touch in touches {
            guard panel.acceptsTouches(for:g) else{break}
            let p=point(touch)
            let action=g.coop?.reconnecting != true && g.mode == .play && panel.radarFrame.contains(p) ? "m":(panel.hit(p) ?? "look")
            switch action {
            case "fire","move","look":
                controls.begin(ObjectIdentifier(touch).hashValue,action:action,point:p,origin:panel.joystick,game:g)
            case "share":share()
            case "shop0","shop1","shop2":
                g.tab=Int(action.suffix(1))!;g.note=""
            default:handle(action)
            }
            if g.mode != .play {resetTouches()}
        }
        setNeedsDisplay()
    }
    override func touchesMoved(_ touches:Set<UITouch>,with event:UIEvent?){
        for t in touches {controls.move(ObjectIdentifier(t).hashValue,point:point(t),origin:panel.joystick,game:g)}
    }
    override func touchesEnded(_ touches:Set<UITouch>,with event:UIEvent?){
        for t in touches {controls.end(ObjectIdentifier(t).hashValue,game:g)}
    }
    override func touchesCancelled(_ touches:Set<UITouch>,with event:UIEvent?){touchesEnded(touches,with:event)}
    private func color(_ rgb:Int)->UIColor {
        UIColor(red:CGFloat(rgb>>16)/255,green:CGFloat(rgb>>8 & 255)/255,blue:CGFloat(rgb & 255)/255,alpha:1)
    }
    override func draw(_ rect:CGRect){
        guard let ctx=UIGraphicsGetCurrentContext() else{return}
        ctx.clear(bounds)
        if g.showingDeath {return}
        ctx.scaleBy(x:scale,y:scale)
        let area=CGRect(x:0,y:0,width:panel.width,height:panel.height)
        if g.mode != .play {
            color(0x031428).withAlphaComponent(0.53).setFill();ctx.fill(area)
        } else if g.scoped {
            let radius=min(panel.width,panel.height)*0.37
            let rim=UIBezierPath(ovalIn:CGRect(x:panel.x-radius,y:panel.y-radius,width:radius*2,height:radius*2))
            let shade=UIBezierPath(rect:area);shade.append(rim);shade.usesEvenOddFillRule=true
            UIColor.black.withAlphaComponent(0.65).setFill();shade.fill()
            color(Panel.mint).setStroke();rim.lineWidth=2;rim.stroke()
            UIColor.black.setFill()
            ctx.fill(CGRect(x:panel.x-radius,y:panel.y-1,width:radius*2,height:2))
            ctx.fill(CGRect(x:panel.x-1,y:panel.y-radius,width:2,height:radius*2))
        }
        if g.mode == .play && g.hurt>1.66 {UIColor.red.withAlphaComponent(0.2).setFill();ctx.fill(area)}
        panel.layout(g,review,aim:aim,target:target)
        if g.mode == .play {g.drawRadar(ctx,in:panel.radarFrame)}
        if g.mode == .map {g.drawIslandMap(ctx,in:area)}
        for item in panel.items {paint(item)}
    }
    private func paint(_ item:Panel.Item){
        let frame=item.frame
        var foreground=color(item.color)
        let style=item.style
        if style != .text {
            let round=style == .circle || style == .marker || style == .warning
            let path=UIBezierPath(roundedRect:frame,cornerRadius:round ? frame.width/2:15)
            var background=color(0x204461).withAlphaComponent(0.94)
            switch style {
            case .panel:background=color(0x0d2339).withAlphaComponent(0.96)
            case .primary:background=color(Panel.mint);foreground=color(0x102338)
            case .warning:background=color(g.keys.contains(" ") ? 0xffaa46:0xd53e4c)
            case .circle:background=foreground.withAlphaComponent(item.action.isEmpty ? 0.85:0.16)
            case .marker,.meter:background=foreground
            default:break
            }
            background.setFill();path.fill()
            if style != .panel && style != .meter {
                UIColor.white.withAlphaComponent(style == .marker ? 1:0.36).setStroke()
                path.lineWidth=style == .marker ? 2:1;path.stroke()
            }
        }
        guard !item.text.isEmpty else{return}
        let font=UIFont.systemFont(ofSize:item.size,weight:item.size>24 ? .black:.bold)
        let attr:[NSAttributedString.Key:Any]=[.font:font,.foregroundColor:foreground]
        let text=item.text as NSString
        let size=text.size(withAttributes:attr)
        let fit=min(1,(frame.width-6)/max(1,size.width))
        guard let ctx=UIGraphicsGetCurrentContext() else{return}
        ctx.saveGState();ctx.translateBy(x:frame.midX,y:frame.midY);ctx.scaleBy(x:fit,y:fit)
        text.draw(at:CGPoint(x:-size.width/2,y:-size.height/2),withAttributes:attr)
        ctx.restoreGState()
    }
}
