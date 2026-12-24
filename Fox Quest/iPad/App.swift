import UIKit
typealias NSView = UIView
typealias NSColor = UIColor
typealias NSFont = UIFont
typealias NSBezierPath = UIBezierPath
extension UIBezierPath {
    func line(to point:CGPoint){addLine(to:point)}
}

final class AppDelegate:UIResponder,UIApplicationDelegate {
    func application(_ application:UIApplication,configurationForConnecting session:UISceneSession,options:UIScene.ConnectionOptions)->UISceneConfiguration {
        let config=UISceneConfiguration(name:nil,sessionRole:session.role)
        config.delegateClass=GameWindow.self
        return config
    }
}

final class GameWindow:UIResponder,UIWindowSceneDelegate {
    var window:UIWindow?
    func scene(_ scene:UIScene,willConnectTo session:UISceneSession,options connectionOptions:UIScene.ConnectionOptions){
        guard let screen=scene as? UIWindowScene else{return}
        let window=UIWindow(windowScene:screen)
        window.rootViewController=GameController()
        self.window=window
        window.makeKeyAndVisible()
    }
}
class GameController:UIViewController {
    let game=Game(frame:CGRect(x:0,y:0,width:1000,height:700))
    override var prefersStatusBarHidden:Bool {true}
    override func viewDidLoad(){
        super.viewDidLoad()
        view.backgroundColor=color(0x13203e)
        view.addSubview(game)
        game.start()
    }
    override func viewDidLayoutSubviews(){
        super.viewDidLayoutSubviews()
        let area=view.safeAreaLayoutGuide.layoutFrame
        let scale=min(area.width/1000,area.height/700)
        game.center=CGPoint(x:area.midX,y:area.midY)
        game.transform=CGAffineTransform(scaleX:scale,y:scale)
    }
}
typealias NSRect = CGRect
typealias NSPoint = CGPoint
func NSMakeRect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->CGRect {
    CGRect(x:x,y:y,width:w,height:h)
}
