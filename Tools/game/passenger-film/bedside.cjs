'use strict';
// One interruption to the station card, viewed from a lower bunk.
const {createCanvas}=require('@napi-rs/canvas');
const {sin,cos,ramp,bump}=require('./press.cjs');
module.exports=function bedside(a,coupon,cut) {
  const {c,frame,box,line,group,p,oval,dot,fade,mask,gradient,center,num,rivet}=a;
  const lunge=require('./lunge.cjs')(a,cut);
  const black='#02080d',iron='#142832',edge='#254048',aqua='#52716e',wet='#091820';
  const gleam='#c6a05d';
  const grit=createCanvas(640,360),surface=grit.getContext('2d');
  for(let i=0;i<20500;i++){
    surface.fillStyle=i%6?'#0307124c':'#c8d1a21d';
    surface.fillRect((i*53.61)%640,(Math.sin(i*151.11)+1)*563%360,1.15,.71);
  }

  // The familiar amber latch and mail slot, seen from the pillow.
  function room(t) {
    box(-80,-74,1480,872,gradient(0,610,'#061019',edge,wet));
    for(let i=0;i<19;i++){
      const x=i*94-35;
      line(x,51,x,398,'#324949',1);
      for(let k=1;k<4;k++)line(x,k*94,x+94,k*94,'#324949',1);
    }
    box(0,326,1280,241,iron);
    box(-60,326,1400,9,aqua);
    box(-60,340,1380,4,black);
    box(0,452,1280,19,black);
    group(313,211,()=>{
      box(-184,-264,368,516,black,6);
      box(-178,-247,353,498,edge,3);
      box(-171,-239,337,490,black);
      box(-166,-222,329,459,iron);
      box(-154,-174,304,209,edge,8);
      box(-147,-166,290,193,'#1a3039',7);
      box(-119,-125,234,107,wet,8);
      box(-113,-119,222,95,edge,5,2);
      for(const x of [-100,97])for(const y of [-107,-37])rivet(x,y,2.5,'#466266');
      center('寝  室',0,-85,31,'#9aaf9b',.82);
      center('门禁独立     请勿代开',0,-50,14,'#76918a');
      box(-150,56,65,117,black,7);
      dot(-118,80,16,'#ffc07815'); dot(-118,80,7,'#f4b155'); dot(-118,80,3,'#fcecb3');
      dot(-118,124,20,edge);
      group(-118,124,()=>{
        line(0,0,66,0,black,18);
        line(0,-4,66,-4,'#6a6145',13);
        line(0,-8,59,-8,'#e0ae68',2.3);
      },1,.31*bump(t,.17,.48,.53,.86));
      box(-51,109,156,41,wet,5);
      box(-44,115,142,24,black,4);
      box(-44,115,142,9,edge);
      box(-156,202,310,5,edge);
      box(-166,234,330,6,gleam);
      // The feet do not move past the door. They are gone on the third beat.
      if(t<1.32){
        for(const x of [-59,5])box(x,234,47,6,black);
      }
      box(-169,-232,2,472,'#987345');
      box(165,-232,1,472,'#987345');
      p('M-168 242H166L219 296H-316Z','#d7a4674c');
      if(t<1.32)p('M-23 241H55L90 297H-13ZM-69 241H-25L-53 293H-158Z','#08111aca');
      for(let i=0;i<5;i++)box(-219,243+i*8,395+i*16,2,'#dec08319');
    },.935,0,.938);
    // The empty bunk opposite. A silhouette must break these straight lines.
    group(506,180,()=>{
      box(40,14,729,229,black);
      box(47,18,714,16,edge);
      box(55,39,712,143,'#0b1923');
      for(let j=0;j<5;j++)line(84+j*73,16,84+j*73,-124,wet,10);
      box(77,186,651,32,'#375052',7);
      p('M75 180Q80 131 129 136L248 168H470L541 188H89Z',edge);
      p('M99 156Q122 119 214 161L140 153Z',aqua);
      box(26,-174,35,442,black,8);
      box(32,-170,6,420,edge);
      box(68,-124,70,85,iron,6);
      num('12',103,-78,46,'#79918b');
    });
    // Frame of the viewer's own bed, with a flake of paint on each rung.
    box(-30,-40,118,783,black);
    line(77,-40,77,619,edge,5);
    line(69,87,69,464,iron,12);
    box(-48,-50,1458,105,black);
    line(89,41,1299,41,'#1c2e32',5);
    box(4,53,1280,16,'#07151b');
    for(let x=124;x<1300;x+=174){
      rivet(x,45,6,'#0a1114');
      line(x-40,23,x+29,23,'#13242a',3);
    }
    // No artificial full-screen flash. The green gutter light spills over
    // one side of the room and leaves the handle legible when it turns.
    const shade=c.createLinearGradient(29,120,501,160);
    shade.addColorStop(0,'#00031181');shade.addColorStop(.59,'#00060c36');shade.addColorStop(1,'#01050baa');
    box(-60,-50,1580,661,shade);
  }

  function sheets(time) {
    // The same quilt edge drives the fold, palm shadows and wrist anchors.
    const seam=offset=>lunge.seam(time,offset);
    p(seam(0)+'V800H-90Z',gradient(410,724,'#345552','#16313b','#05141e'));
    p(seam(59)+'V820H-90Z',gradient(452,706,'#1e3c43','#0a202d','#07121c'));
    p(seam(2),'#63816e',3.8);
    for(const n of [14,76,82,187,193,299])p(seam(n),'#7c96832e',2);
    for(let i=-7;i<=7;i++) {
      const x=i*102+640,y=lunge.hem(x,time);
      group(x,y,()=>{
        p('M0 4Q-16 52 3 94L-6 157L14 241','#08222a88',2);
        p('M3 9Q-11 52 7 94L-2 157L18 231','#6b938640',1.6);
      },1,-.082*i);
    }
    for(const [i,x] of lunge.holds.entries()){
      const y=lunge.hem(x,time);
      fade(time.weight[i],()=>group(x,y,()=>{
        oval(1,27,78,27,'#020c1491');
        p('M-84 47L-50 21L-110 41L-34 8L1 31L54 3L111 41L42 24L93 65L22 36L26 151L-5 42L-76 102L-43 41Z','#061926b9');
        p('M-65 42L-109 94L-54 49M37 32L76 87L44 40','#3d5f5d');
      }));
    }
  }
  function ticket(t,drop) {
    const lift=ramp(t,.61,1.34);
    if(!lift||drop>=1)return;
    // Pivot into reading position from the left. When the head clears
    // the hem the hand gives way, tilting the slip in the other direction.
    group(-198*(1-lift)-128*drop,551*(1-lift)+366*drop,()=>{
      p('M-66 556L36 470L145 496L177 522Q138 568 111 581L56 673H-51Z','#996940');
      p('M46 474L55 545L111 556L46 623L11 603Z','#ae8052');
      p('M-50 541L93 598L49 774H-108Z','#a86b24');
      p('M-54 553L94 612','#e8ab44',5);
      box(55,411,404,149,'#040c15b5',8);
      coupon(57,399,true);
      mask(57,399,394,148,9,()=>{
        box(57,399,394,148,gradient(399,552,'#04151a44','#04151a8a'));
        p('M355 399L450 403L450 550L420 550Z','#03131d40');
      });
      // Lost colour registration: the ticket is the only part of this
      // exposure still under the onboard printer's control.
      box(222,476,129,42,'#948f6c',2);
      num('S-•••',287,500,27,'#102727',1);
      group(-29,3,()=>{
        p('M29 531L81 494L116 486Q138 473 133 458Q121 437 96 445L56 462L33 468Z','#191c1d88');
        p('M-7 535Q6 496 17 479L80 449Q110 441 108 470Q106 483 81 494L60 515L32 556L15 559Z','#c69260');
        p('M71 461Q89 448 98 457Q107 467 96 477L78 484Q76 469 71 461Z','#dbb27a');
        line(48,486,65,504,'#805132',2);
      });
    },1,-.34*(1-lift)+.22*drop);
  }
  function expose(time) {
    const t=time.n/24;
    const {h,shock}=time;
    // Until contact the door, mail slot and opposite bed do not move.
    // On contact the pillow yields for a few frames, not a camera zoom.
    const kick=h<0?0:Math.exp(-h*.34);
    box(0,0,1280,720,black);
    group(640+19*kick*sin(h*2.36),360+23*kick*cos(h*1.76),()=>{
      c.translate(-640,-360);
      group(-20,13,()=>room(t),1.05,-.035);
      const shadow=c.createLinearGradient(57,118,1211,205);
      shadow.addColorStop(0,'#01081319');shadow.addColorStop(.64,'#03091090');
      shadow.addColorStop(1,'#030911c5');
      box(-60,-45,1500,800,shadow);
      lunge.draw(time,sheets);
      ticket(t,time.drop);
    },1,.051*shock-.027*kick*sin(h*1.8));
  }

  // Short shutter on the moving hands and hair. Each exposure is a fresh
  // pose (including perspective, joints, jaw and lids), not a moved bitmap.
  const shutter=createCanvas(frame.width,frame.height),gate=shutter.getContext('2d');
  return function bedsideFrame(n) {
    const time=lunge.pose(n);
    const interval=.18*bump(time.k,-17,-15,-12,-10)
      +.32*bump(time.k,1,5,9,12)+.24*bump(time.h,1,3,5,8)
      +.3*bump(time.h,10,13,15,17);
    if(interval>0) {
      const samples=7;
      for(let i=0;i<samples;i++) {
        expose(lunge.pose(n+interval*(i/(samples-1)-.5)));
        gate.globalAlpha=1/(i+1);
        gate.drawImage(frame,0,0);
      }
      c.drawImage(shutter,0,0,1280,720);
    }else expose(time);
    c.drawImage(grit,0,0,1280,720);
    const shade=c.createRadialGradient(666,336,161,651,331,775);
    shade.addColorStop(0,'#00000000');
    shade.addColorStop(.59,'#00040823');
    shade.addColorStop(1,'#00030ab5');
    box(0,0,1280,720,shade);
    fade(1-ramp(n,0,5)+time.dark,()=>box(0,0,1280,720,black));
  };
};
