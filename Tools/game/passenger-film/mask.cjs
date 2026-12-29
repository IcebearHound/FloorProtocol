'use strict';
// Night exposure of the passenger on the leaflet, built from moving ink
// shapes. The forehead, sockets, nose, lips and chin lie at different depths.
const {sin,cos,lerp,ramp,bump}=require('./press.cjs');
const voidInk='#01070e',ink='#04111a',sea='#0b252e',blue='#173b40';
const shade='#305b59',jade='#5c8073',pearl='#87a38e',bone='#afc0a2',wax='#fff5cf';
const amber='#df9437';

module.exports=function mask(a,project){
  const {p,clip,fade}=a;
  return function head(pose,time){
    const [cx,cy,cz,yaw,pitch,roll]=pose;
    const {k,h}=time;
    if(k<-39)return;
    const scale=775/cz;
    const sy=sin(yaw),cyaw=cos(yaw),sp=sin(pitch),cp=cos(pitch),sr=sin(roll),cr=cos(roll);
    // Turn about the ear plane. A foreground nose leads; the open chin
    // swings back, rather than stretching the lower half of the picture.
    function map(x,y,z){
      const X=cyaw*x-sy*(z-48),D=sy*x+cyaw*(z-48);
      const Y=cp*y-sp*D;
      return project([cx+cr*X-sr*Y,cy+sr*X+cr*Y,cz+sp*y+cp*D+48]);
    }
    const whisper=.12*bump(k,-35,-31,-29,-27)+.18*bump(k,-26,-24,-22,-19);
    const jaw=whisper+.059*bump(k,-12,-7,-5,2)+.12*ramp(k,0,4)
      +.88*ramp(k,4,10)-.58*bump(h,2,6,6,10);
    const back=29*jaw*jaw,fall=95*jaw,open=ramp(k,0,8);
    const backSwing=bump(k,0,7,11,18),spill=ramp(h,0,7);
    const air=backSwing*1.1-spill*.47;
    const sheer=54*backSwing-29*spill+12*bump(k,-18,-15,-12,-5);
    const chin=99+fall;
    const depth=(x,y)=>.0044*x*x+Math.max(0,-y-48)*.23
      +Math.max(0,y-69)*.13+back*ramp(y,53,chin)-5;
    // Curves are authored in face space. Every control point, including
    // those of the eyelids and the ink hanging over them, is projected.
    function brush(lift=0,mirror=1) {
      function pt(x,y){
        const z=typeof lift==='function'?lift(x,y):depth(x,y)+lift;
        return map(x*mirror,y,z);
      }
      function path(segments,close=true){
        let d='';
        for(const seg of segments){
          d+=!d?'M':seg.length===2?'L':seg.length===4?'Q':'C';
          for(let j=0;j<seg.length;j+=2)d+=pt(seg[j],seg[j+1]).join(' ')+' ';
        }
        return d+(close?'Z':'');
      }
      function fill(col,...points){p(path(points),col);}
      function line(col,w,...points){p(path(points,false),col,w*scale);}
      function oval(col,x,y,w,r){
        const u=.552*w,v=.552*r;
        fill(col,[x-w,y],[x-w,y-v,x-u,y-r,x,y-r],[x+u,y-r,x+w,y-v,x+w,y],
          [x+w,y+v,x+u,y+r,x,y+r],[x-u,y+r,x-w,y+v,x-w,y]);
      }
      return {fill,line,oval,path};
    }
    const {fill,line,oval,path}=brush();
    // Hair is anchored at the scalp. Its tips stay behind when the
    // shoulders launch, then come past the cheeks when the head stops.
    const cap=brush((x,y)=>54+Math.max(y,0)*(.11+.84*air));
    const fan=87*backSwing+13*spill;
    cap.fill(voidInk,[-91,89],[-122,31,-159,-93,-61,-132],
      [-8,-165,88,-143,108,-78],[130,-18,99,36,101,96],
      [72,112,9,124,-37,104],[-87,102]);
    for(const s of [-1,1]) {
      for(let j=0;j<18;j++){
        const x=s*(36+j*4.1),w=s*(21+8*sin(j*7)),swing=sin(j*3.3+.27*k)*17;
        const end=x+s*(19+fan*(.57+.11*j))+swing+sheer;
        const y=166+73*sin(j*2.37)+41*spill+41*backSwing;
        cap.fill(j%4?voidInk:sea,[x,-68],[x+w,15,end-w+swing,y-94,end,y],
          [end-w-w,107,x-w,15,x-2*w,-28]);
        cap.line(j%3?ink:blue,j%5?.81:1.6,[x,-21],[x+w,88,end-w+swing,y-64,end+s*6,y+12]);
      }
    }
    const contour=path([[-86,-36],[-88,-112,-47,-123,2,-123],[54,-124,84,-81,81,-33],
      [82,6,74,30,62,49],[52+8*jaw,59+fall*.39,37,chin-11,14,chin-1],
      [6,chin+2,-12,chin,-25,chin-5],[-49,chin-17,-56,66+fall*.61,-62,47],
      [-78,23,-84,1,-86,-36]]);
    p(contour,ink,4.6*scale);
    p(contour,shade);
    clip(contour,()=>{
      fill(pearl,[-87,-73],[-18,-113,37,-99],[48,-32],[18,20],[27,60],
        [3,chin-31],[-38,chin-10],[-82,27]);
      fill(bone,[-70,-45],[-41,-88,-3,-76],[11,-48],[-29,-38],[-47,-27],[-69,-25]);
      fill(jade,[6,-104],[67,-62],[68,23],[41,54],[53,16],[28,23],[20,-16],[3,-30]);
      fill(blue,[37,-98],[95,-52],[92,65],[23,chin+21],[23,chin-40],
        [40,62+fall*.61],[47,28],[36,38],[54,3],[29,-21]);
      fill(sea,[65,-31],[91,-41],[73,49],[51,chin],[33,chin-23],[49,57+fall*.38],[53,26]);
      fill(shade,[-86,-32],[-68,3],[-45,25],[-68,23],[-42,47+fall*.18],
        [-37,66+fall*.31],[-18,chin-9],[-5,chin+2],[-62,chin+11],[-91,49]);
      fill(blue,[-83,18],[-57,37],[-41,62+fall*.42],[-36,chin-21],[-18,chin-3],[-60,chin+8]);
      fill(jade,[-9,chin-29],[24,chin-27],[17,chin-11],[-2,chin-6],[-26,chin-15]);
      fill(shade,[-6,-28],[36,-39],[29,-4],[19,9],[11,19],[12,28],[3,33],[-5,17],[0,7]);
      for(const s of [-1,1]) socket(s);
      // Short, hard shapes like the nose and cheek on the day-shift print.
      const nose=brush((x,y)=>-4-.65*Math.min(33,Math.max(0,y+6))+.61*Math.abs(x));
      nose.fill(jade,[-7,-9],[-3,3],[-14,24],[-6,30],[4,31],[11,18],[8,0]);
      nose.fill(bone,[-6,-2],[-3,10],[-10,23],[-15,25],[-12,20]);
      nose.fill(blue,[4,-11],[17,-17],[9,0],[12,18],[19,27],[5,33],[-5,32],[-14,27],
        [1,25],[5,21]);
      nose.fill(ink,[-17,27],[-13,23,-7,29],[-4,31],[-11,30]);
      nose.fill(ink,[4,31],[9,24,16,28],[14,30]);
      fill(shade,[-14,31],[-34,43,-32,56],[-30,47,-14,31]);
      fill(bone,[-62,12],[-37,22],[-45,27],[-58,22]);
      fill(jade,[-65,23],[-43,28],[-32,36],[-51,33]);
      fill(blue,[-48,32],[-37,45],[-34,63+fall*.49],[-42,51+fall*.23]);
      line(blue,1,[-23,34],[-38,43,-37,57+fall*.17]);
      line(ink,.7,[-15,33],[-25,38,-28,44]);
      line(shade,1.1,[-8,35],[-2,38,1,36]);
      // Very fine breaks in the printed inks run out from the eye, almost
      // too fine to see until that cheek is inches from the viewer.
      line('#133037bd',.53,[-47,-15],[-49,-37],[-56,-43],[-54,-49],[-63,-57]);
      line('#193e4166',.48,[-50,-35],[-44,-40],[-43,-49],[-36,-54],[-35,-61]);
      line('#183d409e',.64,[-15,-14],[-15,-27],[-24,-34],[-22,-44]);
      line('#173334ba',.45,[-36,13],[-36,26],[-42,31],[-38,41],[-39,53+fall*.14]);
      mouth();
      // Light reaches her in a narrow stripe. At first the only things
      // readable under the fringe are the pins and the slits of the eyes.
      fade(.56*(1-ramp(k,-15,-7))+.33*(1-open),()=>p(contour,'#020b13'));
      fill('#01081073',[3,-121],[46,51],[25,chin],[83,chin],[119,-114]);
      // She looks up through the shadow of the bunk before her chin clears
      // it. The bare eye catches the light a beat before the rest of her.
      const rim=10+open*177;
      fade(.81*(1-open),()=>fill('#03121b',[-90,rim+29],[-24,rim],[58,rim-4],[114,rim-13],
        [123,chin+12],[-112,chin+12]));
      fade(bump(k,-9,-6,-1,4),()=>oval(wax,-36,-1.4,2.21,2.36));
    });

    function socket(s){
      const q=brush(0,s),near=s<0;
      const lift=ramp(k,-12+(near?0:4),-9+(near?0:4));
      const wide=bump(k,2,8,12,18)+.71*ramp(h,6,10);
      const lid=lift*(.35+.58*wide-.08*bump(k,-4,-1,0,3))*(near?1:.73);
      const find=ramp(k,-8+(near?0:1),-6+(near?0:1));
      const y=near?0:-1.8;
      q.fill(blue,[4,-18],[14,-25,42,-37,79,-36],[74,-2],[58,18,37,32],[16,18]);
      q.fill(ink,[7,-6],[14,-21,55,-31,77,-17],[69,11,46,19],[19,17,13,8]);
      q.fill(voidInk,[10,-7],[18,-14,48,-28,70,-16],[63,13,44,16],[19,15,9,5]);
      q.fill(sea,[23,11],[42,22,68,2],[51,27,30,28]);
      q.line(blue,1.21,[20,20],[38,33,58,16]);
      q.fill(ink,[11,-21],[26,-26,52,-36,76,-30],[49,-33,36,-23,11,-16]);
      q.line(shade,1.2,[12,-24],[26,-31,50,-34]);
      // A pale sliver surfaces in each socket, asymmetrically. The gaze
      // finds the viewer before the shoulders move. On contact the last
      // of the light is sucked out of the sclera, leaving its reflection.
      const top=y-10.7*lid,base=y+13.4*lid;
      const rim=q.path([[17,y+2],[32,top+2,49,top-6,58,y-4],[50,base-1,31,base+2,17,y+2]]);
      if(lid>.02){
        const x=36+lerp(11,0,find)+s*7*yaw,py=y-6*(1-find)-1.1+1.4*cos(h*.51)*open;
        const iris=5.3-2.57*ramp(k,1,7)+9.34*ramp(h,0,5);
        p(rim,near?'#c6d2b2':'#869e98');
        clip(rim,()=>{
          q.oval(jade,x,py,iris+3.4,iris+3.8);
          q.oval(blue,x,py,iris+1.4,iris+1.8);
          q.oval('#6a8879',x,py+.35,iris+.87,iris+.91);
          q.oval(voidInk,x,py,iris,iris);
          q.line('#41605eae',.48,[18,y+1],[24,y],[25,y-1],[27,y]);
          q.line('#41605e94',.41,[58,y-3],[50,y],[46,y+4],[44,y+4]);
          q.fill('#05181c68',[11,y],[24,top-7,58,top-11,68,y-7],[57,y-2],[46,top+6,31,top+4,16,y+2]);
          fade(ramp(h,3,7),()=>p(rim,voidInk));
          q.oval(wax,x+.99*s,py-1,.86+.61*spill,1.37+.87*spill);
        });
      }
      q.line(voidInk,1.61,[16,y+3],[31,top+2,49,top-6,60,y-5]);
      q.line(near?shade:blue,.77,[23,y+5],[44,base+6,57,y-.4]);
      q.fill(ink,[14,3],[22,10,46,19,62,4],[46,30,23,19,14,3]);
      q.line(ink,1.45,[14,13],[25,22,39,21]);
      q.fill(ink,[28,12],[32,15,24,24,28,35+open*8],[24,27,26,22,24,11]);
      q.line('#162f39',.9,[42,12],[41,21,50,19,43,38]);
      q.line(blue,.61,[47,18],[51,26],[54,28],[53,35]);
      q.fill(ink,[54,8],[62,6],[52,17,51,22,51,29],[49,19]);
    }
    function mouth(){
      const gape=jaw,twist=-3+10*sin(k*.34)*gape;
      const lip=brush((x,y)=>depth(x,y)-3);
      const top=56-14*gape;
      const end=58+fall+6*gape,x=21+18*gape;
      const corner=57+9*gape;
      const opening=lip.path([[-x,corner+1],[-x+3,top+2,-14,top-4,-3,top-1],
        [9,top-4,x-4,top+2,x,corner-4],[x-1,64+fall*.56,twist+26,end,twist,end],
        [twist-25,end,-x+1,61+fall*.61,-x,corner+1]]);
      lip.fill(blue,[-x-5,corner+3],[-x+1,top-6,-10,top-8,-2,top-5],
        [13,top-9,x-1,top-6,x+5,corner],[x-2,end+4,twist+11,end+15,twist,end+12],
        [twist-22,end+9,-x+1,63+fall*.62,-x-5,corner+3]);
      lip.fill(ink,[-x-1,corner],[-x+10,top-10,-9,top-4,-2,top-3],
        [15,top-9,x,top+2,x+2,corner],[x-8,67+fall*.76,twist+22,end+6,twist,end+7],
        [twist-19,end+6,-x-3,62+fall*.43,-x-1,corner]);
      p(opening,voidInk);
      if(gape>.15)clip(opening,()=>{
        lip.fill('#15141a',[-39,top+2],[-13,top+9,36,top+1],[41,top+29],
          [27,top+16,24,top+15,18,top+30],[16,top+14,-26,top+5,-33,top+32]);
        lip.fill('#15141a',[twist-31,end+7],[twist-21,end-20,twist+5,end-31,twist+29,end+6]);
        lip.fill('#291d20',[twist-29,end-8],[twist-7,end-19,twist+15,end-16,twist+23,end-5],[twist+1,end+4]);
        // Glimpses of worn enamel. The upper row stays fixed in the
        // skull as her chin twists to one side and drops away.
        const teeth=[[-30,4,14],[-26,6,9],[-19,7,7],[-11,10,6.5],
          [.2,9,5],[10,6,7],[17,6,6],[24,5,12],[29,3,10]];
        for(const [u,w,v] of teeth){
          const y=top+v-.97*gape;
          lip.fill(u<0?'#655d49':'#443d32',[u,top-4],[u+w+.5,top-4],
            [u+w,y-1.4],[u+w-1,y+.6,u+1,y],[u,y-1]);
          lip.fill('#18131b71',[u,top-2],[u+w,top],[u+w,y-.25],[u+w*.56,y-4],[u,y-2]);
        }
        lip.fill('#a59365',[-18,top+1],[-14,top+6],[-18,top+5]);
        lip.fill('#afa67e',[-10,top+1],[-4,top+4],[-9,top+5]);
        for(let j=-3;j<=3;j++) {
          const u=twist+j*6, y=end-6-3.6*Math.abs(j);
          lip.fill('#403839',[u-2.6,end+1],[u-2.8,y],[u+1.3,y-1,u+2.1,y+1],[u+3.1,end+3]);
        }
        if(gape>.47)for(let j=0;j<3;j++){
          const x0=[-24,16,26][j];
          lip.line('#c1cca44d',.54,[x0,top+5],[x0+5*sin(k*.48+j),top+31,x0*.69+twist,end]);
        }
      });
      lip.line(ink,1.65,[-x-6,corner+8],[-x-4,corner,-x,corner-3]);
      lip.line(shade,1.5,[twist-10,end+5],[twist-6,end+8,twist+3,end+6]);
    }

    // The two hair slides are the only warm highlights as she comes forward.
    // Long locks uncover the eyes on the lift, then whip back into frame.
    const fringe=brush((x,y)=>-16+.003*x*x+Math.max(0,y+37)*(.087+.43*backSwing));
    const veil=1-.68*ramp(k,-16,-8)-.32*ramp(k,0,4),spread=36*backSwing+4*spill;
    fringe.fill(ink,[-115,77],[-127,-79,-94,-129,-5,-132],
      [74,-142,112,-62,99,36],[74,7],[63,-32],[23,-41,17,-69],
      [13,-51,30,-34],[-6,-46,-14,-68],[-29,-42,-65,-35],[-81,-20]);
    fringe.fill(blue,[-101,-43],[-86,-116,-25,-120],[-65,-94,-69,-74],
      [-48,-97,-22,-103],[-63,-73,-75,-45]);
    fringe.fill(sea,[2,-116],[58,-129,88,-60],[56,-93,43,-83],[49,-76],[26,-86,2,-116]);
    for(const s of [-1,1])for(let j=0;j<9;j++){
      const f=j/8,root=s*(9+64*f);
      const sway=4*sin(k*.29+3.4*j)+air*16*sin(j*14);
      const tip=s*(61+54*f+spread-veil*(67-6*f))+sway+sheer*.49;
      const knee=s*(58+36*f-veil*(56-11*f)+spread*.47)+sway*.41;
      const y=42+f*135+19*sin(j*4.2)+18*spill;
      const thick=s*(4+11*f+9*veil);
      fringe.fill(j%4===1?ink:voidInk,[root,-92+6*f],
        [root+17*s,-50,knee+thick,-16,tip,y],
        [knee-thick,y*.47,knee-thick,-61,root-4*s,-70]);
      if(j%3===0)fringe.line('#325355a9',.89,[root,-72],[root+8*s,-67,knee,2,tip+2*s,y-14]);
    }
    for(let j=0;j<6;j++){
      const x=13*sin(j*32),v=7*sin(k*.36+j*4)+sheer;
      fringe.line(j%2?ink:voidInk,j===1?2.13:.94,[x,-105],
        [x-16,-53,x+26+v*.42,2,(j%2?-1:1)*(32+6*j)+v,42+j*16]);
    }
    const swing=10*cos(k*.21)+sheer*.72;
    fringe.fill(voidInk,[29,-80],[47,-6,12+sheer*.41,27,38+swing,114],
      [26+swing,58,63+sheer*.46,-13,53,-71]);
    fringe.line(ink,1.25,[31,-72],[39,-9,6+sheer*.52,16,29+swing,136]);
    fringe.line('#264948bb',.81,[45,-70],[60,-22,24+sheer*.45,27,37+swing,85]);
    for(let i=0;i<2;i++){
      const x=-88+i*6,y=-58+i*10;
      fringe.line(voidInk,7,[x,y],[x+24,y-23]);
      fringe.line(i?'#dda643':amber,4.4,[x,y],[x+24,y-23]);
      fringe.line(wax,1.2,[x+2,y-3],[x+10,y-11]);
    }
  };
};
