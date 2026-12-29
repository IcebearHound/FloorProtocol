'use strict';
const {ink,blue,mid,sea,teal,mint,paper,pale,gold,warm,red,skin,blush,night,
  pi,sin,cos,unit,ramp,lerp,bump}=require('./press.cjs');

module.exports = function ward(a) {
  const {group,fade,mask,box,oval,dot,line,gradient,p,type,center,num,dots,arrow,rivet,
    mark,swift,enamel,lamp,check,ticks}=a;

  function tiles() {
    box(0,0,1280,650,gradient(0,610,'#afe0c7','#6fb9aa'));
    for(let i=0;i<18;i++)line(i*76,0,i*76,600,'#f6fff36e',1.8);
    for(let j=0;j<8;j++)line(0,j*76,1280,j*76,'#f6fff36e',1.8);
    box(0,383,1280,249,sea);
    box(0,371,1280,10,paper);
    box(0,358,1280,8,mid);
  }
  function stamp(x,y,t) {
    group(x,y,()=>{
      box(-38,-147,76,133,'#ac3427',22);
      oval(0,-139,67,40,red);
      p('M-48 -142Q-28 -171 13 -161','#ffa579',7);
      box(-67,-68,134,41,red,18);
      box(-108,-47,216,38,ink,9);
      box(-100,-13,200,15,'#a53f33',4);
      line(-93,-36,91,-36,blue,5);
    },1,-.09*sin(t));
  }
  function pen(x,y,t) {
    group(x,y,()=>{
      p('M-6 -27H6L0 7Z',ink);
      p('M-16 -55H16L6 -11H-6Z',gold);
      box(-17,-291,34,241,ink,9); box(-17,-236,34,10,gold);
      box(-17,-281,34,6,gold);
      line(-8,-223,-8,-64,blue,6);
      line(9,-267,8,-202,paper,5);
      line(-14,-67,14,-67,gold,3);
    },1,.72+.06*sin(t*10));
  }
  function slip(t) {
    // The carbon underneath has already been collected, before the resident signs.
    const peel=ramp(t,5.08,6.16);
    group(587+peel*77,70+515*(1-ramp(t,.04,.86))+51*peel,()=>{
      box(16,17,552,480,'#06182038',7);
      box(0,0,552,480,'#aacac1',6);
      box(11,11,530,458,blue,4,2);
      type('领回时间',31,427,26,mid,{bold:.8});
      num('08:20',224,432,37,ink,1);
      group(414,422,()=>{
        box(-89,-26,178,52,'#94392c',5,4);
        center('本人已领',0,1,30,'#94392c',1.5,'Hei',4);
      },1,-.067);
      // The upper copy detaches with a tiny flex.
      group(-85*peel,-99*peel,()=>{
        box(7,11,555,480,'#0d3b4730',6);
        box(0,0,552,480,paper,5);
        for(let i=0;i<20;i++)dot(0,12+i*24,5,mid);
        box(19,16,514,446,mid,3,2);
        box(30,27,490,79,sea,2);
        mark(79,68,.77,paper);
        center('保管清单',239,66,42,pale,1.7,'Hei',5);
        box(395,41,106,49,paper,5);
        center('副联',448,65,29,sea,1,'Hei',4);
        type('姓名',54,147,25,mid,{space:4});
        line(147,172,298,172,mid,2);
        p('M155 159Q169 122 178 157Q183 174 189 140Q196 117 202 150Q210 174 232 143Q239 136 230 156Q226 166 245 159L275 144',ink,4);
        num('B-07',428,150,46,ink,1.5);
        line(31,191,520,191,sea,3);
        for(let i=0;i<3;i++) {
          const y=219+i*49;
          box(55,y-13,25,25,mid,3,2);
          check(69,y-4,17,sea,ramp(t,1.65+i*.27,1.96+i*.27));
          type(['工具箱','生活物资','急救用品'][i],114,y,25,ink,{space:2,bold:.7});
          line(44,y+23,510,y+23,'#a0c6b5',1.5);
        }
        line(32,350,519,350,sea,2);
        type('签收',54,402,26,mid,{space:3});
        line(149,427,307,427,mid,2);
        const draw=ramp(t,3.03,3.83);
        mask(146,358,158*draw+.1,81,0,()=>{
          p('M150 412Q158 386 172 391Q182 394 167 409Q149 422 175 415Q202 408 211 385Q220 372 219 404Q216 423 230 399Q237 379 242 401Q249 418 262 403L293 388',ink,4);
        });
        // Ink hits exactly when the rubber touches.
        if(t>=4.54)group(411,400,()=>{
          box(-88,-37,176,74,red,5,5); box(-82,-31,164,62,red,3,1.6);
          center('凭单取回',0,0,31,red,1.9,'Hei',3);
        },1,-.11);
        p('M505 480L552 434V480Z','#c5c9a6');
        p('M505 480L552 434L505 433Z',pale);
        // The nib is just behind the ink.
        const writing=ramp(t,3.24,3.99);
        group(0,-419*(1-bump(t,2.49,3.17,3.95,4.36)),()=>{
          if(t>2.4 && t<4.35)pen(150+146*writing,399+sin(writing*19)*12,t);
        });
        if(t>4.05 && t<5.41)stamp(410,402-629*(1-bump(t,4.12,4.54,4.71,5.35)),t);
      },1,-.028*peel);
    },1,-.036+.056*peel);
  }
  function desk(u) {
    const t=u*6.6;
    tiles();
    box(22,22,498,411,blue,12);
    box(31,32,479,394,mid,6);
    for(let i=0;i<4;i++){
      box(39,123+i*79,462,69,'#183d46',4);
      for(let j=0;j<14;j++) {
        const h=51+(j*73+i*37)%14;
        box(49+j*32,190+i*79-h,26,h,[teal,paper,'#deb563','#76bba7'][(i*8+j*11)%4],2);
        box(54+j*32,198+i*79-h,14,17,blue,2);
      }
    }
    box(31,116,478,319,'#0e354750');
    group(265,306,()=>a.staff('desk',t),1.04);
    enamel(59,22,425,84,sea); arrow(124,65,.82,gold,pi);
    center('接待台',302,65,42,pale,1.6,'Hei',9);
    box(0,494,1280,139,'#b87142');
    box(0,481,1280,45,'#f7bf79');
    box(0,523,1280,7,paper);
    group(104,490,()=>{
      box(-72,-12,144,18,ink,6);
      p('M-62 -11Q-53 -72 0 -72Q53 -72 62 -11Z',gold);
      line(0,-74,0,-82,ink,9);line(-15,-84,15,-84,blue,12);
      p('M-41 -33Q-32 -53 -15 -56',paper,8);
    },.89,0,.89-.04*sin(t*5));
    box(453,466,151,42,mid,12); box(438,463,174,13,red,6);
    group(242,555,()=>{
      box(-184,-33,368,70,mid,5); box(-178,-30,356,64,sea,5);
      center('核对姓名和物品',0,0,33,paper,1.2,'Hei',4);
    });
    slip(t);
  }
  function glass(t) {
    // Empty isolation bay. The IV drip is the only movement behind the glass.
    box(344,-9,418,550,blue,15);
    box(363,-8,378,518,sea,13);
    mask(379,19,345,444,26,()=>{
      box(379,18,345,448,gradient(0,464,blue,'#518a86'));
      for(let i=0;i<6;i++)line(376+78*i,0,376+78*i,476,'#95d5cb49',3);
      line(360,258,763,258,mid,5);
      box(396,245,224,86,mid,14);
      box(403,252,210,76,'#588b86',9);
      for(let x=425;x<602;x+=36)box(x,266,13,42,'#407370',6);
      box(359,296,221,47,'#96c9ae',21);
      box(557,302,172,44,'#619d91',13);
      line(660,79,660,464,ink,12);
      line(656,80,656,465,'#6ea59e',3);
      line(594,74,687,74,'#649a90',9);
      for(const x of [596,686])dot(x,74,8,mid);
      line(601,78,601,111,mid,6);
      box(569,107,65,90,mid,10);
      box(575,112,53,76,'#b0d7c5',6);
      box(578,150,47,35,'#6ba799',4);
      for(let y=122;y<178;y+=9)line(579,y,588,y,mid,2);
      box(596,186,12,32,mid,3);
      box(594,208,16,34,'#9ccaba',6);
      p('M602 242V275Q602 321 524 339',ink,3);
      const drip=(t*1.36)%1;
      oval(602,213+23*drip*drip,3,4,sea);
      for(let x=701;x<748;x+=16)box(x,12,12,327,'#659c90',6);
      box(379,19,345,444,'#09414c2d');
      for(let i=0;i<3;i++)line(316+i*130,514,542+i*130,-10,'#eafff817',35);
      box(379,329,345,14,teal);
      box(379,347,345,48,'#edfff080');
      center('隔 离 区',540,370,26,blue,1);
    });
    box(352,395,101,81,ink,11);
    lamp(403,426,11,true);
    line(379,456,427,456,teal,5);
  }
  function exam(u) {
    const t=u*3.5;
    tiles(); glass(t);
    box(1056,0,167,396,paper);
    for(let i=0;i<3;i++){
      box(1061+i*54,0,36,395,mint);
      box(1061+i*54,0,19,395,teal);
    }
    group(908,258+sin(t*3)*6,()=>a.staff('doctor',t),-1.46,.07-.2*ramp(t,1.1,2.3),1.46);
    box(0,503,1280,132,'#5fae9e');
    box(0,518,1280,9,mint);
    // Patient's clothed forearm. A clean dressing replaces the old one.
    group(-361*(1-ramp(t,.05,1.1)),0,()=>{
      p('M81 451L556 485Q614 450 660 471L691 479L804 491Q826 504 807 518L772 524Q801 535 771 549Q782 563 760 568L718 581Q664 598 595 584L97 589Z',skin);
      p('M346 565L586 566Q657 592 766 554L730 584Q665 603 591 587L346 591Z',blush);
      p('M605 481Q636 453 685 452Q719 450 723 465Q719 479 693 482Q669 486 658 504',skin);
      p('M617 478Q645 453 696 453Q713 453 713 466Q712 477 669 485L655 507',blush,4);
      for(let i=0;i<3;i++)line(709,520+i*20,780-i*11,518+i*20,blush,3);
      p('M-74 390L327 439L303 618H-74Z',gold);
      p('M257 418L341 428L314 623H221Z',warm);
      line(304,445,278,605,paper,4);
      dot(282,548,8,ink);
      group(477,531,()=>{
        box(-59,-70,118,135,'#dfc496',13);
        for(let j=0;j<6;j++)line(-44+j*18,-67,-34+j*18,60,paper,2.5);
        mask(-87,-73,174*ramp(t,1.44,2.1)+.1,152,0,()=>{
          box(-68,-68,142,135,pale,11);
          for(let j=0;j<4;j++)line(-57+j*33,-65,-30+j*33,63,'#bfd9cf',4);
          group(2,-13,()=>{
            box(-31,-24,62,49,'#cde3c9',7);
            line(-13,0,13,0,sea,8); line(0,-13,0,13,sea,8);
          });
        });
      },1,.097);
    });
    // A gloved hand presses the gauze down, then lifts clear.
    group(505+415*(1-bump(t,.83,1.68,2.15,3.08)),487-144*(1-bump(t,1,1.75,2.13,2.96)),()=>{
      p('M530 -110L150 -77L89 -26L136 53L533 32Q633 4 598 -88Z','#c2e2da');
      p('M525 -114Q589 -112 595 -76L158 -84L124 6L520 -25Q578 -43 563 -97Z',pale);
      p('M165 -60L78 -58Q42 -75 -2 -50L-69 8Q-77 29 -54 26L-11 -2L-45 34Q-53 51 -32 50L13 26Q69 53 125 29L166 17Z','#77bdcd');
      p('M-29 30L13 -4M-8 28L26 0M53 28Q88 19 87 -6',blue,3.5);
      line(149,-75,169,27,teal,11);
    });
    enamel(38,30,381,103,sea); arrow(354,82,.87,gold);
    center('医务台',193,82,45,paper,1.8,'Hei',6);
    group(39,165,()=>{
      box(6,8,286,222,'#102f3944',6);
      box(0,0,286,222,paper,4);
      box(0,0,286,54,blue,4);
      center('明早值班表',143,26,25,paper,.9,'Hei',5);
      num('08:00 – 09:00',143,94,30,ink,1.3);
      line(19,118,267,118,sea,2);
      for(const i of [0,1]){
        type(i?'公共区':'隔离区',24,146+42*i,25,mid,{bold:.7});
        type(i?'林护士':'陈医生',167,146+42*i,25,ink,{bold:1.1});
      }
    });
    box(963,511,274,77,sea,12);
    center('陈医生',1100,550,36,paper,1.5,'Hei',6);
  }

  function steam(x,y,t,s) {
    group(x,y,()=>{
      for(let j=0;j<3;j++) {
        const r=(t*.56+j*.359)%1;
        group((j-1)*49+sin(t*3+j)*8,-128*r,()=>{
          fade(.68*sin(r*pi),()=>p('M0 0Q-21 -21 2 -45Q20 -62 0 -94',pale,7-3*r));
        },1,sin(t*2+j)*.13);
      }
    },s);
  }
  function bowl(t) {
    oval(0,46,126,41,blue);
    oval(0,38,116,36,paper);
    const body='M-236 -98Q-210 48 -10 65Q196 65 236 -96Z';
    p(body,gradient(-85,60,pale,'#e6ecce','#b0cbbe'));
    p('M-208 -31Q-3 112 206 -31',sea,8);
    p('M-195 -13Q3 121 193 -12',teal,3);
    oval(0,-99,239,89,blue);
    oval(0,-106,237,88,pale);
    oval(0,-107,219,73,'#94c2b0');
    oval(0,-101,211,66,'#ae5129');
    // Rice, greens and tomato on a shallow plate.
    oval(-46,-136,133,71,paper);
    for(let i=0;i<52;i++){
      const f=sin(i*2.33)*.91;
      const x=-46+f*133, y=-139+cos(i*4.1)*65*Math.sqrt(1-f*f);
      oval(x,y,12,8,i%3===0?'#e7dbb4':pale);
    }
    for(let i=0;i<15;i++) {
      const x=76+72*sin(i*1.24), y=-126+29*cos(i*3.8);
      group(x,y,()=>{
        oval(1,-8,45,17,['#4f8f4e','#2c7057','#8db747'][i%3]);
        p('M-42 -7Q-15 -13 23 -6','#c9d163',4);
      },.76,sin(i*4.8)*1.2);
    }
    for(let i=0;i<9;i++){
      const x=-55+116*sin(i*1.4), y=-109+35*cos(i*4.3);
      group(x,y,()=>{
        p('M-29 -3Q-29 -17 -13 -14L19 -12Q32 -6 27 11Q22 30 -13 21Q-26 17 -29 -3Z','#a33624');
        p('M-29 -6Q-27 -23 -4 -19L21 -14Q35 -8 23 5Q3 20 -21 9Q-29 6 -29 -6Z',i%2===0?red:warm);
        line(-16,-9,3,-9,'#ffbf72',5);
      },1,sin(i*4.7)*.58);
    }
    p('M-235 -95Q-232 -37 -113 -28Q14 -5 155 -41Q227 -57 235 -97Q205 2 3 -1Q-200 -4 -235 -95Z',pale);
    swift(10,16,.61,sea);
    for(const dx of [-116,-81,81,116])dot(dx,5-dx*dx/850,5,teal);
    steam(-12,-186,t,1);
  }
  function coupon(x,y,copy) {
    const color=copy?'#af5237':sea;
    group(x,y,()=>{
      box(7,9,394,148,'#102f3935',9);
      box(0,0,394,148,paper,9);
      box(13,13,368,122,color,3,2);
      box(24,24,104,100,color,5);
      num(copy?'13':'12',76,81,76,paper,2.4);
      for(let j=0;j<13;j++)box(143,17+j*9,2,5,mid);
      center(copy?'早餐':'晚餐',208,49,30,color,1.5,'Hei',6);
      // Matching serial panels: the projector can overprint the local wristband.
      box(165,77,129,42,'#eadfbd',2);
      num('S-•••',230,101,27,ink,1);
      for(let j=0;j<15;j++)box(303+j*4.2,42,[1.6,3,1.6,1.2,3][j%5],71,ink);
      swift(277,49,.32,color);
    });
  }
  function meal(u) {
    const t=u*6.8;
    box(0,0,1280,652,gradient(0,620,'#237478','#154552'));
    for(let j=0;j<9;j++)line(0,j*81,1280,j*81,'#63bcaa33',3);
    box(0,192,1280,452,'#e4a65f');
    for(let i=0;i<16;i++)line(0,209+i*29,1280,204+i*29,'#fee5a844',3);
    for(let i=0;i<3;i++){
      const x=248+i*408;
      box(x-160,52,312,201,ink,12);
      box(x-150,51,290,190,mint,9);
      box(x-133,69,254,116,mid,6);
      mark(x,124,.97,teal);
    }
    box(-8,168,1300,49,mid,7);
    box(-8,177,1300,13,mint);
    enamel(57,38,391,108,sea);
    center('配餐台',209,92,46,pale,1.9,'Hei',6); arrow(380,92,.9,gold);
    // One setting, with a regular half-tone linen pattern.
    box(503,242,728,333,'#7b5e35',35);
    box(497,230,729,337,'#34834f',36);
    box(505,230,711,321,'#78bd62',28);
    box(516,242,688,298,'#e8eda3',21,3);
    for(let y=253;y<540;y+=8)line(528,y,1192,y,'#dcf8914d',2);
    for(let i=0;i<100;i++)line(524+i*6.76,260,524+i*6.76,522,'#4b9e4c77',2);
    oval(823,408,236,91,'#276c47');
    oval(823,408,217,76,'#39844d');
    oval(823,408,221,79,'#b7e88e',3);
    for(let i=0;i<2;i++)group(1105+i*28,409,()=>{
      p('M-9 -205H10L5 103H-4Z',ink);
      p('M-6 -206H7L2 103H-2Z',paper);
      box(-9,-205,18,94,red,4);
      for(let j=0;j<3;j++)box(-8,-148+j*8,16,4,gold);
    },1,.17);
    // Steam at the unoccupied setting begins *before* breakfast is printed.
    const extra=bump(t,4.55,5.08,5.96,6.52);
    fade(extra*.78,()=>steam(246,254,t+.7,.95));
    const slide=ramp(t,.48,2.5);
    group(1410-587*slide,400-182*(1-slide)-sin(slide*pi)*65,()=>{
      const reach=1-ramp(t,2.42,3.36);
      if(reach>0)group(112+453*(1-reach),23-111*(1-reach),()=>{
        p('M26 -18Q31 -71 91 -62L176 -142L245 -42L107 21Q44 70 -43 30Q-60 16 -48 4Z',blush);
        p('M109 -92L261 -205H518L522 -95L215 -1Z',paper);
        p('M98 -78L145 -116L231 4L195 30Z',teal);
      });
      bowl(t);
    });
    // The original stays put. The other gets collected from the wrong side.
    const pulled=ramp(t,5.96,6.48);
    if(extra>0)coupon(57-25*pulled,225+174*ramp(t,4.55,5.08)+255*pulled,1);
    coupon(57-488*(1-ramp(t,2.76,3.5)),225,0);
    if(t>4.87&&t<6.56)group(204-25*pulled,585+243*(1-ramp(t,4.88,5.66))+255*pulled,
      ()=>a.reach(sin(t*12)),.94,-.16);
    group(821,527,()=>{
      box(-160,-38,320,76,sea,38);
      center('每人一份',0,0,36,paper,1.4,'Hei',7);
    },ramp(t,3.62,4.18));
  }
  function bed(x,y,s,lit) {
    group(x,y,()=>{
      line(-74,-43,-74,51,ink,11); line(71,-12,71,51,ink,11);
      box(-69,-12,136,39,paper,6);
      box(-68,-11,39,22,pale,9);
      box(-36,-11,102,34,lit?gold:mint,8);
      box(-78,16,154,18,ink,6);
      lamp(-51,-42,10,lit);
    },s);
  }
  function hall(t) {
    // One failed fluorescent tube. The stranger has her back to the room;
    // it is the shoulder strap and the two slides that identify the coat.
    const failing=ramp(t,1.63,1.85);
    if(!failing)return;
    fade(.48*failing,()=>box(611,-5,590,576,'#332e27'));
    if(t>1.84){
      const near=ramp(t,1.85,3.48), crane=ramp(t,2.41,2.61);
      group(777-17*near,158+54*near,()=>{
        p('M-48 405L-119 569L-8 529L40 397Z','#452f2d76');
        for(let i of [-1,1]){
          group(i*36,0,()=>{
            p('M-37 178L26 190Q40 224 24 290L19 408L-17 410L-22 277Z',ink);
            p('M-14 199L-32 204L-22 277L-17 410L-6 410L-7 274L-2 266Z',night);
            box(-26,394,54,31,night,9);
            box(-21,417,45,5,blue,2);
          });
        }
        p('M-97 196Q-112 229 -101 289L-89 259L-86 297L-79 248L-72 270L-70 209ZM82 191Q83 249 95 283L96 252L110 305L109 264L123 286L116 211Z','#322526');
        p('M-85 215L-64 124L-79 61Q-97 27 -31 13H30Q83 17 82 64L69 123L86 218Q27 236 -85 215Z',gradient(5,221,'#dda441','#bc752c','#804729'));
        p('M-85 215L-66 126L-67 81L-37 170L-45 187L-12 217ZM68 79L68 137L17 154L39 130Z','#8a4727');
        p('M-71 33Q-93 44 -96 97L-109 214L-71 222L-59 104L-60 57ZM76 34Q91 43 102 119L118 222L86 227L70 134L56 97Z','#995521');
        p('M-72 39L-87 102L-83 182L-103 191L-97 113L-99 91Q-95 45 -72 39ZM83 54L94 172L111 190L102 117Z','#c58f30');
        p('M-104 209L-72 216M83 217L116 212','#e9b974',4);
        line(-57,30,72,204,night,19);
        line(-51,36,65,194,blue,5);
        p('M-47 6L-39 38L-4 52L43 10Z','#e7ba6b');
        p('M-32 11L-27 -67H26L27 15L12 34H-30Z',night);
        group(-18*crane,-56-27*crane,()=>{
          p('M-90 82Q-67 32 -78 -32Q-72 -100 0 -100Q77 -93 79 -23Q78 40 94 72L64 87L56 67L47 91L-19 94L-63 87L-72 66L-77 85Z',night);
          p('M-63 -69Q-89 -20 -72 51L-51 63Q-70 -4 -40 -82Z',blue);
          for(let j=0;j<14;j++){
            let x=j*9-58;
            p('M'+x+' -66Q'+(x-15)+' -4 '+(x+4)+' '+(86-j%3*8),'#38606082',1.1);
          }
          line(41,-40,68,-16,gold,6);line(46,-53,74,-28,warm,5);
        },.85,-.32*crane);
        for(let i=0;i<6;i++)p('M-65 -47 Q-84 7 '+(-55-crane*41)+' '+(13+i*5+19*crane),night,2);
      },.64+.61*near);
    }
    fade(bump(t,1.63,1.85,1.9,2.08)*.89,()=>box(610,0,589,580,night));
  }
  function dorm(u) {
    const t=5.36*u, shut=ramp(t,2.18,3.99);
    box(0,0,1280,635,gradient(0,610,'#083141','#356368'));
    box(0,369,1280,254,blue);
    box(0,384,1280,8,mid);
    // The camera is on the room side. The brighter strip of corridor narrows to the jamb.
    box(594,-5,611,634,night);
    mask(617,0,567,575,0,()=>{
      box(617,0,567,570,gradient(0,571,paper,'#ffbd69'));
      for(let i=0;i<4;i++){
        const x=619+i*194;
        box(x,74,151,301,'#ac7952',8);
        box(x+9,89,132,282,'#cc9259',6);
        box(x+27,110,96,110,'#eec77c',4);
        line(x+64,212,x+111,130,'#fff1b254',17);
        dot(x+111,265,8,ink);
        dot(x+111,265,5,paper);
        line(x+15,378,x-233,582,'#da915d',4);
        box(x,-6,119,21,pale,7);
      }
      line(611,386,1186,386,'#ef9661',11);
      line(615,433,1181,433,'#ffe89d',8);
      line(615,496,1181,496,'#ffe89d',8);
      hall(t);
    });
    box(618,547,566,49,gold);
    p('M622 568L1176 572L1320 632H148Z','#ffbe4a45');
    // Two sets of shoes stop outside the room.
    for(let i=0;i<4;i++){
      const x=749+i*66+(i>1?100:0);
      group(x,636-69*ramp(t,4.04+(i%2)*.18,4.55+(i%2)*.23),()=>{
        oval(0,0,24,11,night);
        p('M-20 1L-48 58H-8L20 1Z','#0a2734db');
      },1,i%2?.08:-.08);
    }
    box(604,-5,15,598,teal); box(1182,-5,12,598,teal);
    group(1182,0,()=>{
      box(-562,-30,565,592,ink,8);
      box(-552,-30,555,576,mid,8);
      box(-504,-10,464,339,blue,16);
      box(-496,-8,448,328,sea,12);
      box(-486,5,428,303,mid,10);
      enamel(-438,49,330,153,blue);
      center('寝  室',-271,103,43,paper,1.5);
      center('门禁独立   请勿代开',-271,161,21,mint,.65);
      box(-527,314,106,177,night,12);
      lamp(-473,349,11,t>=4.12);
      dot(-475,420,33,teal);
      group(-477,420,()=>{
        line(0,0,111,0,ink,30);
        line(0,-3,110,-3,gold,22);
        box(0,-10,100,6,paper,3);
      },1,.6*bump(t,2.23,2.91,3.93,4.23));
      box(-355,410,223,56,ink,8);
      box(-345,418,203,21,night,6);
      box(-345,415,203,11,teal,4);
      box(-524,515,492,7,'#60a191');
      box(-560,-10,11,567,sea);
    },.105+.895*shut,0,1);
    group(57,52,()=>{
      enamel(0,0,467,95,sea);
      center('按腕带找床位',234,49,41,pale,1.6,'Hei',5);
      box(30,135,406,157,'#14535a',18);
      bed(133,220,1.03,true); bed(339,220,1.03,false);
      arrow(136,311,.66,gold,-pi/2);
    });
    // Use the two matching yellow *marks*, never a sample room number.
    group(-680*(1-bump(t,.0,.87,3.94,4.74)),0,()=>{
      p('M-40 425L283 411L337 381Q368 368 389 387L439 411L515 415Q541 415 541 435Q539 449 517 458L500 458Q529 479 500 494Q513 513 484 524Q481 546 449 546L340 555L286 546L-32 566Z',skin);
      p('M266 542L337 537Q458 543 504 504Q500 528 482 529Q477 550 432 551L336 557L268 548Z',blush);
      for(let j=0;j<3;j++)line(416,458+j*33,505-j*12,456+j*33,blush,4);
      p('M-13 401L92 397L91 572L-15 579Z',warm);
      box(70,397,74,176,gold,7);
      line(129,411,129,562,paper,4);
      box(154,396,152,165,teal,24);
      box(164,404,132,147,paper,18);
      box(173,412,114,129,gold,13);
      bed(231,474,.56,true);
    });
    fade(ramp(t,4.32,5.2),()=>box(0,0,1280,621,'#071b3159'));
    fade(ramp(t,4.03,4.61),()=>{
      box(62,424,445,115,ink,11);
      center('从里面关好门',284,483,40,paper,1.3,'Hei',3);
      line(80,517,487,517,teal,4);
    });
  }
  const endCard=require('./cut.json').at(-1);
  const afterHours=require('./bedside.cjs')(a,coupon,endCard);
  const [cutIn,cutOut]=endCard.insert;
  function nightfall(u) {
    const frame=Math.round(u*endCard.frames);
    if(frame>=cutIn&&frame<cutOut)return afterHours(frame-cutIn);
    // Hold the identical station card across the insert. When it comes
    // back, the thirteenth light is still on but the window is empty.
    const returned=frame>=cutOut;
    const t=returned?3.45:frame*3.48/91;
    box(0,0,1280,720,gradient(0,612,ink,sea));
    dot(1065,147,124,'#ffe08a15'); dot(1065,147,101,'#ffe08a20'); dot(1065,147,85,paper);
    dot(1032,121,76,'#164d52');
    for(let i=0;i<46;i++){
      const x=46+(i*73)%1200,y=34+((137*i)%305);
      if(x>370&&x<902||x>939&&y<246)continue;
      dot(x,y,1.4+cos(t*2+i),paper);
    }
    for(const x of [-14,83,272,808,1044,1201]){
      group(x-20*t,331+37*sin(x),()=>{
        box(0,0,164,3,mint,2); box(29,9,67,4,teal,2);
      });
    }
    const wings=.61*ramp(t,0,2.94);
    swift(247+145*t,239-72*t,1.04-wings,paper,sin(t*7));
    swift(153+121*t,251-65*t,.83-wings*.8,gold,sin(t*7+1.05));
    // Windows go dark in pairs. A final lamp comes on in the margin.
    for(let i=0;i<19;i++) {
      const x=i*74-23, y=453+37*cos(i*3)+38*sin(i*7);
      box(x,y,74,270,blue);
      box(x+11,y-9,36,12,blue);
      for(let r=0;r<3;r++)for(let j=0;j<3;j++){
        const on=(i*71+j*11+r*23)%13>r+3+t*2.4;
        box(x+9+j*21,y+15+r*27,11,15,on?'#9fc7a0':mid);
      }
    }
    box(0,548,1280,101,ink);
    for(let i=0;i<13;i++){
      const x=83+i*94;
      box(x-46,507,92,73,ink);
      box(x-45,502,90,6,night);
      box(x-33,523,64,43,i===12?(t>2.42?gold:blue):t>(i%6)*.34+.36?blue:paper,5);
      if(i===12&&t>2.42&&!returned) {
        dot(x,538,7,night);
        p('M1197 564Q1194 544 1211 544Q1227 544 1224 564Z',night);
      }
      box(x-2,521,4,51,ink);
      box(x-33,533,66,3,ink);
    }
    line(0,592,1280,592,mint,2);
    group(640,236-12*ramp(t,0,2.8),()=>{
      box(-288,-98,576,227,'#114851',48);
      box(-280,-91,560,212,paper,45);
      box(-269,-80,538,190,teal,36,2);
      mark(-97,-31,.69,sea);
      num('SAFE-07',46,-27,38,sea,1.3);
      center('祝您晚安',0,50,77,ink,2.3,'Song',11);
      for(const x of [-246,246])for(const y of [-51,84])rivet(x,y,4);
    });
  }
  // The line has finished before we cut to the bunk. No graphics or
  // captions are interposed between the first touch and contact.
  nightfall.fullFrame=u=>{
    const frame=Math.round(u*endCard.frames);
    return frame>=cutIn&&frame<cutOut;
  };
  return [desk,exam,meal,dorm,nightfall];
};
