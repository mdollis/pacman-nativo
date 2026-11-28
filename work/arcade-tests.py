from pathlib import Path
p=Path('outputs/PacMan-Nativo/Fonte/Tests.swift');s=p.read_text()
a=s.index('    check("Velocidade inicial reduzida');b=s.index('    check("Comer pausa',a)
s=s[:a]+'''    check("Tabela de velocidade original e quatro fantasmas em todas as fases") {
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
''' +s[b:]
p.write_text(s)
p=Path('outputs/PacMan-Nativo/Fonte/App.swift');s=p.read_text().replace('let appVersion="1.2.0"','let appVersion="1.3.0"');p.write_text(s)
p=Path('outputs/PacMan-Nativo/Fonte/main.swift');s=p.read_text().replace('ritmo gradual; início 20% mais lento','regras arcade: quatro fantasmas, contadores e curvas corrigidos');p.write_text(s)
