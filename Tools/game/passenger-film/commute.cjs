'use strict';
const {ink,blue,mid,sea,teal,mint,paper,pale,gold,warm,red,skin,blush,night,
  pi,sin,cos,unit,ease,ramp,lerp,bump}=require('./press.cjs');

module.exports = function commute(a) {
  const {group,fade,mask,box,oval,dot,line,gradient,p,type,center,num,dots,arrow,rivet,
    mark,swift,enamel,lamp,check}=a;
  // A low skyline with three parallax planes, borrowed again in the carriage windows.
  function town(y,x,distance,face,light) {
    const widths=[96,52,85,67,109,42,52,73,110,54,75,44];
    const height=[91,64,132,174,150,98,120,87,155,64,184,150];
    let u=x-859;
    for(let i=0;u<1520;i++) {
      const k=i%widths.length, w=widths[k], h=height[k]*distance;
      box(u,y-h,w,h+15,face);
      if(i%3!==2)box(u+w*.24,y-h-11,w*.39,12,face);
      if(i%3===0)line(u+30,y-h-8,u+30,y-h-38,face,2.5);
      for(let b=0;b<Math.floor((w-10)/19);b++)for(let j=0;j<h/24-1;j++)
        if((i+j*11+b*13)%7<5)box(u+9+b*18,y-h+14+j*23,9,11,light);
      u+=w;
    }
  }
  function scenery(t) {
    const late=ramp(t,1.35,3.85);
    box(0,-60,1280,800,gradient(0,460,'#81dace','#ffebbc',paper));
    fade(late,()=>box(0,-60,1280,800,gradient(0,465,'#316c85','#ffbf83','#ffdf9a')));
    const y=224+late*74;
    dot(941,y,160,'#fffae050'); dot(941,y,137,gradient(y-150,y+30,pale,'#ffd366'));
    group(960,y,()=>dots(-92,-16,171,55,'#fa9c4d88',7,1.5));
    for(const [x,h,w] of [[840,133,241],[762,303,210],[1124,208,189],[1010,260,365],[3,129,221]]) {
      group(x-9*t,h,()=>{
        box(0,0,w,7,'#fff3d2',4);
        box(w*.12,-16,w*.45,6,'#fff3d2',4);
        box(w*.62,15,w*.25,3,'#fff3d2',2);
      });
    }
    town(465,-15*t,.98,'#78aba0','#acd7bb');
    town(505,-25*t,1.07,'#42847c','#9dc3a8');
    for(let i=0;i<=23;i++){
      const x=i*69-38*t, h=460+sin(i*8)*12;
      dot(x,h,45,sea); dot(x-23,h+5,33,mid);
      line(x,h+18,x-10,h-25,mint,2);
    }
    swift(824+48*t,132+13*sin(2*t),.97,ink,sin(7*t));
    swift(750+47*t,170+10*sin(1.5*t),.58,blue,sin(7*t+1));
    for(const x of [808-18*t,1236-18*t]){
      box(x,275,7,268,blue);
      p('M'+x+' 281l-53 25h145l-85 -25',blue,4);
      line(x+42,262,x+42,318,blue,4);
    }
    line(0,325,1280,307,blue,2.2);
    line(0,285,1280,260,blue,2.6);
    for(let i=1;i<=6;i++)line(i*204,285-i*4,i*204,324-i*3,blue,1.5);
  }
  function person(x,y,s,col,hat=false) {
    group(x,y,()=>{
      oval(0,-104,11,14,col); box(-6,-93,12,14,col);
      p('M-18 -41L-16 -78Q-15 -88 0 -88Q15 -88 16 -78L18 -41L11 -39L9 0H2L0 -33L-5 0H-13L-11 -41Z',col);
      if(hat)p('M-17 -107V-112H-12L-9 -123H10L13 -112H20V-107Z',col);
    },s);
  }
  function train(t) {
    box(0,552,1280,90,'#164350');
    box(0,559,1280,9,'#89b2a2');
    for(let i=0;i<32;i++)box(i*48,568,6,51,night);
    const drive=lerp(-360,1500,1-(1-unit((t+.28)/4.75))**1.6);
    group(drive,543,()=>{
      box(-3000,-14,2935,22,night,9);
      for(let j=0;j<3;j++){
        group(-j*988,0,()=>{
          for(let i=0;i<3;i++) {
            box(-208-i*309,-20,105,27,night,6);
            for(let x of [-186,-124])dot(x-i*309,1,14,night);
          }
          box(-945,-219,648,22,mid,7);
          box(-1004,-197,92,153,night,10);
          for(let i=0;i<8;i++)box(-1001+5*i,-189,2,133,'#385d65');
          const outline=j?'M-978 -10V-179Q-978 -210 -949 -210H-44Q-13 -210 -13 -184V-10Z':
            'M-978 -10V-179Q-978 -210 -949 -210H-146Q-93 -210 -53 -160L-2 -84Q16 -54 -4 -28Q-18 -10 -54 -10Z';
          p(outline,paper);
          box(-976,-174,862,99,sea);
          box(-978,-70,934,10,teal);
          box(-978,-53,948,4,gold);
          box(-978,-26,923,13,'#b7c5b6');
          for(let i=0;i<3;i++) {
            const x=-940+i*274;
            box(x,-167,95,152,'#bccebf',3); box(x+2,-165,91,146,paper,3);
            line(x+48,-165,x+48,-16,blue,2);
            for(const dx of [8,54])box(x+dx,-155,33,76,blue,5);
            box(x+108,-157,144,73,night,8);
            mask(x+110,-154,140,68,6,()=>{
              box(x+110,-154,140,68,gradient(-154,-86,mid,blue));
              for(let k=0;k<3;k++)person(x+135+k*39,-29,.87-k*.04,ink,i===2&&k===1);
              // Despite the motion, there is a fourth upright passenger at the same spot.
              person(889-drive+j*988,-32,1.12,night,true);
              group(x+123,-165,()=>p('M0 88L51 0H89L39 88M47 88L97 0H108L59 88','#f5fff134'));
            });
          }
          if(!j) {
            p('M-101 -181Q-76 -167 -49 -123L-22 -84H-61Q-85 -85 -103 -112L-136 -166Q-147 -185 -101 -181',night);
            p('M-78 -153L-42 -99H-60L-109 -153Z','#80cec855');
            box(-37,-67,30,19,gold,8); box(-34,-65,25,10,pale,5);
            mark(-99,-90,.43,paper);
            num('07',-82,-40,26,sea,1);
          }else box(-99,-154,66,76,blue,8);
        });
      }
    });
    box(0,575,1280,50,'#0c3842'); line(0,580,1280,580,mint,2);
    for(let x=0;x<1300;x+=115){box(x,586,4,27,mid);box(x+17,592,77,5,blue);}
  }
  function title(u) {
    const t=u*4.2;
    scenery(t); train(t);
    group(-25*(1-ramp(t,0,.6)),0,()=>{
      box(-48,-20,699,392,'#082e3430',38);
      box(-54,-32,687,389,paper,38);
      box(-48,-8,663,348,sea,26,3);
      mark(107,59,.94,sea);
      type('槐荫里站    ／    转运专列',173,57,25,sea,{space:3,bold:.6});
      type('SAFE-07',68,164,113,ink,{face:'DIN',bold:4,space:5});
      type('入住须知',65,258,76,sea,{space:11,bold:3.6});
      dot(529,254,39,gold); arrow(529,254,.79,ink);
      for(let i=0;i<12;i++)dot(83+i*28,317,5.5,i<unit(t/3.25)*12?teal:'#ccdbc8');
      fade(bump(t,2.82,3,3.6,3.72),()=>dot(83+12*28,317,5.5,teal));
      rivet(596,29,5); rivet(596,317,5);
    });
  }
  function handset(t) {
    const call=bump(t,3.89,4.09,5.31,5.58);
    const y=145*(1-ramp(t,.05,.82))+6*sin(t*1.7);
    group(891+sin(t*72)*call*2,316+y,()=>{
      // Hand grips the long rails; the thumb remains clear of the task labels.
      p('M33 184L126 75Q166 17 184 49Q200 66 175 113L152 211L192 341H-10L-19 234Z',skin);
      p('M20 167L123 95L120 210L88 243L32 277L-6 248Z',blush);
      box(-146,-271,291,541,night,36);
      box(-142,-268,283,533,blue,34,5);
      box(-132,-256,263,510,ink,26);
      mask(-131,-255,262,509,27,()=>{
        box(-131,-255,262,509,pale);
        box(-131,-255,262,163,sea);
        type('20:30',-114,-222,18,paper,{face:'DIN'});
        box(-47,-247,92,18,night,9); dot(28,-238,4,mid);
        type('无服务',26,-222,15,paper);
        box(82,-231,31,13,paper,3,2); box(86,-227,19,6,paper);
        center('入住流程',0,-156,34,pale,1.35);
        mark(-74,-48,.61,sea);
        type('SAFE-07',-29,-47,27,ink,{face:'DIN',bold:1.2});
        for(const [i,label] of ['接待台登记','医务台体检','领餐','就寝'].entries()){
          const a=ramp(t,.38+i*.27,.9+i*.27);
          fade(a,()=>{
            const v=14+i*57+20*(1-a);
            if(!i)box(-115,v-21,230,48,'#ffe097',7);
            dot(-78,v,15,!i?ink:'#b4d0c3');
            num(''+(i+1),-78,v,19,!i?paper:ink,.5);
            type(label,-45,v,21,ink,{bold:.4});
          });
        }
        box(-46,239,92,4,mid,2);
        fade(call,()=>group(0,-175-142*(1-call),()=>{
          box(-123,-35,246,125,'#0a2936',18);
          dot(-79,17,24,teal);
          group(-78,17,()=>p('M-9 -14L-3 -4L-7 0Q-3 6 2 7L7 3L16 9Q3 26 -16 -5Q-18 -10 -9 -14',paper));
          type('本机号码',-43,1,24,paper,{bold:1.2});
          type('通话中  00:0'+(t<4.66?1:2),-43,33,19,mint);
          type('明天    08:20',-43,66,18,paper);
        }));
      });
      for(let i=0;i<3;i++){
        group(145+sin(t*1.7+i)*2,10+i*54,()=>{
          box(-19,-15,64-i*4,39,blush,18); box(-19,-19,64-i*4,36,skin,18);
          box(-14,-13,22,19,'#ffdfb5',9);
        },1,-.24+i*.1);
      }
      p('M-43 344L-61 231Q-118 192 -155 137L-199 28Q-212 -8 -190 -18Q-166 -25 -154 1L-124 63Q-99 101 -95 146L-5 277L13 352Z',skin);
      line(-187,-2,-180,11,'#ffdfb6',13);
      p('M-60 293L170 231L229 384H-20Z',gold);
      line(-44,308,164,253,warm,5);
    },.92,-.16+.095*ramp(t,.1,1));
  }
  function mobile(u) {
    const t=6*u;
    box(0,0,1280,720,gradient(0,612,'#f7eed8','#d9ddc9'));
    const tunnel=bump(t,3.46,4.07,5.34,5.84);
    for(const x of [-424,274,972]){
      box(x-9,56,656,369,mid,40);
      mask(x,65,638,351,32,()=>{
        box(x,65,638,351,gradient(93,405,ink,mid));
        town(422,180-t*63,1.9,'#316f72','#9ed1b8');
        for(let i=0;i<5;i++)box(x+((t*151+i*237)%850)-200,163+i*15,170,3,mint);
        // A tunnel kills the view beyond the glass, not the reflection.
        fade(tunnel,()=>box(x,65,638,351,gradient(65,416,'#020f19',night)));
        for(let i=0;i<3;i++)line(x+52+i*240,348,x+200+i*240,98,'#ceeeda25',44);
      });
    }
    box(0,470,1280,183,teal,19);
    box(0,476,1280,5,mint);
    for(const x of [202,525,960,1116])group(x,0,()=>{
      box(-5,0,10,93,ink); box(-11,68,22,35,mint,6);
      p('M-5 102L-38 165Q-39 179 -19 179H19Q40 179 37 165L5 102Z',paper,9);
    },1,sin(t*3+x)*.034);
    box(0,0,1280,26,sea); box(0,27,1280,6,teal);
    // Outside the tunnel the glass holds an ordinary reflection.
    fade(.38*(1-tunnel),()=>group(628,241,()=>a.face('resident',t,true),-.82,-.13,.82));
    mask(274,65,638,351,32,()=>{
      const close=ramp(t,3.87,4.92),find=ramp(t,4.51,4.60);
      const scale=.291+.066*close;
      // Her temple is mirrored here, but not in the locked ward.
      fade(tunnel,()=>group(611-26*close,233-29*close,()=>{
        a.visitor(19*(1-find),6*(1-find),ramp(t,4.37,4.61));
      },-scale,-.042,scale));
      for(let i=0;i<2;i++)line(370+i*228,434,586+i*228,48,'#d0f8ea12',i?63:21);
      fade(tunnel*.32,()=>group(745-1370*(t-4.71),0,()=>{
        p('M-127 440L110 47H121L-108 440Z','#ddfdf529');
        p('M-102 440L126 47H173L-58 440Z','#96dbcd32');
      }));
      fade(.81*ramp(t,4.18,5.13),()=>group(591,367,()=>a.glassMark(t-4.2),.83));
    });
    line(1205,0,1205,618,ink,19); line(1202,0,1202,610,paper,6);
    group(340,305+sin(t*2)*3,()=>{
      p('M-214 355L-196 141Q-178 64 -49 58L49 58Q155 63 175 176L211 342Z',warm);
      p('M-165 358L-177 157Q-172 92 -55 77L57 78Q131 91 134 189L145 364Z',gold);
      box(-67,8,100,95,skin,19);
      p('M-68 39L32 58V86L-67 70Z',blush);
      p('M-112 80L-68 52L-16 104L-68 153ZM-16 104L40 48L84 81L44 144Z',paper);
      line(-16,108,2,350,warm,6);
      for(const y of [157,212,267])dot(-14+(y-157)*.08,y,6,ink);
      line(-145,101,22,362,ink,32); line(-146,102,21,364,blue,19);
      group(-107,161,()=>box(-20,-14,40,28,gold,5,5),1,-.56);
      swift(84,163,.64,ink);
      // Finish pointing at the phone before the window goes black.
      const lower=ramp(t,2.6,3.53);
      group(190-25*lower,204+303*lower+6*sin(t*2),()=>{
        p('M-4 79L11 -29Q3 -57 19 -80L71 -126Q87 -142 99 -129Q107 -117 90 -103L64 -76L97 -71Q117 -67 105 -36L88 -6Q73 10 52 13L51 98Z',skin);
        p('M54 -76L85 -76Q113 -76 107 -55Q104 -44 82 -50L67 -51Q87 -43 88 -27Q86 -12 65 -20L42 -35',blush,4);
        p('M-39 -2L75 20L52 149H-57Z',gold);
        line(-33,14,72,34,warm,5);
      },1,-.08+.05*sin(t*2)+.36*lower);
      group(-4,-42+4*sin(t*2),()=>a.face('resident',t),1.27,.08+.07*sin(t*2));
    });
    fade(.18*tunnel,()=>box(0,0,1280,620,'#091521'));
    handset(t);
    enamel(36,42,461,95,sea);
    center('手机请随身保管',267,91,43,paper,1.5,'Hei',4);
    group(195,532,()=>{
      box(-159,-29,318,58,paper,29);
      dot(-118,0,18,sea); check(-118,0,11,paper,ramp(t,1.7,2.15));
      center('任务  ·  离线可查',30,0,25,ink,1);
    },ramp(t,1.38,1.84));
  }
  function caseBox(x,y,s) {
    group(x,y,()=>{
      box(-69,-202,138,62,ink,17,19); box(-38,-212,76,18,blue,7);
      box(-150,-180,300,180,ink,15);
      box(-144,-174,287,164,'#cd572b',12);
      box(-144,-175,287,51,warm,10);
      box(-147,-128,295,13,ink);
      box(-144,-104,287,12,'#ff9247');
      for(const i of [-92,92]){
        box(i-15,-145,30,57,ink,4);
        box(i-10,-139,20,42,'#e8ce87',4);
        line(i-5,-104,i+5,-104,mid,3);
        box(i-24,-55,48,48,'#a2422a',8);
      }
      box(-58,-82,116,51,paper,4); num('B-07',0,-56,39,ink,2);
      for(const i of [-125,125])rivet(i,-155,5);
    },s);
  }
  function luggage(u) {
    const t=u*5.6;
    const dolly=ramp(t,.62,2.89)*993;
    const belt=lerp(527,2246,ramp(t,.19,3.59));
    const closed=ramp(t,3.27,3.93);
    group(-dolly,0,()=>{
      box(0,0,2360,641,'#a6cdbe');
      for(let i=0;i<31;i++)line(i*80,0,i*80,584,'#88b7a8',2);
      for(let j=1;j<8;j++)line(0,j*80,2370,j*80,'#88b7a8',2);
      box(0,0,1250,262,gradient(0,262,sea,mid));
      box(0,192,1300,64,teal,11); box(0,240,1300,12,mid);
      for(let i=0;i<4;i++){
        box(i*299-85,-98,292,281,mint,23);
        box(i*299-85,160,292,27,'#74bca6',11);
        box(i*299-85,264,297,82,'#1d47474a');
      }
      p('M948 -10H1017L1000 191L1047 457H975L933 192Z',blue);
      mask(0,264,954,194,0,()=>dots(0,269,949,196,'#27625d35',8,1.3));
      enamel(153,33,435,107,sea); center('座位下的行李',371,87,42,paper,1.8,'Hei',5);
      // Facility bay: floor line follows the wheels of the box.
      box(1150,-30,10,524,mid); box(1162,-20,17,524,pale);
      enamel(1228,50,340,111,blue); arrow(1504,103,1.05,gold);
      center('设备仓',1370,104,48,pale,2);
      for(let i=0;i<3;i++) {
        box(1237+i*117,207,104,152,'#e4e4c9',8); box(1246+i*117,216,86,110,paper,5);
        const x=1289+i*117;
        if(!i) {box(x-31,254,62,48,red,9);box(x-12,242,24,16,red,4,6);line(x-13,278,x+13,278,paper,8);line(x,265,x,291,paper,8);}
        if(i===1)for(const dx of [-13,13]){ box(x+dx-10,246,21,59,ink,4);box(x+dx-10,246,21,16,warm);box(x+dx-5,242,11,5,ink); }
        if(i===2)group(x,270,()=>{line(0,-14,0,26,blue,21);box(-20,-24,40,17,ink,3);for(let y=0;y<24;y+=6)line(-11,y+2,11,y-2,pale,2);},1,.63);
        center(['急救','电池','零件'][i],x,342,20,blue,.9);
      }
      box(0,451,2275,163,gradient(450,590,mid,blue));
      box(0,466,1862,84,ink);
      for(let j=0;j<27;j++){
        const x=22+j*65;
        dot(x,507,29,mid); dot(x,507,22,blue);
        group(x,507,()=>{box(-6,-21,12,42,mint,4);dot(0,0,7,ink);},1,belt/47);
      }
      for(let j=0;j<40;j++)arrow(71*j,582,.55,'#78ad97');
      box(1630,-40,600,640,blue,34);
      box(1660,134,449,343,night,21);
      box(1689,179,388,258,gradient(180,437,'#0a222c','#315659'),11);
      box(1592,434,445,27,ink,9);
      box(1613,101,522,37,teal,6);
      box(1677,7,357,82,'#d1dec4',7);
      num('B-07',1855,49,61,ink,3);
      lamp(2174,60,17,closed>.82);
      mask(0,129,2104,374,0,()=>{
        caseBox(belt,454,1);
        group(belt-355,451,()=>{
          box(-111,-145,222,145,mid,10); box(-111,-145,222,133,paper,9);
          box(-118,-146,236,29,blue,6); box(-16,-146,32,134,'#9abfaf');
          box(-37,-97,74,54,paper); mark(0,-69,.7,sea);
        });
        box(1643,146,462,312,'#0a31372f');
        group(0,-345*(1-closed),()=>{
          box(1657,130,448,342,sea,12);
          for(let j=0;j<7;j++)box(1669,137+j*46,422,39,mid,4);
          box(1715,201,329,132,ink,15);
          box(1725,211,309,112,'#163942',9);
          num('B-07',1831,270,70,paper,2);
          mark(1968,269,.96,gold);
          box(1646,448,471,34,warm,4);
        });
      });
      for(let j=0;j<3;j++) {
        box(2131,129+j*86,73,63,ink,12);
        lamp(2168,160+j*86,11,t>2.3+j*.46);
      }
      group(2160,429,()=>{
        box(-49,-50,100,100,night,12); dot(0,0,32,teal);
        group(0,0,()=>box(-9,-36,18,72,gold,8),1,ramp(t,3.98,4.3)*pi/2);
      });
      box(1651,512,549,61,night,8);
      const count=ramp(t,4.22,4.64);
      // A hand tests the shutter from inside, with one last small tug.
      const grip=bump(t,3.75,4.18,4.65,5.08);
      if(grip>0)mask(1695,476,375,68,0,()=>{
        box(1700,476,355,13*grip,night,6);
        group(1852,478-64*(1-grip),()=>a.hook(sin(12*t)),1.71,.015,1.09);
      });
      type('入库',1690,543,25,mint);
      center('物品    02',1876,542,26,paper,1);
      center('人员    0'+(count>.5?'1':'0'),2087,542,26,paper,1);
      fade(ramp(t,3.2,3.71),()=>{
        box(1054,393,533,76,paper,3);
        type('工具箱和物资统一寄存',1081,430,36,ink,{bold:1.35,space:3});
        arrow(1535,430,.85,sea);
      });
    });
  }
  return [title,mobile,luggage];
};
