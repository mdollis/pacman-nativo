import Foundation
func runTests(){
    var count=0
    func check(_ name:String,_ body:()->Void){body();count+=1;print("✓ \(name)")}
    func running()->Game{let g=Game();g.start();g.setDirection(1);g.update(2.01);return g}
    check("A partida aguarda o primeiro comando real") {let g=Game();g.start();let p=g.player.position;g.update(10);assert(g.state == .ready && g.player.position.0==p.0 && g.score==0);g.setDirection(1);g.update(2.01);assert(g.state == .playing)}
    check("Mapa 28×31; 240 pastilhas e 4 energizadores") {let g=Game();assert(maze.count==31 && maze.allSatisfy{$0.count==28});assert(g.pellets.count==244);assert(g.pellets.values.filter{$0=="o"}.count==4)}
    check("Todas as pastilhas são alcançáveis") {let g=Game();var seen:Set<Tile>=[g.player.tile],q=[g.player.tile],i=0;while i<q.count {let t=q[i];i+=1;for d in 0..<4 {let n=g.neighbor(t,d);if g.walkable(n) && !seen.contains(n) {seen.insert(n);q.append(n)}}};assert(g.pellets.keys.allSatisfy{seen.contains($0)});assert(!seen.contains(Tile(x:14,y:14)))}
    check("Controle: quatro direções, neutro e zona morta") {
        assert(InputDirection.resolve(dx:0,dy:1,ax:0,ay:0)==0)
        assert(InputDirection.resolve(dx:-1,dy:0,ax:0,ay:0)==1)
        assert(InputDirection.resolve(dx:0,dy:-1,ax:0,ay:0)==2)
        assert(InputDirection.resolve(dx:1,dy:0,ax:0,ay:0)==3)
        assert(InputDirection.resolve(dx:0,dy:0,ax:0.1,ay:0.1)==nil)
        assert(InputDirection.resolve(dx:0,dy:0,ax:0.9,ay:0.1)==3)
        assert(InputDirection.resolve(dx:0,dy:0,ax:0,ay:-0.9)==2)
        assert(InputDirection.resolve(dx:-1,dy:0,ax:1,ay:0)==1)
    }
    check("Curvas consecutivas: controle não trava após primeiro comando") {
        let g=running();g.ghosts=[]
        g.player=Actor(6,5,3)
        for d in [3,1,2,0,1,3,0,2,1,3] {
            g.setDirection(d)
            for _ in 0..<120 {g.update(1.0/120)}
            assert(g.walkable(g.player.tile))
        }
        g.player=Actor(6,5,3);g.setDirection(1);for _ in 0..<20{g.update(1.0/120)}
        assert(g.player.position.0<6)
        g.setDirection(3);for _ in 0..<40{g.update(1.0/120)}
        assert(g.player.position.0>6)
    }
    check("Curva antecipada executada na próxima esquina") {let g=running();g.ghosts=[];g.player=Actor(5,5,3);g.setDirection(3);g.update(0.04);g.setDirection(0);for _ in 0..<40{g.update(1.0/120)};assert(g.player.tile.x==6);assert(g.player.position.1<5)}
    check("Pontuação e pausa") {let g=running();g.ghosts=[];for _ in 0..<60{g.update(1.0/120)};assert(g.score>0);g.pause();let p=g.player.position;g.update(2);assert(g.player.position.0==p.0 && g.player.position.1==p.1);g.pause();assert(g.state == .playing)}
    check("Túnel nas duas direções") {for d in [1,3]{let g=running();g.ghosts=[];g.player=Actor(d==1 ? 0:27,14,d);g.wanted=d;g.update(0.20);assert(g.player.tile.x==(d==1 ? 27:0))}}
    check("Energizador e retorno de fantasma à casa") {let g=running();g.player=Actor(1,3,1);g.eat();assert(g.score==50 && g.fright==6);let ghost=g.ghosts[0];ghost.tile=g.player.tile;ghost.next=nil;g.update(0);assert(ghost.mode == .eyes && g.score==250);g.player=Actor(14,23,1);g.ghosts=[ghost];for _ in 0..<3000 {if ghost.mode == .active {break};g.update(1.0/120)};assert(ghost.mode == .active && !ghost.frightened)}
    check("Fim de jogo e reinício") {let g=running();g.lives=1;g.ghosts[0].tile=g.player.tile;g.update(0);assert(g.state == .dying);g.update(2);assert(g.state == .over);g.start();assert(g.score==0 && g.lives==3 && g.pellets.count==244)}
    check("Vida extra única aos dez mil") {let g=running();g.addScore(10000);assert(g.lives==4);g.addScore(10000);assert(g.lives==4)}
    check("Frutas aparecem e são coletadas") {let g=running();g.eaten=69;g.player=Actor(1,1,3);g.eat();assert(g.fruit?.points==100);g.player=Actor(14,17,3);g.eat();assert(g.fruit==nil && g.score==110)}
    check("Progressão de fase e intervalo") {let g=running();g.pellets=[Tile(x:1,y:1):"."];g.player=Actor(1,1,3);g.eat();assert(g.state == .clear);g.update(3);assert(g.level==2 && g.pellets.count==244);g.state = .playing;g.pellets=[Tile(x:1,y:1):"."];g.player=Actor(1,1,3);g.eat();g.update(3);assert(g.state == .intermission);g.update(6);assert(g.level==3)}
    check("Dificuldade e bônus avançados") {assert(fruitFor(13).points==5000);assert(LevelConfig(19).fright==0);assert(LevelConfig(21).player==0.9)}
    check("Tabela de velocidade original e quatro fantasmas em todas as fases") {
        for level in 1...256 {
            let c=LevelConfig(level)
            let expectedPlayer=level==1 ? 0.8 : level<=4 ? 0.9 : level<=20 ? 1.0 : 0.9
            let expectedGhost=level==1 ? 0.75 : level<=4 ? 0.85 : 0.95
            assert(c.player==expectedPlayer && c.ghost==expectedGhost)
            let g=Game();g.level=level;g.newLevel();assert(g.ghosts.count==4)
        }
        assert(LevelConfig(1).frightenedPlayer==0.9 && LevelConfig(2).frightenedPlayer==0.95)
        assert(LevelConfig(5).frightenedGhost==0.6 && LevelConfig(2).tunnel==0.45)
    }
    check("Contadores pessoais: Inky em 30; Clyde após mais 60") {
        let g=running();assert(g.ghosts[0].mode == .active && g.ghosts[1].mode == .leaving)
        for _ in 0..<29 {g.countHouseDot()};assert(g.ghosts[2].mode == .home)
        g.countHouseDot();assert(g.ghosts[2].mode == .leaving && g.personalDots[3]==0)
        for _ in 0..<59 {g.countHouseDot()};assert(g.ghosts[3].mode == .home)
        g.countHouseDot();assert(g.ghosts[3].mode == .leaving)
    }
    check("Fases 2 e 3 usam limites próprios de saída") {
        let g=Game();g.level=2;g.newLevel();g.releaseHouseGhosts()
        assert(g.ghosts[1].mode == .leaving && g.ghosts[2].mode == .leaving && g.ghosts[3].mode == .home)
        for _ in 0..<49{g.countHouseDot()};assert(g.ghosts[3].mode == .home)
        g.countHouseDot();assert(g.ghosts[3].mode == .leaving)
        g.level=3;g.newLevel();g.releaseHouseGhosts();assert(g.ghosts.dropFirst().allSatisfy{$0.mode == .leaving})
    }
    check("Após morte não reaproveita o total comido: 7, 17 e 32") {
        let g=running();g.eaten=150;g.personalDots=[0,0,30,60]
        g.resetActors(afterDeath:true);g.releaseHouseGhosts()
        assert(g.ghosts.dropFirst().allSatisfy{$0.mode == .home})
        for _ in 0..<6{g.countHouseDot()};assert(g.ghosts[1].mode == .home)
        g.countHouseDot();assert(g.ghosts[1].mode == .leaving)
        for _ in 0..<9{g.countHouseDot()};assert(g.ghosts[2].mode == .home)
        g.countHouseDot();assert(g.ghosts[2].mode == .leaving)
        for _ in 0..<14{g.countHouseDot()};assert(g.ghosts[3].mode == .home)
        g.countHouseDot();assert(g.ghosts[3].mode == .leaving && g.globalDots==nil)
    }
    check("Reinício após morte real usa contador global") {
        let g=running();g.eaten=100;g.ghosts[0].tile=g.player.tile;g.update(0)
        assert(g.state == .dying);g.update(2)
        assert(g.globalDots==0 && g.elroySuspended)
        g.setDirection(1);g.update(2.01);assert(g.ghosts.dropFirst().allSatisfy{$0.mode == .home})
    }
    check("Temporizador libera um fantasma por vez, em 4s ou 3s") {
        let g=running();g.resetActors(afterDeath:true);g.idle=3.99;g.releaseHouseGhosts()
        assert(g.ghosts[1].mode == .home);g.idle=4;g.releaseHouseGhosts()
        assert(g.ghosts[1].mode == .leaving && g.ghosts[2].mode == .home && g.idle==0)
        g.level=5;g.resetActors(afterDeath:true);g.idle=3;g.releaseHouseGhosts();assert(g.ghosts[1].mode == .leaving)
    }
    check("Elroy: limiares completos e suspensão após morte") {
        let g=running();g.pellets=Dictionary(uniqueKeysWithValues:(0..<20).map{(Tile(x:$0,y:1),Character("."))})
        assert(g.isElroy(g.ghosts[0]) && g.ghostSpeed(g.ghosts[0])==0.8)
        for i in 10..<20 {g.pellets.removeValue(forKey:Tile(x:i,y:1))}
        assert(abs(g.ghostSpeed(g.ghosts[0])-0.85)<1e-9)
        g.resetActors(afterDeath:true);assert(!g.isElroy(g.ghosts[0]) && g.ghostSpeed(g.ghosts[0])==0.75)
        g.ghosts[3].mode = .leaving;g.releaseHouseGhosts();assert(g.isElroy(g.ghosts[0]))
        assert(LevelConfig(3).elroyDots==40 && LevelConfig(6).elroyDots==50 && LevelConfig(12).elroyDots==80 && LevelConfig(19).elroyDots==120)
        assert(LevelConfig(21).elroySpeed==1)
    }
    check("Curva antecipada move nos dois eixos sem teletransporte") {
        let g=running();g.ghosts=[];g.player=Actor(5,5,3);g.player.next=Tile(x:6,y:5);g.player.progress=0.7
        g.pellets.removeValue(forKey:Tile(x:6,y:5));g.setDirection(0)
        let before=g.player.position;g.update(0.01);let after=g.player.position
        assert(after.0>before.0 && after.1<before.1)
        assert(abs((after.0-before.0)-(before.1-after.1))<1e-8)
        for _ in 0..<10{g.update(1.0/120)};assert(abs(g.player.position.0-6)<1e-8)
    }
    check("Curva tardia recupera alinhamento e curva bloqueada não atravessa parede") {
        let g=running();g.ghosts=[];g.player=Actor(6,5,3);g.player.next=Tile(x:7,y:5);g.player.progress=0.25;g.setDirection(0)
        g.update(0.01);assert(g.player.position.0<6.25 && g.player.position.1<5)
        g.player=Actor(3,5,3);g.player.next=Tile(x:4,y:5);g.player.progress=0.8;g.setDirection(0)
        g.update(0.01);assert(g.player.position.1==5 && g.player.cornerRemaining==0)
    }
    check("Inversão após uma curva mantém continuidade e movimento") {
        let g=running();g.ghosts=[];g.player=Actor(5,5,3);g.player.next=Tile(x:6,y:5);g.player.progress=0.7
        g.pellets.removeValue(forKey:Tile(x:6,y:5));g.setDirection(0);g.update(0.01);g.setDirection(2)
        for _ in 0..<30{let p=g.player.position;g.update(1.0/120);let q=g.player.position;assert(hypot(q.0-p.0,q.1-p.1)<0.15)}
        assert(g.player.cornerRemaining==0 && g.player.position.1>5)
    }
    check("Velocidade real em corredor é independente do passo de simulação") {
        for dt in [1.0/60,1.0/120,1.0/240] {
            let g=running();g.ghosts=[];g.player=Actor(1,5,3);g.wanted=3
            for x in 1..<27 {g.pellets.removeValue(forKey:Tile(x:x,y:5))}
            for _ in 0..<Int((1/dt).rounded()) {g.update(dt)}
            assert(abs(g.player.position.0-(1+arcadeTilesPerSecond*0.8))<1e-7)
        }
    }
    check("Comer pausa apenas Pac-Man e preserva direção solicitada") {
        let g=running();g.player=Actor(1,1,3);g.eat();assert(abs(g.eatingPause-1.0/60)<1e-9)
        let p=g.player.position,q=g.ghosts[0].position
        g.setDirection(2);g.update(1.0/120)
        assert(g.player.position.0==p.0 && g.player.position.1==p.1)
        assert(g.ghosts[0].position.0 != q.0 || g.ghosts[0].position.1 != q.1)
        g.update(1.0/120);g.update(1.0/120);assert(g.player.position.1>p.1)
        g.player=Actor(1,3,2);g.eat();assert(abs(g.eatingPause-3.0/60)<1e-9)
        g.resetActors();assert(g.eatingPause==0)
    }
    check("Simulação longa sem sair do labirinto") {let g=running();for i in 0..<60000 {if i%43==0 {g.setDirection((i/43)%4)};if g.state == .over {g.start()};g.update(1.0/120);assert(g.walkable(g.player.tile));for a in g.ghosts {assert(g.walkable(a.tile,a))}}}
    print("\(count) testes nativos passaram.")
}
