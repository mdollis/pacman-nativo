import Foundation
let g=Game()
func describe(_ label:String){print(label, g.ghosts.map {"id=\($0.id):\($0.mode)"}.joined(separator:", "))}
g.start();g.setDirection(1);g.update(2.01);g.update(0);describe("Início")
g.eaten=30;g.update(0);describe("30 pastilhas")
g.eaten=60;g.update(0);describe("60 pastilhas")
g.eaten=100;g.resetActors();g.setDirection(1);g.update(2.01);g.update(0);describe("Após morte, 100 pastilhas acumuladas, sem comer mais")
let c=LevelConfig(1)
let player=9.47*c.player,ghost=9.47*c.ghost
print(String(format:"Fase 1 atual: Pac-Man %.3f casas/s; comendo continuamente %.3f; fantasma %.3f",player,1/(1/player+1/60),ghost))
