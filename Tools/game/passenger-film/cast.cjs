'use strict';
const {ink,blue,mid,sea,teal,mint,paper,pale,gold,warm,red,skin,blush,night,
  pi,sin,cos,bump}=require('./press.cjs');

// A common silhouette for the passenger, her reflection, the clerk and the doctor.
// The reflection is drawn independently: it is listening, even as she reads.
module.exports = function cast(a) {
  const {group,box,oval,dot,line,gradient,p,mark,swift,rivet}=a;
  function face(role,t,glass=false) {
    const doctor=role==='doctor', desk=role==='desk';
    const blink=(glass?0:bump(t%3.68,1.08,1.15,1.22,1.33));
    const faceColor=glass?'#92bbb2':skin;
    const rose=glass?mid:blush;
    if(!doctor) {
      p('M-90 49Q-108 -24 -91 -80Q-62 -158 18 -135Q86 -143 97 -70Q103 0 117 38Q89 61 52 49L36 22L35 56L-57 64Z',ink);
      p('M-97 35Q-116 32 -125 18Q-107 24 -103 -28L-85 -2L-64 33Z',ink);
      if(desk){dot(-81,-92,48,night);dot(-79,-106,29,blue);}
    }
    oval(-66,-12,23,26,faceColor);
    p('M-80 -14Q-77 -27 -62 -11L-70 -4',rose,4);
    if(desk)dot(-76,11,6,paper);
    p('M-60 -56Q-47 -120 12 -121Q75 -116 78 -41L91 -13Q94 -4 76 -2L72 28Q67 63 25 69Q-27 69 -54 31Q-72 -1 -60 -56Z',faceColor);
    p('M-57 -8Q-49 39 21 57Q49 63 67 44Q51 76 4 67Q-44 57 -57 20Z',rose);
    if(doctor){
      p('M-75 -21Q-112 -95 -73 -124Q-34 -161 28 -136Q65 -131 84 -105Q89 -84 66 -78L45 -99Q31 -76 -45 -78L-52 -26L-64 -37Z',ink);
      p('M-84 -97Q-55 -152 43 -123Q-19 -122 -45 -99Z',blue);
      p('M-84 -85L-56 -68L-61 -41L-72 -46Z','#7fa3a1');
    } else {
      p('M-75 -45Q-89 -116 -12 -130Q65 -147 86 -64Q52 -65 10 -94Q10 -83 36 -68Q6 -64 -15 -87Q-33 -56 -54 -50L-54 -17Q-65 -21 -68 -38Z',ink);
      p('M-92 -45Q-90 -123 -17 -126Q-69 -109 -74 -44Z',blue);
      p('M15 -118Q61 -118 75 -87Q49 -103 15 -106Z',blue);
      if(!desk){line(-78,-58,-53,-82,gold,6);line(-84,-70,-60,-93,warm,5);}
    }
    for(const x of [-10,53]){
      group(x,-24,()=>{
        p('M-11 -20Q-4 -25 9 -21',ink,4.2);
        const gaze=glass?-3.5:doctor?-1.1:3.4;
        oval(gaze,0,5.7,10-9*blink,ink);
        if(blink<.5&&!glass)dot(gaze+1,-4,1.8,paper);
        if(blink>.5)line(-6,0,9,-1,ink,3);
        if(doctor)dot(1,-1,27,blue,4);
      });
    }
    if(doctor){line(-78,-32,-36,-29,blue,4);line(18,-26,27,-26,blue,4);}
    else oval(-26,3,13,6,rose);
    p('M25 -20L32 -4L24 -2',rose,3);
    if(glass)p('M11 21L39 20',ink,3.5);
    else p('M10 17Q24 30 40 14',doctor?blue:'#a6412b',4);
    if(desk) {
      p('M-114 -105L-115 -158L77 -161L65 -111Z',mid);
      p('M-120 -154Q-76 -197 34 -181L95 -152Q116 -128 44 -128L-81 -117Z',sea);
      p('M-93 -110Q-11 -139 68 -123L121 -103Q115 -79 44 -89L-58 -94Z',blue);
      p('M-83 -109Q-19 -136 67 -120',gold,6);
      mark(-5,-148,.53,paper);
    }
  }
  function staff(role,t) {
    const doc=role==='doctor';
    const coat=doc?pale:sea;
    p('M-201 342L-184 159Q-174 93 -48 76H41Q164 85 176 161L187 355Z',doc?'#d6e8d9':mid);
    p('M-139 350L-143 143Q-128 103 -32 79H57L116 111L143 344Z',coat);
    box(-45,24,77,86,skin,13);p('M-45 51L29 63L32 79L-45 87Z',blush);
    p('M-58 77L0 119L31 77L96 97L8 250L-98 95Z',doc?mint:paper);
    p('M-20 110L20 110L8 131L24 217L5 241L-16 217L-7 130Z',doc?sea:ink);
    if(doc) {
      p('M-57 74L6 219L-98 133L-68 126L-95 108ZM32 73L98 108L66 125L92 139L6 219Z','#a8c9be');
      p('M-47 76Q-125 83 -96 199Q-68 282 -10 190Q19 124 -49 77M40 75Q129 89 92 201',ink,7);
      dot(92,205,21,blue); dot(92,205,14,mint); dot(92,205,8,paper);
    }else{
      p('M-49 71L3 189L-95 124L-70 111L-93 89ZM34 73L83 95L59 109L89 127L3 189Z',teal);
      swift(85,170,.64,gold);
      for(const y of [209,254,299])dot(3,y,5,gold);
      for(const x of [-135,123])group(x,109,()=>{box(-34,-9,65,18,ink,4);rivet(14,0,5,gold);box(-24,-9,4,18,gold);},1,x*.0016);
    }
    line(6,212,6,336,doc?'#b5d3c7':mid,3);
    group(0,-4+sin(t*2)*3,()=>face(role,t),1.08,Math.sin(t*2.64)*.05+.035);
  }
  return {face,staff};
};
