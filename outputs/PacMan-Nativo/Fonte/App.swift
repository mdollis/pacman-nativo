import AppKit
import SpriteKit
import GameController
import AVFoundation

let appVersion="1.3.0"
let yellow=NSColor(calibratedRed:1,green:0.86,blue:0.12,alpha:1)
let blue=NSColor(calibratedRed:0.1,green:0.25,blue:0.95,alpha:1)
let ghostColors:[NSColor]=[.systemRed,NSColor(calibratedRed:1,green:0.65,blue:0.84,alpha:1),.cyan,.orange]
let unit:CGFloat=24

final class Audio {
    let engine=AVAudioEngine(),player=AVAudioPlayerNode()
    var muted=UserDefaults.standard.bool(forKey:"mute"),lastDot=0.0
    init(){let format=AVAudioFormat(standardFormatWithSampleRate:44100,channels:1)!;engine.attach(player);engine.connect(player,to:engine.mainMixerNode,format:format);try? engine.start();player.play()}
    func tone(_ start:Double,_ end:Double,_ duration:Double=0.09,_ volume:Double=0.13){
        guard !muted,engine.isRunning,let format=AVAudioFormat(standardFormatWithSampleRate:44100,channels:1),let buffer=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(44100*duration)) else {return}
        buffer.frameLength=buffer.frameCapacity
        guard let samples=buffer.floatChannelData?[0] else {return}
        var phase=0.0
        for i in 0..<Int(buffer.frameLength){let t=Double(i)/Double(buffer.frameLength);phase+=2*Double.pi*(start+(end-start)*t)/44100;let envelope=min(1,t*30)*pow(1-t,1.6);samples[i]=Float(sin(phase)*volume*envelope)}
        player.scheduleBuffer(buffer)
    }
    func play(_ name:String,_ time:Double){switch name {
    case "dot":if time-lastDot>0.07 {lastDot=time;tone(Int(time*15)%2==0 ? 520:360,150,0.06,0.12)}
    case "power":tone(160,750,0.3)
    case "ghost","fruit":tone(600,1400,0.2)
    case "death":tone(700,50,0.9)
    case "start","extra","clear":for n in [523.25,659.25,783.99,1046.5]{tone(n,n,0.1,0.09)}
    default:break}}
    func toggle(){muted.toggle();UserDefaults.standard.set(muted,forKey:"mute");if muted {player.stop();player.play()}}
}

final class ArcadeScene:SKScene {
    let game=Game(),sound=Audio()
    let walls=SKNode(),dots=SKNode(),actors=SKNode(),hud=SKNode(),overlay=SKNode(),effects=SKNode()
    var pelletNodes=[Tile:SKShapeNode]()
    var ghostNodes=[SKNode](),pac=SKShapeNode(),fruitNode=SKNode()
    let scoreLabel=SKLabelNode(fontNamed:"Menlo-Bold"),bestLabel=SKLabelNode(fontNamed:"Menlo-Bold"),levelLabel=SKLabelNode(fontNamed:"Menlo-Bold"),statusLabel=SKLabelNode(fontNamed:"Menlo"),message=SKLabelNode(fontNamed:"Menlo-Bold")
    var livesNode=SKNode()
    var last=0.0,acc=0.0,clock=0.0
    var best=UserDefaults.standard.integer(forKey:"best")
    var lastState:State?=nil,lastLevel=0,lastLives = -1,lastScore = -1,lastFruit = -1
    var controller:GCController?=nil,aWas=false,menuWas=false
    var lastControllerCheck=0.0,inputEvents=0
    var controllerAxes="SEM SINAL",lastControllerDirection:Int?=nil
    var diagnostic=false,diagnosticPrevious:State?=nil
    var diagnosticLabels=[SKLabelNode]()
    var directionLock=NSLock(),pendingDirection:Int?=nil

    var controllerText="TECLADO",lastInput="—"
    var overlayButton=CGRect(x:190,y:365,width:340,height:58)
    var muteButton=CGRect(x:618,y:12,width:88,height:36)
    var fullButton=CGRect(x:14,y:12,width:92,height:36)
    var notice: String?=nil
    var observers=[NSObjectProtocol]()
    override init(size:CGSize){super.init(size:size);scaleMode = .aspectFit;backgroundColor = .black}
    required init?(coder:NSCoder){fatalError("init(coder:) is not supported")}
    override func didMove(to view:SKView){
        if walls.parent != nil {return}
        for node in [walls,dots,actors,effects,hud,overlay]{addChild(node)}
        walls.zPosition=0;dots.zPosition=1;actors.zPosition=3;effects.zPosition=4;hud.zPosition=5;overlay.zPosition=10
        makeMaze();makeHUD()
        pac.fillColor=yellow;pac.strokeColor = .clear;actors.addChild(pac)
        for _ in 0..<4 {let n=SKNode();actors.addChild(n);ghostNodes.append(n)}
        actors.addChild(fruitNode)
        game.event = {[weak self] e in guard let self else{return};self.sound.play(e.name,self.clock);if e.points>0 {self.popup(e)};if e.name=="start" {self.notice=nil}}
        for name in [NSNotification.Name.GCControllerDidConnect,NSNotification.Name.GCControllerDidDisconnect] {
            observers.append(NotificationCenter.default.addObserver(forName:name,object:nil,queue:.main){[weak self] _ in self?.refreshController()})
        }
        GCController.shouldMonitorBackgroundEvents=true;refreshController();GCController.startWirelessControllerDiscovery(completionHandler:nil)
        rebuildPellets();render()
    }
    @discardableResult func label(_ text:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat=16,_ color:NSColor = .white,_ parent:SKNode?=nil)->SKLabelNode {
        let l=SKLabelNode(fontNamed:"Menlo-Bold");l.text=text;l.fontSize=size;l.fontColor=color;l.position=CGPoint(x:x,y:y);(parent ?? hud).addChild(l);return l
    }
    func point(_ x:Double,_ y:Double)->CGPoint {CGPoint(x:24+(x+0.5)*24,y:96+(30-y+0.5)*24)}
    func makeMaze(){
        let path=CGMutablePath()
        func wall(_ x:Int,_ y:Int)->Bool {x>=0 && x<28 && y>=0 && y<31 && maze[y][x]=="#"}
        var edges=[Tile:[Tile]]()
        func edge(_ x:Int,_ y:Int,_ a:Int,_ b:Int){edges[Tile(x:x,y:y),default:[]].append(Tile(x:a,y:b))}
        for y in 0..<31 {for x in 0..<28 where wall(x,y) {
            if !wall(x,y-1){edge(x,y,x+1,y)}
            if !wall(x+1,y){edge(x+1,y,x+1,y+1)}
            if !wall(x,y+1){edge(x+1,y+1,x,y+1)}
            if !wall(x-1,y){edge(x,y+1,x,y)}
        }}
        func vertex(_ t:Tile)->CGPoint {CGPoint(x:24+t.x*24,y:840-t.y*24)}
        while let start=edges.first?.key {
            path.move(to:vertex(start));var current=start
            repeat {
                guard var list=edges[current],let next=list.popLast() else {break}
                if list.isEmpty {edges.removeValue(forKey:current)}else{edges[current]=list}
                path.addLine(to:vertex(next));current=next
            }while current != start
            path.closeSubpath()
        }
        let stroke=SKShapeNode(path:path);stroke.strokeColor=blue;stroke.lineWidth=2.1;stroke.lineCap = .round;stroke.lineJoin = .round;stroke.glowWidth=0.45;walls.addChild(stroke)
        let door=SKShapeNode(rectOf:CGSize(width:48,height:3));door.fillColor = .systemPink;door.strokeColor = .clear;door.position=CGPoint(x:360,y:540);walls.addChild(door)
    }
    func makeHUD(){
        label("1UP",115,905,15);label("HIGH SCORE",360,905,15);label("FASE",607,905,15)
        for (l,x) in [(scoreLabel,CGFloat(115)),(bestLabel,CGFloat(360)),(levelLabel,CGFloat(607))]{l.fontSize=23;l.position=CGPoint(x:x,y:875);hud.addChild(l)}
        bestLabel.fontColor=yellow
        hud.addChild(livesNode)
        statusLabel.fontSize=12;statusLabel.fontColor=NSColor(white:0.6,alpha:1);statusLabel.position=CGPoint(x:360,y:23);hud.addChild(statusLabel)
        message.fontSize=19;message.fontColor=yellow;message.position=point(13.5,17.2);actors.addChild(message)
        label("F  TELA CHEIA",66,23,10,NSColor(white:0.55,alpha:1));label("M  SOM",663,23,10,NSColor(white:0.55,alpha:1))
    }
    func rebuildPellets(){dots.removeAllChildren();pelletNodes.removeAll();for (t,c) in game.pellets {let d=SKShapeNode(circleOfRadius:c=="o" ? 6.2 : 2.2);d.fillColor=NSColor(calibratedRed:1,green:0.82,blue:0.65,alpha:1);d.strokeColor = .clear;d.position=point(Double(t.x),Double(t.y));dots.addChild(d);pelletNodes[t]=d}}
    func refreshController(){
        let found=GCController.current?.extendedGamepad != nil ? GCController.current : GCController.controllers().first(where:{$0.extendedGamepad != nil})
        if found === controller {return}
        let old=controller
        old?.extendedGamepad?.valueChangedHandler=nil
        controller=found
        if let c=controller,let pad=c.extendedGamepad {
            c.playerIndex = .index1;c.handlerQueue = .main
            controllerText=pad is GCDualSenseGamepad ? "DUALSENSE" : pad is GCDualShockGamepad ? "DUALSHOCK 4" : "CONTROLE"
            notice=nil
            pad.valueChangedHandler = {[weak self] p,_ in
                guard let self else{return}
                let d=InputDirection.resolve(dx:p.dpad.xAxis.value,dy:p.dpad.yAxis.value,ax:p.leftThumbstick.xAxis.value,ay:p.leftThumbstick.yAxis.value)
                self.directionLock.lock();self.inputEvents+=1;if let d {self.pendingDirection=d};self.directionLock.unlock()
            }
            aWas=pad.buttonA.isPressed;menuWas=pad.buttonMenu.isPressed
        }else{
            controllerText="CONTROLE NÃO DETECTADO";controllerAxes="SEM SINAL"
            if old != nil && game.state != .title && game.state != .over && game.state != .paused {game.pause();notice="Controle desconectado. Reconecte ou use o teclado."}
            aWas=false;menuWas=false
        }
        lastState=nil
    }
    func pollController(){
        if clock-lastControllerCheck>1 {lastControllerCheck=clock;refreshController()}
        guard let pad=controller?.extendedGamepad else {return}
        let snapshot=pad.capture()
        let dx=snapshot.dpad.xAxis.value,dy=snapshot.dpad.yAxis.value,ax=snapshot.leftThumbstick.xAxis.value,ay=snapshot.leftThumbstick.yAxis.value
        controllerAxes=String(format:"D-PAD  %+.2f  %+.2f     STICK  %+.2f  %+.2f",dx,dy,ax,ay)
        directionLock.lock();let queued=pendingDirection;pendingDirection=nil;directionLock.unlock()
        if let d=queued ?? InputDirection.resolve(dx:dx,dy:dy,ax:ax,ay:ay) {
            if !diagnostic {game.setDirection(d)}
            lastInput=["↑","←","↓","→"][d];lastControllerDirection=d
        }
        let a=snapshot.buttonA.isPressed,menu=snapshot.buttonMenu.isPressed
        if !diagnostic {
            if a && !aWas {startOrResume()}
            if menu && !menuWas {togglePause()}
        }
        aWas=a;menuWas=menu
    }
    func toggleDiagnostic(){
        diagnostic.toggle()
        if diagnostic {diagnosticPrevious=game.state;if game.state != .title && game.state != .over && game.state != .paused {game.pause()}}
        else if let previous=diagnosticPrevious {game.state=previous;diagnosticPrevious=nil}
        lastState=nil
    }
    func renderDiagnostic(){
        if diagnosticLabels.isEmpty {
            overlay.removeAllChildren();let bg=SKShapeNode(rect:CGRect(x:0,y:0,width:720,height:936));bg.fillColor = .black;bg.strokeColor = .clear;overlay.addChild(bg)
            label("TESTE DO CONTROLE",360,770,31,yellow,overlay)
            for i in 0..<7 {diagnosticLabels.append(label("",360,665-CGFloat(i)*55,i==4 ? 42:14,.white,overlay))}
            label("Mova o direcional nas quatro direções.",360,210,14,.white,overlay)
            label("Os valores e a seta devem mudar a cada comando.",360,180,12,.white,overlay)
            label("C  VOLTAR AO JOGO",360,105,16,yellow,overlay)
        }
        let list=GCController.controllers()
        diagnosticLabels[0].text="CONTROLES RECONHECIDOS PELO macOS: \(list.count)"
        diagnosticLabels[1].text=controller?.vendorName ?? "Nenhum controle conectado ao GameController"
        diagnosticLabels[2].text=controllerAxes
        directionLock.lock();let events=inputEvents;directionLock.unlock()
        diagnosticLabels[3].text="EVENTOS RECEBIDOS: \(events)"
        diagnosticLabels[4].text=lastControllerDirection.map{["↑","←","↓","→"][$0]} ?? "—"
        diagnosticLabels[5].text="✕: \(aWas ? "PRESSIONADO" : "SOLTO")    OPTIONS: \(menuWas ? "PRESSIONADO" : "SOLTO")"
        diagnosticLabels[6].text=controller == nil ? "Conecte o controle por USB ou Bluetooth ao Mac." : "Conexão ativa. Teste cada direção e os botões."
    }
    func startOrResume(){if game.state == .title || game.state == .over {effects.removeAllChildren();game.start()}else if game.state == .paused {notice=nil;game.pause()}}
    func restart(){effects.removeAllChildren();game.start();rebuildPellets();lastState=nil}
    func togglePause(){if game.state == .title || game.state == .over {startOrResume()}else{notice=nil;game.pause()}}
    func loseFocus(){if game.state != .title && game.state != .over && game.state != .paused {game.pause()}}
    override func keyDown(with event:NSEvent){
        let key=event.charactersIgnoringModifiers?.lowercased() ?? ""
        let arrows:[UInt16:Int]=[126:0,123:1,125:2,124:3]
        let letters=["w":0,"a":1,"s":2,"d":3]
        if let d=arrows[event.keyCode] ?? letters[key] {game.setDirection(d);lastInput=["↑","←","↓","→"][d];return}
        if event.isARepeat {return}
        if event.keyCode==36 {startOrResume()}
        else if key=="p" || key==" " || event.keyCode==53 {togglePause()}
        else if key=="f" {view?.window?.toggleFullScreen(nil)}
        else if key=="m" {sound.toggle()}
        else if key=="c" {toggleDiagnostic()}
    }
    override func mouseDown(with event:NSEvent){let p=event.location(in:self);if [.title,.paused,.over].contains(game.state) && overlayButton.contains(p){startOrResume()}else if muteButton.contains(p){sound.toggle()}else if fullButton.contains(p){view?.window?.toggleFullScreen(nil)}}
    override func update(_ currentTime:TimeInterval){
        clock=currentTime
        let dt=last>0 ? min(0.1,currentTime-last):0;last=currentTime
        pollController();acc+=dt
        while acc>=1.0/120 {game.update(1.0/120);acc-=1.0/120}
        render()
    }
    func pacPath(_ r:CGFloat,_ direction:Int,_ mouth:CGFloat)->CGPath {
        let a:CGFloat=[.pi/2,.pi,-.pi/2,0][direction]
        let p=CGMutablePath();p.move(to:.zero);p.addArc(center:.zero,radius:r,startAngle:a+mouth,endAngle:a+2 * .pi-mouth,clockwise:false);p.closeSubpath();return p
    }
    func eye(_ x:CGFloat,_ y:CGFloat,_ rx:CGFloat,_ ry:CGFloat,_ color:NSColor,_ parent:SKNode){let n=SKShapeNode(ellipseOf:CGSize(width:rx*2,height:ry*2));n.position=CGPoint(x:x,y:y);n.fillColor=color;n.strokeColor = .clear;parent.addChild(n)}
    func drawGhost(_ node:SKNode,_ g:Actor,_ r:CGFloat=14){
        node.removeAllChildren()
        let frightened=g.frightened && g.mode != .eyes,flash=frightened && game.fright<2 && Int(clock*7)%2==0
        if g.mode != .eyes {
            let p=CGMutablePath();p.move(to:CGPoint(x:-r,y:-r));p.addLine(to:CGPoint(x:-r,y:0));p.addArc(center:.zero,radius:r,startAngle:.pi,endAngle:0,clockwise:true);p.addLine(to:CGPoint(x:r,y:-r))
            for i in stride(from:5,through:0,by:-1){p.addLine(to:CGPoint(x:-r+CGFloat(i)*r*0.4,y:-r+(i%2==Int(clock*8)%2 ? 4:0)))};p.closeSubpath()
            let body=SKShapeNode(path:p);body.fillColor=frightened ? (flash ? .white : blue) : ghostColors[g.id];body.strokeColor = .clear;node.addChild(body)
        }
        if frightened {let c:NSColor=flash ? .systemRed : .white;eye(-5,1,1.7,1.7,c,node);eye(5,1,1.7,1.7,c,node);let p=CGMutablePath();for i in 0..<6 {let a=CGPoint(x:-7+CGFloat(i)*2.8,y:-6+CGFloat(i%2)*2);if i==0{p.move(to:a)}else{p.addLine(to:a)}};let mouth=SKShapeNode(path:p);mouth.lineWidth=1.4;mouth.strokeColor=c;node.addChild(mouth)}
        else {let d=vectors[g.direction];for sign:CGFloat in [-1,1] {eye(sign*5,3,4,5,.white,node);eye(sign*5+CGFloat(d.x)*1.8,3-CGFloat(d.y)*2,2.1,2.5,NSColor(calibratedRed:0.06,green:0.18,blue:0.8,alpha:1),node)}}
    }
    func drawFruit(_ node:SKNode,_ kind:Int){
        node.removeAllChildren()
        if kind==0 {
            eye(-6,-3,5.5,6.5,.systemRed,node);eye(6,-6,5.5,6.5,.systemRed,node)
            let p=CGMutablePath();p.move(to:CGPoint(x:-6,y:2));p.addQuadCurve(to:CGPoint(x:5,y:14),control:CGPoint(x:-3,y:14));p.addQuadCurve(to:CGPoint(x:6,y:0),control:CGPoint(x:8,y:10));let stem=SKShapeNode(path:p);stem.strokeColor = .systemGreen;stem.lineWidth=2;node.addChild(stem)
            eye(-7,-1,1.3,1.8,.white,node);eye(5,-4,1.3,1.8,.white,node)
        } else if kind==7 {let p=CGMutablePath();p.addEllipse(in:CGRect(x:-7,y:0,width:14,height:14));p.move(to:.zero);p.addLine(to:CGPoint(x:0,y:-13));p.addLine(to:CGPoint(x:8,y:-13));p.move(to:CGPoint(x:0,y:-8));p.addLine(to:CGPoint(x:6,y:-8));let n=SKShapeNode(path:p);n.strokeColor=yellow;n.lineWidth=4;node.addChild(n)}
        else {let icons=["","🍓","🍊","🍎","🍈","🚀","🔔",""];let l=SKLabelNode(text:icons[kind]);l.fontSize=27;l.verticalAlignmentMode = .center;node.addChild(l)}
    }
    func popup(_ e:GameEvent){let l=label(String(e.points),0,0,18,.cyan,effects);l.position=point(e.x,e.y);l.run(.sequence([.group([.moveBy(x:0,y:15,duration:0.9),.fadeOut(withDuration:0.9)]),.removeFromParent()]))}
    func updateOverlay(){
        overlay.removeAllChildren()
        guard [.title,.paused,.over].contains(game.state) else{return}
        let shade=SKShapeNode(rect:CGRect(x:0,y:0,width:720,height:936));shade.fillColor=NSColor(white:0,alpha:0.87);shade.strokeColor = .clear;overlay.addChild(shade)
        label(game.state == .title ? "PAC-MAN" : game.state == .paused ? "PAUSA" : "GAME OVER",360,650,game.state == .title ? 65 : 44,yellow,overlay)
        if game.state == .title {
            for i in 0..<4 {let g=Actor(0,0,3,i),n=SKNode();n.position=CGPoint(x:288+i*48,y:575);drawGhost(n,g,16);overlay.addChild(n)}
            label("O labirinto clássico. Agora nativo no Mac.",360,513,14,.white,overlay)
        }else {label(game.state == .over ? "PONTOS \(game.score)   ·   FASE \(game.level)" : notice ?? "Aperte ✕, Enter ou P para continuar.",360,548,notice == nil ? 15 : 12,.white,overlay)}
        let button=SKShapeNode(rect:overlayButton,cornerRadius:8);button.fillColor=yellow;button.strokeColor = .clear;overlay.addChild(button)
        label(game.state == .paused ? "CONTINUAR" : "JOGAR",360,385,22,.black,overlay)
        label("✕ NO CONTROLE   /   ENTER NO TECLADO",360,330,12,NSColor(white:0.65,alpha:1),overlay)
        label("DIRECIONAL / ANALÓGICO     SETAS / WASD",360,260,12,.white,overlay)
        label("OPTIONS / P  PAUSA     F  TELA CHEIA     M  SOM",360,231,11,NSColor(white:0.55,alpha:1),overlay)
        label("C: TESTAR CONTROLE    ·    VIDA EXTRA: 10.000",360,170,11,NSColor(white:0.5,alpha:1),overlay)
    }
    func render(){
        if diagnostic {renderDiagnostic();return}
        if !diagnosticLabels.isEmpty {diagnosticLabels.removeAll();lastState=nil}
        if lastLevel != game.level || pelletNodes.count<game.pellets.count {rebuildPellets();lastLevel=game.level}
        let removed=pelletNodes.keys.filter {game.pellets[$0]==nil};for t in removed {pelletNodes.removeValue(forKey:t)?.removeFromParent()}
        for (t,n) in pelletNodes where maze[t.y][t.x]=="o" {n.isHidden=Int(clock*3)%2==0}
        walls.alpha=game.state == .clear && Int(clock*7)%2==0 ? 0.35 : 1
        if game.score>best {best=game.score;UserDefaults.standard.set(best,forKey:"best")}
        scoreLabel.text=String(format:"%06d",game.score);bestLabel.text=String(format:"%06d",best);levelLabel.text=String(format:"%02d",game.level)
        if lastLives != game.lives || lastFruit != fruitFor(game.level).kind {
            livesNode.removeAllChildren();lastLives=game.lives;lastFruit=fruitFor(game.level).kind
            for i in 0..<max(0,game.lives) {let p=SKShapeNode(path:pacPath(10,3,0.35));p.fillColor=yellow;p.strokeColor = .clear;p.position=CGPoint(x:48+i*28,y:66);livesNode.addChild(p)}
            let f=SKNode();f.position=CGPoint(x:670,y:65);drawFruit(f,lastFruit);livesNode.addChild(f)
        }
        statusLabel.text="\(controllerText)  \(lastInput)   ·   \(sound.muted ? "SEM SOM" : "ARCADE")"
        let p=game.player.position;pac.position=point(p.0,p.1)
        let mouth:CGFloat=game.state == .dying ? min(.pi,CGFloat((1.7-game.readyTime)/1.5) * .pi) : 0.08+abs(sin(clock*12))*0.65
        pac.path=pacPath(14,game.player.direction,mouth)
        for (i,g) in game.ghosts.enumerated(){let n=ghostNodes[i],q=g.position;n.position=point(q.0,q.1);if g.mode == .home {n.position.y+=sin(clock*5+Double(i))*3};n.isHidden=game.state == .dying;drawGhost(n,g)}
        fruitNode.isHidden=game.fruit==nil
        if let f=game.fruit {drawFruit(fruitNode,f.kind);fruitNode.position=point(13.5,17)}
        message.text=game.state == .ready ? (game.awaitingDirection ? "USE UMA DIREÇÃO" : "READY!") : ""
        if lastState != game.state {lastState=game.state;updateOverlay()}
        if game.state == .intermission {
            if overlay.children.isEmpty {let shade=SKShapeNode(rect:CGRect(x:0,y:96,width:720,height:744));shade.fillColor = .black;shade.strokeColor = .clear;overlay.addChild(shade);label("A PERSEGUIÇÃO CONTINUA",360,580,22,yellow,overlay)}
            let t=5-game.readyTime
            pac.zPosition=12;actors.zPosition=12
            for n in ghostNodes.dropFirst(){n.isHidden=true};fruitNode.isHidden=true
            let g=game.ghosts[0]
            if t<2.5 {pac.position=CGPoint(x:760-t*260,y:460);pac.path=pacPath(16,1,0.3);ghostNodes[0].position=CGPoint(x:pac.position.x+90,y:460);g.frightened=false}
            else {pac.position=CGPoint(x:(t-2.5)*290-150,y:460);pac.path=pacPath(31,3,0.3);ghostNodes[0].position=CGPoint(x:pac.position.x+120,y:460);g.frightened=true};drawGhost(ghostNodes[0],g)
        }else {actors.zPosition=3;pac.zPosition=0}
    }
}

final class GameView:SKView {
    override var acceptsFirstResponder:Bool {true}
    override func keyDown(with event:NSEvent){scene?.keyDown(with:event)}
}
final class AppDelegate:NSObject,NSApplicationDelegate,NSWindowDelegate {
    var window:NSWindow!,scene:ArcadeScene!
    func applicationDidFinishLaunching(_ notification:Notification){
        let screen=NSScreen.main?.visibleFrame ?? CGRect(x:0,y:0,width:1200,height:900)
        let height=min(936,screen.height-65),width=height*720/936
        window=NSWindow(contentRect:CGRect(x:0,y:0,width:width,height:height),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        window.title="PAC-MAN · \(appVersion)";window.backgroundColor = .black;window.minSize=CGSize(width:400,height:540);window.collectionBehavior=[.fullScreenPrimary];window.delegate=self
        let view=GameView(frame:window.contentView!.bounds);view.autoresizingMask=[.width,.height];view.ignoresSiblingOrder=true;view.preferredFramesPerSecond=120
        scene=ArcadeScene(size:CGSize(width:720,height:936));window.contentView=view;view.presentScene(scene);window.center();window.makeKeyAndOrderFront(nil);window.makeFirstResponder(view)
        makeMenu();NSApp.activate(ignoringOtherApps:true)
    }
    func makeMenu(){
        let menu=NSMenu(),app=NSMenuItem(),play=NSMenuItem();menu.addItem(app);menu.addItem(play)
        let a=NSMenu();a.addItem(withTitle:"Sobre PAC-MAN",action:#selector(about),keyEquivalent:"").target=self;a.addItem(.separator());a.addItem(withTitle:"Sair do PAC-MAN",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q");app.submenu=a
        let g=NSMenu(title:"Jogo");g.addItem(withTitle:"Testar controle",action:#selector(testController),keyEquivalent:"t").target=self;g.addItem(withTitle:"Nova partida",action:#selector(newGame),keyEquivalent:"n").target=self;g.addItem(withTitle:"Pausar / continuar",action:#selector(pauseGame),keyEquivalent:"p").target=self;g.addItem(withTitle:"Ativar / desativar som",action:#selector(muteGame),keyEquivalent:"m").target=self;g.addItem(withTitle:"Tela cheia",action:#selector(fullscreen),keyEquivalent:"f").target=self;play.submenu=g;NSApp.mainMenu=menu
    }
    @objc func testController(){scene.toggleDiagnostic()}
    @objc func newGame(){scene.restart()}
    @objc func pauseGame(){scene.togglePause()}
    @objc func muteGame(){scene.sound.toggle()}
    @objc func fullscreen(){window.toggleFullScreen(nil)}
    @objc func about(){scene.loseFocus();let a=NSAlert();a.messageText="PAC-MAN \(appVersion) · Nativo para Mac";a.informativeText="Recriação independente em Swift e SpriteKit.\nControle: DualShock 4 / DualSense (USB ou Bluetooth).\n\nSem navegador, servidor, conexão à internet ou instalação de dependências.\n\nMecânicas clássicas com timing aproximado e intervalos próprios.";a.runModal()}
    func applicationDidResignActive(_ notification:Notification){if scene?.controller == nil {scene?.loseFocus()}}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
}
