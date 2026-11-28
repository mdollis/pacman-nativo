import Foundation

let maze = [
"############################",
"#............##............#",
"#.####.#####.##.#####.####.#",
"#o####.#####.##.#####.####o#",
"#.####.#####.##.#####.####.#",
"#..........................#",
"#.####.##.########.##.####.#",
"#.####.##.########.##.####.#",
"#......##....##....##......#",
"######.##### ## #####.######",
"     #.##### ## #####.#     ",
"     #.##          ##.#     ",
"     #.## ###--### ##.#     ",
"######.## #      # ##.######",
"      .   #      #   .      ",
"######.## #      # ##.######",
"     #.## ######## ##.#     ",
"     #.##          ##.#     ",
"     #.## ######## ##.#     ",
"######.## ######## ##.######",
"#............##............#",
"#.####.#####.##.#####.####.#",
"#.####.#####.##.#####.####.#",
"#o..##.......  .......##..o#",
"###.##.##.########.##.##.###",
"###.##.##.########.##.##.###",
"#......##....##....##......#",
"#.##########.##.##########.#",
"#.##########.##.##########.#",
"#..........................#",
"############################"].map { Array($0) }

struct Tile: Hashable { var x: Int; var y: Int }
let vectors = [Tile(x:0,y:-1),Tile(x:-1,y:0),Tile(x:0,y:1),Tile(x:1,y:0)]
let opposite = [2,3,0,1]
enum State { case title, ready, playing, paused, dying, clear, intermission, over }
enum GhostMode { case active, home, eyes, leaving }
final class Actor {
    var tile: Tile
    var direction: Int
    var next: Tile? = nil
    var progress: Double = 0
    var id: Int
    var mode: GhostMode = .active
    var frightened = false
    var release = 0
    init(_ x: Int, _ y: Int, _ dir: Int, _ id: Int = -1) { tile=Tile(x:x,y:y); direction=dir; self.id=id }
    var position: (Double,Double) {
        guard let next else { return (Double(tile.x),Double(tile.y)) }
        var dx=next.x-tile.x
        if dx>1 {dx = -1}; if dx < -1 {dx=1}
        return (Double(tile.x)+Double(dx)*progress,Double(tile.y)+Double(next.y-tile.y)*progress)
    }
    func reverse() {
        if let n=next { next=tile; tile=n; progress=1-progress }
        direction=opposite[direction]
    }
}
struct LevelConfig {
    var player: Double; var ghost: Double; var fright: Double; var tunnel: Double; var frightenedGhost: Double
    init(_ level: Int) {
        // Gentler progression: small increments per level, capped for long games.
        let step=Double(max(0,level-1))
        player = min(0.9,0.64+0.025*step)
        ghost = min(0.82,0.56+0.025*step)
        tunnel = min(0.45,0.30+0.015*step)
        frightenedGhost = min(0.55,0.38+0.015*step)
        fright = [6.0,5,4,3,2,5,2,2,1,5,2,1,1,3,1,1,0,1,0][min(18,level-1)]
    }
}
struct Fruit { let kind: Int; let points: Int; var time: Double = 9.5 }
func fruitFor(_ level: Int) -> Fruit {
    let i=level == 1 ? 0 : level == 2 ? 1 : min(7,2+(level-3)/2)
    return Fruit(kind:i,points:[100,300,500,700,1000,2000,3000,5000][i])
}
struct GameEvent { var name: String; var points: Int = 0; var x: Double = 14; var y: Double = 17 }
final class Game {
    var state: State = .title
    var beforePause: State = .playing
    var score=0, level=1, lives=3
    var extra=false
    var player=Actor(14,23,1)
    var ghosts=[Actor]()
    var wanted=1
    var awaitingDirection=true
    var pellets=[Tile:Character]()
    var eaten=0
    var fruit: Fruit? = nil
    var fright=0.0, combo=0, phase=0, phaseTime=0.0, idle=0.0, readyTime=2.0, freeze=0.0
    var elapsed=0.0
    var eatingPause=0.0
    var event: (GameEvent)->Void = { _ in }
    init() { newLevel(); state = .title }
    func start() { score=0; level=1; lives=3; extra=false; newLevel(); event(GameEvent(name:"start")) }
    func newLevel() {
        pellets.removeAll()
        for y in 0..<31 {for x in 0..<28 {if maze[y][x] == "." || maze[y][x] == "o" {pellets[Tile(x:x,y:y)]=maze[y][x]}}}
        eaten=0; fruit=nil; resetActors()
    }
    func resetActors() {
        player=Actor(14,23,1); wanted=1; awaitingDirection=true
        ghosts=[Actor(14,11,1,0),Actor(14,14,0,1),Actor(12,14,0,2),Actor(15,14,0,3)]
        for g in ghosts where g.id>0 {g.mode = .home;g.release = g.id==2 && level==1 ? 30 : g.id==3 ? (level==1 ? 60 : level==2 ? 50 : 0) : 0}
        fright=0; eatingPause=0; combo=0; phase=0; phaseTime=0; idle=0; readyTime=2; freeze=0; state = .ready
    }
    func pause() {
        if state == .paused {state=beforePause}
        else if state != .title && state != .over {beforePause=state;state = .paused}
    }
    func addScore(_ points: Int) {
        score += points
        if !extra && score>=10000 {extra=true;lives+=1;event(GameEvent(name:"extra"))}
    }
    func walkable(_ t: Tile, _ g: Actor? = nil) -> Bool {
        if t.y<0 || t.y>=31 {return false}
        if t.x<0 || t.x>=28 {return t.y==14}
        let c=maze[t.y][t.x]
        if c == "#" {return false}
        if c == "-" && g?.mode != .eyes && g?.mode != .leaving {return false}
        return true
    }
    func neighbor(_ t: Tile, _ d: Int) -> Tile { Tile(x:(t.x+vectors[d].x+28)%28,y:t.y+vectors[d].y) }
    func can(_ e: Actor, _ d: Int) -> Bool {walkable(neighbor(e.tile,d),e.id < 0 ? nil : e)}
    func setDirection(_ d: Int) {if (0..<4).contains(d) {wanted=d;awaitingDirection=false}}
    var schedule: [Double] {
        level == 1 ? [7,20,7,20,5,20,5,.infinity] : level<=4 ? [7,20,7,20,5,1033,1/60,.infinity] : [5,20,5,20,5,1037,1/60,.infinity]
    }
    func target(_ g: Actor) -> Tile {
        if g.mode == .eyes {return Tile(x:14,y:14)}
        if g.mode == .leaving {return Tile(x:14,y:11)}
        let corners=[Tile(x:25,y:-3),Tile(x:2,y:-3),Tile(x:27,y:32),Tile(x:0,y:32)]
        let p=player.tile,d=vectors[player.direction]
        let elroy=g.id==0 && pellets.count <= (level==1 ? 20 : level<=4 ? 30 : 40)
        if phase%2==0 && !elroy {return corners[g.id]}
        if g.id==0 {return p}
        if g.id==1 {return Tile(x:p.x+d.x*4-(player.direction==0 ? 4 : 0),y:p.y+d.y*4)}
        if g.id==2 {let b=ghosts[0].tile;return Tile(x:2*(p.x+d.x*2-(player.direction==0 ? 2 : 0))-b.x,y:2*(p.y+d.y*2)-b.y)}
        return hypot(Double(g.tile.x-p.x),Double(g.tile.y-p.y))>=8 ? p : corners[3]
    }
    func choose(_ g: Actor) -> Int? {
        if g.mode == .eyes && g.tile == Tile(x:14,y:14) {g.mode = .leaving;g.frightened=false}
        if g.mode == .leaving && g.tile == Tile(x:14,y:11) {g.mode = .active;g.direction=1;return 1}
        var options=(0..<4).filter {can(g,$0) && $0 != opposite[g.direction]}
        if options.isEmpty {return can(g,opposite[g.direction]) ? opposite[g.direction] : nil}
        if g.mode == .active && !g.frightened && [11,23].contains(g.tile.y) && [12,15].contains(g.tile.x) && options.count>1 {options.removeAll {$0==0}}
        if g.mode == .active && g.frightened {return options.randomElement()}
        let t=target(g)
        if g.mode == .eyes || g.mode == .leaving {
            var distance=[t:0],queue=[t],i=0
            while i<queue.count {
                let a=queue[i];i+=1
                for d in 0..<4 {let n=neighbor(a,d);if walkable(n,g) && distance[n]==nil {distance[n]=distance[a]!+1;queue.append(n)}}
            }
            return options.min {(distance[neighbor(g.tile,$0)] ?? 999)<(distance[neighbor(g.tile,$1)] ?? 999)}
        }
        func dist(_ d:Int)->Int {let n=neighbor(g.tile,d);return (n.x-t.x)*(n.x-t.x)+(n.y-t.y)*(n.y-t.y)}
        return options.min {dist($0)<dist($1)}
    }
    func move(_ e: Actor, _ amount: Double, _ choose: ()->Int?, _ arrive: ()->Void = {}) {
        var left=amount,guardCount=0
        while left>0 && guardCount<12 {
            guardCount+=1
            if e.next==nil {guard let d=choose(),can(e,d) else {break};e.direction=d;e.next=neighbor(e.tile,d);e.progress=0}
            let step=min(left,1-e.progress);e.progress+=step;left-=step
            if e.progress>=1-1e-9 {e.tile=e.next!;e.next=nil;e.progress=0;arrive();if state != .playing {break}}
        }
    }
    func eat() {
        if let item=pellets.removeValue(forKey:player.tile) {
            eatingPause = item == "o" ? 3.0/60 : 1.0/60
            eaten+=1;idle=0;addScore(item == "o" ? 50 : 10);event(GameEvent(name:item == "o" ? "power" : "dot"))
            if item == "o" {
                fright=LevelConfig(level).fright;combo=0
                for g in ghosts {if g.mode == .active {g.reverse()};g.frightened=fright>0 && g.mode != .eyes}
            }
            if eaten==70 || eaten==170 {fruit=fruitFor(level)}
            if pellets.isEmpty {state = .clear;readyTime=2;event(GameEvent(name:"clear"))}
        }
        if let f=fruit,player.tile.y==17,[13,14].contains(player.tile.x) {addScore(f.points);event(GameEvent(name:"fruit",points:f.points));fruit=nil}
    }
    func update(_ dt:Double) {
        if state == .title || state == .paused || state == .over {return}
        if state == .ready && awaitingDirection {return}
        elapsed+=dt
        if state != .playing {
            readyTime-=dt
            if readyTime<=0 {
                switch state {
                case .ready: state = .playing
                case .dying: if lives<=0 {state = .over;event(GameEvent(name:"over"))} else {resetActors()}
                case .clear: if [2,5,9,13,17].contains(level) {state = .intermission;readyTime=5} else {level+=1;newLevel()}
                case .intermission: level+=1;newLevel()
                default: break
                }
            }
            return
        }
        if freeze>0 {freeze-=dt;return}
        idle+=dt
        let cfg=LevelConfig(level)
        if fruit != nil {fruit!.time-=dt;if fruit!.time<=0 {fruit=nil}}
        if fright>0 {fright=max(0,fright-dt);if fright==0 {for g in ghosts {g.frightened=false}}}
        else {phaseTime+=dt;if phaseTime>=schedule[phase] {phaseTime=0;phase+=1;for g in ghosts where g.mode == .active {g.reverse()}}}
        if player.next != nil && wanted==opposite[player.direction] {player.reverse()}
        // Account for eating time without freezing ghosts or losing buffered turns.
        let playerSpeed=9.47*(fright>0 ? min(1.0,cfg.player+0.08) : cfg.player)
        var timeLeft=dt
        var segments=0
        while timeLeft>1e-9 && segments<16 && state == .playing {
            segments+=1
            if eatingPause>0 {
                let used=min(timeLeft,eatingPause);eatingPause-=used;timeLeft-=used
                continue
            }
            guard player.next != nil || can(player,wanted) || can(player,player.direction) else {break}
            let distance=min(playerSpeed*timeLeft,1-player.progress)
            move(player,distance,{self.can(self.player,self.wanted) ? self.wanted : self.can(self.player,self.player.direction) ? self.player.direction : nil},{self.eat()})
            timeLeft-=distance/playerSpeed
        }
        if state != .playing {return}
        for g in ghosts {
            if g.mode == .home {if eaten>=g.release || idle>4 {g.mode = .leaving;idle=0} else {continue}}
            let tunnel=g.tile.y==14 && (g.tile.x<6 || g.tile.x>21)
            var speed=g.mode == .eyes ? 1.8 : g.mode == .leaving ? 0.6 : tunnel ? cfg.tunnel : g.frightened ? cfg.frightenedGhost : cfg.ghost
            if g.id==0 && g.mode == .active && !g.frightened && !tunnel {
                let threshold=level==1 ? 20 : level<=4 ? 30 : 40
                if pellets.count<=threshold {speed=cfg.player+(pellets.count<=threshold/2 ? 0.05 : 0)}
            }
            move(g,dt*9.47*speed,{self.choose(g)})
        }
        let p=player.position
        for g in ghosts where g.mode == .active {
            let q=g.position,delta=abs(p.0-q.0),dx=min(delta,28-delta)
            if hypot(dx,p.1-q.1)<0.7 {
                if g.frightened {g.mode = .eyes;g.frightened=false;let points=200*(1<<min(3,combo));combo+=1;addScore(points);freeze=0.45;event(GameEvent(name:"ghost",points:points,x:q.0,y:q.1))}
                else {lives-=1;state = .dying;readyTime=1.7;fright=0;event(GameEvent(name:"death"));break}
            }
        }
    }
}

// Native controller axes are positive upward. Neutral input never erases a buffered turn.
struct InputDirection {
    static func resolve(dx:Float,dy:Float,ax:Float,ay:Float)->Int? {
        let dpad=max(abs(dx),abs(dy))>0.3
        let x=dpad ? dx : ax,y=dpad ? dy : ay
        guard max(abs(x),abs(y))>(dpad ? 0.3 : 0.25) else {return nil}
        if abs(x)>abs(y) {return x>0 ? 3 : 1}
        return y>0 ? 0 : 2
    }
}
