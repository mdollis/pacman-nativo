from pathlib import Path
p=Path('outputs/PacMan-Nativo/Fonte/Game.swift');s=p.read_text()
s=s.replace('    var release = 0','''    var release = 0
    var reversePending=false
    var cornerX=0.0,cornerY=0.0,cornerRemaining=0.0''')
s=s.replace('return (Double(tile.x),Double(tile.y))','return (Double(tile.x)+cornerX,Double(tile.y)+cornerY)')
s=s.replace('return (Double(tile.x)+Double(dx)*progress,Double(tile.y)+Double(next.y-tile.y)*progress)','return (Double(tile.x)+Double(dx)*progress+cornerX,Double(tile.y)+Double(next.y-tile.y)*progress+cornerY)')
a=s.index('struct LevelConfig {');b=s.index('struct Fruit',a)
s=s[:a]+'''// Arcade table: 75.75757625 original pixels/s; each maze tile is 8 pixels.
let arcadeTilesPerSecond=75.75757625/8.0
struct LevelConfig {
    var player: Double; var ghost: Double; var fright: Double; var tunnel: Double
    var frightenedGhost: Double; var frightenedPlayer: Double
    var elroyDots:Int; var elroySpeed:Double
    var houseTimeout:Double
    init(_ level: Int) {
        player = level == 1 ? 0.8 : level<=4 ? 0.9 : level<=20 ? 1.0 : 0.9
        ghost = level == 1 ? 0.75 : level<=4 ? 0.85 : 0.95
        tunnel = level == 1 ? 0.4 : level<=4 ? 0.45 : 0.5
        frightenedGhost = level == 1 ? 0.5 : level<=4 ? 0.55 : 0.6
        frightenedPlayer = level == 1 ? 0.9 : level<=4 ? 0.95 : 1.0
        fright = [6.0,5,4,3,2,5,2,2,1,5,2,1,1,3,1,1,0,1,0][min(18,max(0,level-1))]
        elroyDots = level==1 ? 20 : level==2 ? 30 : level<=5 ? 40 : level<=8 ? 50 : level<=11 ? 60 : level<=14 ? 80 : level<=18 ? 100 : 120
        elroySpeed = level==1 ? 0.8 : level<=4 ? 0.9 : 1.0
        houseTimeout = level<=4 ? 4 : 3
    }
}
''' +s[b:]
s=s.replace('    var eaten=0','''    var eaten=0
    var personalDots=[0,0,0,0]
    var globalDots:Int?=nil
    var elroySuspended=false''')
s=s.replace('eaten=0; fruit=nil; resetActors()', 'eaten=0; fruit=nil; personalDots=[0,0,0,0]; resetActors()')
s=s.replace('    func resetActors() {','    func resetActors(afterDeath:Bool=false) {\n        globalDots=afterDeath ? 0 : nil;elroySuspended=afterDeath')
s=s.replace('else {resetActors()}','else {resetActors(afterDeath:true)}')
s=s.replace('case .ready: state = .playing','case .ready: state = .playing;releaseHouseGhosts()')
pos=s.index('    func pause()')
s=s[:pos]+'''    // Only the preferred waiting ghost receives a personal dot.
    // After death, a separate counter starts at zero, regardless of level progress.
    func countHouseDot() {
        if globalDots != nil {globalDots!+=1}
        else if let g=ghosts.first(where:{$0.id>0 && $0.mode == .home}) {personalDots[g.id]+=1}
        releaseHouseGhosts()
    }
    func releaseHouseGhosts() {
        if let count=globalDots {
            for (id,threshold) in [(1,7),(2,17)] {
                if count==threshold,let g=ghosts.first(where:{$0.id==id && $0.mode == .home}) {g.mode = .leaving}
            }
            if count==32 && ghosts.contains(where:{$0.id==3 && $0.mode == .home}) {globalDots=nil}
        }
        if globalDots==nil {
            for g in ghosts where g.id>0 && g.mode == .home {
                if personalDots[g.id]>=g.release {g.mode = .leaving}else{break}
            }
        }
        if idle>=LevelConfig(level).houseTimeout,let g=ghosts.first(where:{$0.id>0 && $0.mode == .home}) {
            g.mode = .leaving;idle=0
        }
        if ghosts.contains(where:{$0.id==3 && ($0.mode == .leaving || $0.mode == .active)}) {elroySuspended=false}
    }
    func isElroy(_ g:Actor)->Bool {g.id==0 && !elroySuspended && pellets.count<=LevelConfig(level).elroyDots}
    func ghostSpeed(_ g:Actor)->Double {
        let cfg=LevelConfig(level)
        if g.mode == .eyes {return 1.8}
        if g.mode == .leaving {return 0.5}
        if g.tile.y==14 && (g.tile.x<6 || g.tile.x>21) {return cfg.tunnel}
        if g.frightened {return cfg.frightenedGhost}
        if isElroy(g) {return cfg.elroySpeed+(pellets.count<=cfg.elroyDots/2 ? 0.05 : 0)}
        return cfg.ghost
    }
''' +s[pos:]
s=s.replace('let elroy=g.id==0 && pellets.count <= (level==1 ? 20 : level<=4 ? 30 : 40)','let elroy=isElroy(g)')
s=s.replace('''        if g.mode == .eyes && g.tile == Tile(x:14,y:14) {g.mode = .leaving;g.frightened=false}
        if g.mode == .leaving && g.tile == Tile(x:14,y:11) {g.mode = .active;g.direction=1;return 1}''','''        if g.mode == .eyes && g.tile == Tile(x:14,y:14) {
            g.mode = g.id==0 ? .leaving : .home;g.frightened=false;g.reversePending=false
            releaseHouseGhosts()
        }
        if g.mode == .home {return nil}
        if g.mode == .leaving && g.tile == Tile(x:14,y:11) {
            g.mode = .active;g.direction=g.reversePending ? 3 : 1;g.reversePending=false;return g.direction
        }
        if g.mode == .active && g.reversePending {
            g.reversePending=false
            let reversed=opposite[g.direction]
            if can(g,reversed) {return reversed}
        }''')
s=s.replace('let step=min(left,1-e.progress);e.progress+=step;left-=step','''let step=min(left,1-e.progress);e.progress+=step;left-=step
            if e.cornerRemaining>0 {
                let remaining=max(0,e.cornerRemaining-step),ratio=remaining/e.cornerRemaining
                e.cornerX*=ratio;e.cornerY*=ratio;e.cornerRemaining=remaining
            }''')
s=s.replace('eaten+=1;idle=0;addScore','eaten+=1;idle=0;countHouseDot();addScore')
s=s.replace('if g.mode == .active {g.reverse()}', 'if g.mode != .eyes {g.reversePending=true}')
s=s.replace('for g in ghosts where g.mode == .active {g.reverse()}','for g in ghosts where g.mode != .eyes {g.reversePending=true}')
s=s.replace('if player.next != nil && wanted==opposite[player.direction] {player.reverse()}','if player.next != nil && player.cornerRemaining<=1e-9 && wanted==opposite[player.direction] {player.reverse()}')
s=s.replace('let playerSpeed=9.47*(fright>0 ? min(1.0,cfg.player+0.08) : cfg.player)','let playerSpeed=arcadeTilesPerSecond*(fright>0 ? cfg.frightenedPlayer : cfg.player)')
s=s.replace('''            guard player.next != nil || can(player,wanted) || can(player,player.direction) else {break}
            let distance=min(playerSpeed*timeLeft,1-player.progress)''','''            let cornerLimit=prepareCorner()
            if state != .playing {break}
            guard player.next != nil || can(player,wanted) || can(player,player.direction) else {break}
            let distance=min(playerSpeed*timeLeft,1-player.progress,cornerLimit)
            if distance<=1e-10 {break}''')
a=s.index('        for g in ghosts {\n            if g.mode == .home {if eaten>=g.release')
b=s.index('        let p=player.position',a)
s=s[:a]+'''        releaseHouseGhosts()
        for g in ghosts {
            if g.mode == .home {continue}
            move(g,dt*arcadeTilesPerSecond*ghostSpeed(g),{self.choose(g)})
        }
''' +s[b:]
pos=s.index('    func eat()')
s=s[:pos]+'''    // Arcade cornering moves on BOTH axes while aligning with the new corridor.
    // Early and late windows are 3/4 original pixels, depending on approach direction.
    // Unlike a visual-only animation, this saves travel time and accepts late input.
    func prepareCorner()->Double {
        guard player.cornerRemaining<=1e-9,let ahead=player.next,
              wanted != player.direction,wanted != opposite[player.direction] else {return .infinity}
        let direction=player.direction
        let early:Double = (direction==3 || direction==2) ? 3.0/8 : 4.0/8
        let late:Double = (direction==3 || direction==2) ? 4.0/8 : 3.0/8
        if player.progress>1e-9 && player.progress<=late && can(player,wanted) {
            beginCorner(at:player.tile,consume:false);return .infinity
        }
        if walkable(neighbor(ahead,wanted)) {
            let untilTurn=1-player.progress-early
            if untilTurn<=1e-9 {beginCorner(at:ahead,consume:true);return .infinity}
            return untilTurn
        }
        return .infinity
    }
    func beginCorner(at junction:Tile,consume:Bool) {
        let p=player.position
        var dx=p.0-Double(junction.x)
        if dx>14 {dx-=28};if dx < -14 {dx+=28}
        let dy=p.1-Double(junction.y)
        player.tile=junction;player.next=neighbor(junction,wanted);player.progress=0;player.direction=wanted
        player.cornerX=dx;player.cornerY=dy;player.cornerRemaining=max(abs(dx),abs(dy))
        if consume {eat()}
    }
''' +s[pos:]
p.write_text(s)
