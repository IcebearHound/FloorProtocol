'use strict';
// Inserted between the last two cards on the reel. We are on a lower
// bunk. The line of amber beneath the door is the only light in the hall.
const {createCanvas}=require('@napi-rs/canvas');
const {sin,ramp,bump,ink}=require('./press.cjs');
module.exports=function bedside(a,coupon) {
  const {c,box,line,group,p,dot,fade,mask,gradient,center,num,rivet}=a;
  const black='#02080d',iron='#142832',edge='#254048',aqua='#52716e',wet='#091820';
  const gleam='#c6a05d';
  const grit=createCanvas(640,320),surface=grit.getContext('2d');
  for(let i=0;i<20500;i++){
    surface.fillStyle=i%6?'#0307124c':'#c8d1a21d';
    surface.fillRect((i*53.61)%640,(Math.sin(i*151.11)+1)*563%320,1.15,.71);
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

  function sheets(t) {
    const inhale=sin(t*2.3)*5;
    group(0,493+inhale+133*ramp(t,3.65,3.94),()=>{
      p('M-50 14Q90 -66 278 -17Q357 -48 488 -75Q638 -103 820 -22Q993 8 1355 -72V208H-54Z',gradient(-84,145,'#304d4e','#152d39',black));
      p('M-12 20Q158 -77 353 8L531 57Q257 -6 154 29L-68 86Z','#49615b');
      p('M302 45Q432 -75 613 -69L525 -64L629 -47L509 -45Z',edge);
      p('M161 1Q284 0 403 77L688 150Q352 113 161 1M1112 -48L970 24L892 16L962 53L700 61L1300 141L1271 -41Z',wet);
      p('M-21 66Q141 0 193 19M352 100L511 117M530 -61L624 -65','#64766a',2);
      for(let i=0;i<11;i++)p('M'+(21+i*131)+' -48l-36 111l49 68','#06171c75',2);
      for(let j=0;j<4;j++)p('M-2 '+(29+j*35)+'Q408 '+(-87+j*64)+' 827 '+(59+j*41)+'T1387 -6','#bdb77e22',1.4);
    });
  }

  function unwelcome(t) {
    // At first only the hand is legible. A slit of light finds her face.
    // The door never opens. She vanishes before the reassuring card returns.
    const lean=ramp(t,.71,2.42), seen=bump(t,1.1,2.32,2.86,3.03);
    const light=bump(t,1.54,2.41,2.72,2.99),find=ramp(t,2.31,2.39);
    const shade=c.createLinearGradient(465,240,1016,267);
    shade.addColorStop(0,'#00070d00');shade.addColorStop(1,'#010609fa');
    box(0,0,1280,620,shade);
    if(seen>0) {
      const x=1212-283*lean,y=68+96*lean;
      fade(seen*(.57+.34*light),()=>group(x,y,()=>{
        a.visitor(-16*(1-find),8*(1-find),1-.82*find);
      },.44+.21*lean,-.18));
      // The same column of light stays fixed when her face passes it.
      const lit=c.createLinearGradient(651,165,1059,37);
      lit.addColorStop(0,'#01040a19');lit.addColorStop(.39,'#02080700');
      lit.addColorStop(.6,'#01030855');lit.addColorStop(1,'#02060cd1');
      box(0,0,1280,616,lit);
    }
  }
  function ticket(t) {
    const settle=ramp(t,.61,1.34);
    if(!settle)return;
    group(-41*(1-settle),267*(1-settle),()=>{
      p('M-66 556L36 470L145 496L177 522Q138 568 111 581L56 673H-51Z','#996940');
      p('M46 474L55 545L111 556L46 623L11 603Z','#ae8052');
      p('M-50 541L93 598L74 670H-108Z','#a86b24');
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
    },1,-.42*(1-settle));
  }
  function paint(t) {
    const shut=1-ramp(t,.015,.26);
    c.save();
    group(-20,13,()=>room(t),1.05,-.035);
    unwelcome(t);
    sheets(t);
    ticket(t);
    c.drawImage(grit,0,-4,1280,640);
    const shade=c.createRadialGradient(690,306,141,665,303,788);
    shade.addColorStop(0,'#00000000');
    shade.addColorStop(.59,'#00040823');
    shade.addColorStop(1,'#00030ab5');
    box(0,0,1280,620,shade);
    fade(shut,()=>box(0,0,1280,620,black));
    c.restore();
  }
  function front(t) {
    // The subtitle strip is an actual ledge. Keep the words in the centre
    // completely clear, including the optional in-game skip hint at right.
    const grab=bump(t,1.45,1.96,2.91,3.06), pull=ramp(t,2.84,3.03);
    if(grab<=0)return;
    const x=1013-34*pull, y=555+55*grab;
    mask(0,0,1280,612,0,()=>fade(ramp(grab,.06,.3),()=>group(x,y,()=>{
      // Her cuff has the very same lamp and bed as the one the film put
      // around our wrist. Only her knuckles cross in front of the caption.
      p('M-54 -9L-27 -75L129 -178L218 -84L66 8Z','#030b12');
      p('M-37 -8L-25 -70Q26 -128 148 -174L199 -114L54 5Z','#253934');
      p('M-47 -21L-20 -76L74 -130L125 -74L23 -12Z','#475843');
      p('M27 -64L125 -133L142 -108L60 -23Z','#13282a');
      p('M103 -156L397 -274V71L170 42Z',black);
      p('M107 -166L374 -287L369 -25L155 28Z',gradient(-229,-14,'#352f1f','#694820','#271f1a'));
      p('M111 -160L240 -228L183 -181L291 -218L175 -131L186 -109L132 -90Z','#815b27');
      p('M117 -163L193 -68L151 -99L159 -71L246 -104L173 -36L216 -49L169 -13Z','#382f1d');
      for(let i=0;i<13;i++)line(167+i*4,-69-i*4,209+i*13,-106-i*6,'#180f0e74',1.6);
      line(151,-144,197,-97,'#b6944d',2);
      group(110,-101,()=>{
        box(-61,-66,127,133,wet,24);
        box(-57,-63,114,121,'#104247',18);
        box(-44,-51,88,100,'#a09a6c',12);
        box(-35,-43,70,84,gradient(-44,40,'#9e6330','#c68732','#6e4b23'),8);
        box(-24,-3,49,13,ink,2);
        line(-26,-11,-26,15,ink,4);line(24,0,24,15,ink,4);
        dot(-16,-17,6,'#ffe698');
        p('M-34 -43H6L-11 41H-26Z','#faea8f25');
      },.87,-.52);
      p('M-101 23L-88 -33Q-44 -89 32 -64L77 -39L75 16H-70Z','#030b10');
      p('M-92 0L-87 -31Q-73 -46 -24 -62Q41 -69 78 -36L69 3Z',gradient(-59,3,'#354736','#6e7957','#394c43'));
      for(let i=0;i<4;i++) {
        const u=-77+43*i;
        p('M'+u+' -2Q'+u+' -37 15 -64','#162822',2.5);
        p('M'+(u+3)+' -3Q'+(u+5)+' -34 18 -63','#989569',1.4);
      }
    },1,-.055,.26+.74*grab)));
    fade(grab,()=>group(x,y,()=>a.hook(.89-.64*pull+sin(7*t)*.11),1.45,-.033,.31+1.06*grab+.29*pull));
  }
  return {paint,front};
};
