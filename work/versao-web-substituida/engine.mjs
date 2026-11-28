export const MAP = [
'############################',
'#............##............#',
'#.####.#####.##.#####.####.#',
'#o####.#####.##.#####.####o#',
'#.####.#####.##.#####.####.#',
'#..........................#',
'#.####.##.########.##.####.#',
'#.####.##.########.##.####.#',
'#......##....##....##......#',
'######.##### ## #####.######',
'     #.##### ## #####.#     ',
'     #.##          ##.#     ',
'     #.## ###--### ##.#     ',
'######.## #      # ##.######',
'      .   #      #   .      ',
'######.## #      # ##.######',
'     #.## ######## ##.#     ',
'     #.##          ##.#     ',
'     #.## ######## ##.#     ',
'######.## ######## ##.######',
'#............##............#',
'#.####.#####.##.#####.####.#',
'#.####.#####.##.#####.####.#',
'#o..##.......  .......##..o#',
'###.##.##.########.##.##.###',
'###.##.##.########.##.##.###',
'#......##....##....##......#',
'#.##########.##.##########.#',
'#.##########.##.##########.#',
'#..........................#',
'############################'];
export const DIRS = [{x:0,y:-1},{x:-1,y:0},{x:0,y:1},{x:1,y:0}];
export const OPP = [2,3,0,1];
export const FRUITS = [{name:'Cereja',icon:'🍒',points:100},{name:'Morango',icon:'🍓',points:300},{name:'Laranja',icon:'🍊',points:500},{name:'Maçã',icon:'🍎',points:700},{name:'Melão',icon:'🍈',points:1000},{name:'Galaxian',icon:'🚀',points:2000},{name:'Sino',icon:'🔔',points:3000},{name:'Chave',icon:'🔑',points:5000}];
export function fruitFor(level){return FRUITS[level===1?0:level===2?1:Math.min(7,2+Math.floor((level-3)/2))];}
export function parameters(level){return {player:level===1?.8:level<=4?.9:level<=20?1:.9,ghost:level===1?.75:level<=4?.85:.95,fright:[6,5,4,3,2,5,2,2,1,5,2,1,1,3,1,1,0,1,0][Math.min(18,level-1)],tunnel:level===1?.4:level<=4?.45:.5};}
const entity=(x,y,dir)=>({x,y,dir,progress:0,next:null});
export class Game {
 constructor({random=Math.random,onEvent=()=>{}}={}){this.random=random;this.onEvent=onEvent;this.state='title';this.score=0;this.level=1;this.lives=3;this.clock=0;this.newLevel();this.state='title';}
 emit(type,data={}){this.onEvent({type,...data});}
 start(){this.score=0;this.level=1;this.lives=3;this.extra=false;this.newLevel();this.emit('start');}
 newLevel(){this.pellets=new Map();MAP.forEach((r,y)=>[...r].forEach((c,x)=>{if(c==='.'||c==='o')this.pellets.set(`${x},${y}`,c);}));this.total=this.pellets.size;this.eaten=0;this.fruit=null;this.fruitSpawns=0;this.resetActors();}
 resetActors(){this.player=entity(14,23,1);this.wanted=1;this.ghosts=[entity(14,11,1),entity(14,14,0),entity(12,14,0),entity(15,14,0)].map((g,i)=>({...g,id:i,mode:i===0?'active':'home',release:[0,0,this.level===1?30:0,this.level===1?60:this.level===2?50:0][i],frightened:false}));this.fright=0;this.combo=0;this.phase=0;this.phaseTime=0;this.idle=0;this.readyTime=2;this.state='ready';this.freeze=0;}
 setDirection(d){if(d>=0&&d<4)this.wanted=d;}
 pause(){if(this.state==='paused'){this.state=this.beforePause;this.emit('resume');}else if(['playing','ready','dying','clear','intermission'].includes(this.state)){this.beforePause=this.state;this.state='paused';this.emit('pause');}}
 addScore(n){this.score+=n;if(!this.extra&&this.score>=10000){this.extra=true;this.lives++;this.emit('extra');}}
 walkable(x,y,g=null){if(y<0||y>=31)return false;if(x<0||x>=28)return y===14;const c=MAP[y][x];if(c==='#')return false;if(c==='-'&&(!g||!['eyes','leaving'].includes(g.mode)))return false;return true;}
 neighbor(e,d){const v=DIRS[d];return {x:(e.x+v.x+28)%28,y:e.y+v.y};}
 can(e,d,g=null){const n=this.neighbor(e,d);return this.walkable(n.x,n.y,g);}
 position(e){if(!e.next)return {x:e.x,y:e.y};let dx=e.next.x-e.x;if(dx>1)dx=-1;if(dx<-1)dx=1;return {x:e.x+dx*e.progress,y:e.y+(e.next.y-e.y)*e.progress};}
 reverse(e){if(e.next){const old={x:e.x,y:e.y};e.x=e.next.x;e.y=e.next.y;e.next=old;e.progress=1-e.progress;}e.dir=OPP[e.dir];}
 target(g){const p=this.player,d=DIRS[p.dir];if(g.mode==='eyes')return {x:14,y:14};if(g.mode==='leaving')return {x:14,y:11};const corners=[{x:25,y:-3},{x:2,y:-3},{x:27,y:32},{x:0,y:32}];const elroy=g.id===0&&this.pellets.size<=(this.level===1?20:this.level<=4?30:40);if(this.phase%2===0&&!elroy)return corners[g.id];if(g.id===0)return p;if(g.id===1)return {x:p.x+d.x*4-(p.dir===0?4:0),y:p.y+d.y*4};if(g.id===2){const b=this.ghosts[0];return {x:2*(p.x+d.x*2-(p.dir===0?2:0))-b.x,y:2*(p.y+d.y*2)-b.y};}return Math.hypot(g.x-p.x,g.y-p.y)>=8?p:corners[3];}
 choose(g){if(g.mode==='eyes'&&g.x===14&&g.y===14){g.mode='leaving';g.frightened=false;}if(g.mode==='leaving'&&g.x===14&&g.y===11){g.mode='active';g.dir=1;return 1;}let choices=[0,1,2,3].filter(d=>this.can(g,d,g)&&d!==OPP[g.dir]);if(!choices.length)choices=[OPP[g.dir]].filter(d=>this.can(g,d,g));if(!choices.length)return null;
 if(g.mode==='active'&&!g.frightened&&[11,23].includes(g.y)&&[12,15].includes(g.x)&&choices.length>1)choices=choices.filter(d=>d!==0);
 if(g.frightened&&g.mode==='active')return choices[Math.floor(this.random()*choices.length)];
 const t=this.target(g);if(['eyes','leaving'].includes(g.mode)){const distances=new Map([[`${t.x},${t.y}`,0]]),queue=[t];for(let k=0;k<queue.length;k++){const a=queue[k];for(let d=0;d<4;d++){const b=this.neighbor(a,d),key=`${b.x},${b.y}`;if(this.walkable(b.x,b.y,g)&&!distances.has(key)){distances.set(key,distances.get(`${a.x},${a.y}`)+1);queue.push(b);}}}choices.sort((a,b)=>{const n=this.neighbor(g,a),m=this.neighbor(g,b);return (distances.get(`${n.x},${n.y}`)??999)-(distances.get(`${m.x},${m.y}`)??999);});return choices[0];}
 return choices.reduce((best,d)=>{const n=this.neighbor(g,d),b=this.neighbor(g,best);return (n.x-t.x)**2+(n.y-t.y)**2<(b.x-t.x)**2+(b.y-t.y)**2?d:best;},choices[0]);}
 move(e,distance,choose,arrive){let guard=0;while(distance>0&&guard++<12){if(!e.next){const d=choose();if(d===null||!this.can(e,d,e===this.player?null:e))break;e.dir=d;e.next=this.neighbor(e,d);e.progress=0;}const step=Math.min(distance,1-e.progress);e.progress+=step;distance-=step;if(e.progress>=1-1e-9){e.x=e.next.x;e.y=e.next.y;e.next=null;e.progress=0;if(arrive)arrive();if(this.state!=='playing')break;}}}
 eat(){const key=`${this.player.x},${this.player.y}`,item=this.pellets.get(key);if(item){this.pellets.delete(key);this.eaten++;this.idle=0;this.addScore(item==='o'?50:10);this.emit(item==='o'?'power':'dot');if(item==='o'){this.fright=parameters(this.level).fright;this.combo=0;for(const g of this.ghosts){if(g.mode==='active')this.reverse(g);g.frightened=this.fright>0&&g.mode!=='eyes';}}if([70,170].includes(this.eaten)){this.fruit={...fruitFor(this.level),time:9+this.random()};this.fruitSpawns++;}if(!this.pellets.size){this.state='clear';this.readyTime=2;this.emit('clear');}}
 if(this.fruit&&this.player.y===17&&[13,14].includes(this.player.x)){this.addScore(this.fruit.points);this.emit('fruit',{points:this.fruit.points,x:14,y:17});this.fruit=null;}}
 schedule(){return this.level===1?[7,20,7,20,5,20,5,Infinity]:this.level<=4?[7,20,7,20,5,1033,1/60,Infinity]:[5,20,5,20,5,1037,1/60,Infinity];}
 update(dt){if(['paused','title','over'].includes(this.state))return;this.clock+=dt;if(this.state!=='playing'){this.readyTime-=dt;if(this.readyTime<=0){if(this.state==='ready')this.state='playing';else if(this.state==='dying'){if(this.lives<=0){this.state='over';this.emit('over');}else this.resetActors();}else if(this.state==='clear'){if([2,5,9,13,17].includes(this.level)){this.state='intermission';this.readyTime=5;}else {this.level++;this.newLevel();}}else if(this.state==='intermission'){this.level++;this.newLevel();}}return;}
 if(this.freeze>0){this.freeze-=dt;return;}this.idle+=dt;const cfg=parameters(this.level);if(this.fruit){this.fruit.time-=dt;if(this.fruit.time<=0)this.fruit=null;}if(this.fright>0){this.fright=Math.max(0,this.fright-dt);if(!this.fright)for(const g of this.ghosts)g.frightened=false;}else {this.phaseTime+=dt;if(this.phaseTime>=this.schedule()[this.phase]){this.phaseTime=0;this.phase++;for(const g of this.ghosts)if(g.mode==='active')this.reverse(g);}}
 if(this.player.next&&this.wanted===OPP[this.player.dir])this.reverse(this.player);
 this.move(this.player,dt*9.47*(this.fright>0?Math.min(1.05,cfg.player+.1):cfg.player),()=>this.can(this.player,this.wanted)?this.wanted:this.can(this.player,this.player.dir)?this.player.dir:null,()=>this.eat());
 if(this.state!=='playing')return;
 for(const g of this.ghosts){if(g.mode==='home'){if(this.eaten>=g.release||this.idle>4){g.mode='leaving';this.idle=0;}else continue;}let speed=g.mode==='eyes'?1.8:g.mode==='leaving'?.6:g.y===14&&(g.x<6||g.x>21)?cfg.tunnel:g.frightened?.5:cfg.ghost;if(g.id===0&&g.mode==='active'&&!g.frightened&&!(g.y===14&&(g.x<6||g.x>21))){const threshold=this.level===1?20:this.level<=4?30:40;if(this.pellets.size<=threshold)speed=cfg.player+(this.pellets.size<=threshold/2?.05:0);}this.move(g,dt*9.47*speed,()=>this.choose(g));}
 const p=this.position(this.player);for(const g of this.ghosts){if(g.mode!=='active')continue;const q=this.position(g);let dx=Math.abs(p.x-q.x);dx=Math.min(dx,28-dx);if(Math.hypot(dx,p.y-q.y)<.7){if(g.frightened){g.mode='eyes';g.frightened=false;const points=200*2**Math.min(3,this.combo++);this.addScore(points);this.freeze=.45;this.emit('ghost',{points,x:q.x,y:q.y});}else{this.lives--;this.state='dying';this.readyTime=1.7;this.fright=0;this.emit('death');break;}}}}
}
