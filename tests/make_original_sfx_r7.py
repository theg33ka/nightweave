"""Nightweave owner revision: soft physical fantasy SFX, no music.
Original stdlib DSP using damped non-musical material modes, one soft contact
or pressure sweep, transients without granular cracking/snow texture.
"""
from pathlib import Path
import math,random,wave,array,hashlib,json
out=Path(__file__).resolve().parents[1]/'assets/audio/r7';out.mkdir(parents=True,exist_ok=True)
SR=32000
# duration, rms target (dBFS), peak linear ceiling, sound material
spec={
 'brace':(.20,-26,.34,'iron'), 'shard':(.22,-27,.33,'ice'), 'rift':(.30,-25,.32,'vacuum'),
 'surf':(.27,-27,.31,'water'), 'thorn':(.20,-28,.30,'vine'), 'veil':(.23,-28,.29,'cloth'),
 'signal':(.21,-28,.29,'arc'), 'comet':(.25,-26,.33,'stone'),
 'cast':(.32,-25,.34,'veilbig'), 'cast_ward':(.38,-23,.36,'ironbig'),
 'cast_frost':(.39,-24,.36,'icebig'), 'cast_gravity':(.72,-23,.36,'vacuumlong'),
 'cast_tide':(.46,-25,.34,'waterbig'), 'cast_thorn':(.37,-25,.33,'vinebig'),
 'cast_veil':(.42,-26,.33,'veilbig'), 'cast_radio':(.39,-25,.33,'arcbig'), 'cast_comet':(.42,-24,.35,'stonebig'),
 'creature':(.16,-30,.27,'body'), 'creature_guardian':(.23,-28,.31,'guardian'), 'creature_wisp':(.18,-32,.25,'wing'),
 'crumble':(.18,-31,.25,'collapse'), 'hurt':(.27,-24,.34,'hurt'), 'down':(.50,-22,.36,'down'),
 'revive':(.44,-25,.33,'reveal'), 'shard_xp':(.12,-35,.22,'bead'), 'level':(.36,-26,.32,'reveal'),
 'elite':(.48,-23,.36,'growl'), 'danger':(.31,-22,.36,'warning'), 'sickle':(.34,-23,.36,'sickle'),
 'step':(.085,-37,.18,'sole'),'step_iron':(.145,-33.5,.19,'foot_iron'),
 'step_softsole':(.095,-34.5,.18,'sole'),'step_heavyboot':(.13,-33.,.20,'heavysole'),
 'step_tideheel':(.095,-34.,.19,'tideheel'),'step_heel':(.09,-33.5,.19,'heel'),
 'step_robe':(.10,-35.,.17,'robe'),'step_lightboot':(.10,-34.5,.18,'lightboot'),'step_steadyboot':(.12,-34.,.19,'steadyboot'),
 'reload':(.14,-33,.23,'clack'),'ui':(.09,-33,.22,'key'),'ui_hover':(.055,-40,.15,'hover'),'ui_open':(.14,-34,.21,'open'),'ui_close':(.13,-34,.21,'close'),
 'evolve':(.44,-25,.33,'bloom'),'milestone':(.40,-27,.31,'marker'),'countdown':(.12,-29,.25,'tick'),'go':(.22,-27,.30,'go')
}
def coef(f):return 1-math.exp(-math.tau*f/SR)
def db(x):return round(20*math.log10(max(x,1e-12)),3)
def synth(key,seed):
 dur,target,limit,sty=spec[key];rng=random.Random(seed);n=round(dur*SR);y=[0.0]*n
 def mode(at,tlen,amp,f,dec,glide=0.,rise=.003,mod=0.):
  start=round(at*SR);count=min(n-start,round(tlen*SR));phase=0.;f*=rng.uniform(.965,1.035)
  for i in range(count):
   t=i/SR;x=i/max(1,count-1)
   phase+=math.tau*max(30.,f+glide*math.exp(-t/.036))/SR
   # Feel a material struck, flexing or swelling: never a scale/note sequence.
   a=min(1.,t/rise)*math.exp(-t/dec)*min(1.,(1.-x)*10.)
   if mod:a*=.82+.18*math.sin(math.tau*mod*x+.8)
   y[start+i]+=amp*math.sin(phase)*a
 def air(at,tlen,amp,lo,hi,shape='soft',mod=0.):
  start=round(at*SR);count=min(n-start,round(tlen*SR));a=b=0.;aa=coef(hi);bb=coef(lo)
  for i in range(count):
   z=rng.uniform(-1,1);a+=aa*(z-a);b+=bb*(z-b);x=i/max(1,count-1)
   if shape=='tap':e=min(1.,x/.13)*math.exp(-4.3*x)*min(1.,(1-x)*7.)
   elif shape=='pull':e=x**1.25*(1.-x)**.50*2.7
   else:e=math.sin(math.pi*x)**1.5
   if mod:e*=.82+.18*math.sin(math.tau*mod*x+.43)
   y[start+i]+=amp*(a-b)*e
 def body(at,tlen,power,base=90):
  mode(at,tlen,.82*power,base,.043,38,.006);mode(at,tlen,.28*power,base*1.77,.028,-15,.004)
  air(at,min(.075,tlen),.25*power,45,520,'tap')
 def metal(at,tlen,power):
  for f,a,dec in ((431,.32,.045),(731,.17,.036),(1261,.11,.025)):
   mode(at,tlen,a*power,f,dec,25,.0025)
  air(at,min(tlen,.032),.12*power,550,1800,'tap')
 def ice(at,power,big=False):
  body(at,min(.12,dur-at),.22*power,118)
  # One crisp crystalline strike, decaying inharmonic resonance, not a series
  # of broadband random grains. Smooth short tail prevents crunchy snow.
  for f,a,d in ((1390,.43,.045),(2107,.42,.035),(2767,.22,.025),(3319,.06,.018)):
   mode(at+rng.uniform(0.,.004),min(.18,dur-at-.006),a*power,f,d,-18,.0028)
  air(at,.035,.23*power,640,2700,'tap')
  if big:
   mode(at+.075,.17,.16*power,770,.062,52,.012)
   air(at+.035,.21,.115*power,300,1200,'soft')
 def pressure(at,tlen,power):
  for f,a,gl in ((91,.48,-43),(147,.35,-64),(229,.23,-86),(351,.095,-110)):
   mode(at,tlen,power*a,f,tlen*.42,gl,tlen*.38,1.2)
  air(at,tlen,.38*power,50,820,'pull')
 if sty in ('ice','icebig','bead'):
  if sty=='icebig':
   pressure(0,.14,.18);ice(.095,.93,True)
  elif sty=='bead':
   mode(.003,.09,.43,780,.027,25,.003);mode(.006,.07,.17,1322,.018,-8,.002)
  else:ice(.008,1.)
 elif sty in ('vacuum','vacuumlong'):
  hit=dur*.73
  pressure(0,hit,1.);body(hit,dur-hit,.74,65);air(hit*.2,hit*.82,.28,260,1250,'pull')
 elif sty in ('iron','ironbig','stone','stonebig','guardian','body','hurt','down','collapse'):
  at=.07 if sty in ('ironbig','stonebig') else .004
  if at>.01:pressure(0,at,.35)
  weight=1. if sty in ('iron','ironbig','stone','stonebig','guardian','hurt','down') else .62
  body(at,min(.21,dur-at),weight,61 if sty in ('down','guardian','stonebig') else 98)
  if sty in ('iron','ironbig'):metal(at+.006,min(.17,dur-at-.006),.58 if sty=='iron' else .8)
  elif sty=='down':pressure(.12,.33,.62)
  elif sty=='hurt':mode(.018,.15,.41,177,.041,-62,.005);air(.026,.12,.17,200,1050,'soft')
  elif sty in ('stone','stonebig','guardian'):mode(at+.005,min(.18,dur-at-.005),.28,287,.036,-65,.005)
  else:mode(at,.12,.18,228,.026,-48,.006)
 elif sty in ('water','waterbig'):
  hit=.075 if sty=='waterbig' else .022
  air(0,dur*.82,.47,110,1250,'soft',1.8)
  for f,a,gl in ((221,.42,-95),(377,.23,-140),(630,.11,-170)):
   mode(hit,dur-hit,a,f,.06 if sty=='waterbig' else .035,gl,.014,1.5)
  body(hit,min(.12,dur-hit),.34,115)
 elif sty in ('vine','vinebig'):
  body(.024,.12,.36,114)
  for f,a in ((265,.37),(463,.16),(747,.11)):
   mode(.012,dur*.9,a,f,.042 if sty=='vine' else .076,-48,.006)
  air(.026,dur*.58,.17,130,1350,'soft')
 elif sty in ('cloth','veilbig','wing','open','close'):
  pressure(.012,dur*.84,.64 if sty!='wing' else .35)
  air(0,dur*.92,.28,240,1360,'soft',2.2 if sty=='wing' else 1.0)
  if sty in ('open','close'):body(dur*.33,min(.07,dur*.6),.21,165)
 elif sty in ('arc','arcbig'):
  mode(.01,dur*.82,.45,277,.067,130,.007,4.0)
  mode(.027,dur*.68,.23,621,.041,-160,.006,3.8)
  mode(.021,dur*.64,.075,1131,.029,35,.003,5.0)
  air(.012,dur*.76,.14,450,1800,'soft',5)
 elif sty in ('growl','sickle','warning'):
  # Clearly readable non-musical warning gestures. Low-mid throat/shell modes
  # rather than screaming white noise or alarm at piercing high frequency.
  if sty=='growl':
   pressure(0,dur*.9,.78);mode(.018,dur*.82,.38,196,.13,-95,.048,2.4)
   mode(.027,dur*.75,.16,493,.10,-160,.042,2.8)
  else:
   mode(.004,dur*.88,.72,307 if sty=='warning' else 203,.10,105,.012,1.15)
   mode(.028,dur*.80,.30,661 if sty=='warning' else 487,.064,-95,.014)
   mode(.009,.11,.13,952 if sty=='warning' else 799,.035,22,.006)
   air(0,dur*.85,.24,270,1440,'soft',2.0)
 elif sty in ('sole','heavysole','foot_iron','tideheel','heel','robe','lightboot','steadyboot'):
  # Hero actual body art: step is short body contact plus a physically
  # appropriate accessory/heel sound, never granular footsteps on snow.
  base={'sole':125,'heavysole':78,'foot_iron':95,'tideheel':146,'heel':170,'robe':119,'lightboot':140,'steadyboot':105}[sty]
  body(.004,.064,.60 if sty=='heavysole' else .42,base)
  if sty=='foot_iron':metal(.018,.096,.76)
  elif sty in ('heel','tideheel'):
   # Narrow heel contact, rounded dark enough for repeated listening.
   mode(.004,.054,.36 if sty=='heel' else .24,620 if sty=='heel' else 487,.015,68,.0028)
   mode(.009,.051,.17,1080 if sty=='heel' else 833,.011,-10,.0028)
   air(.004,.024,.17,320,1300,'tap')
  elif sty=='robe':air(.013,.072,.10,230,740,'soft')
  elif sty in ('lightboot','steadyboot'):mode(.008,.060,.16,285 if sty=='lightboot' else 214,.017,28,.004)
 elif sty in ('clack','key','hover','tick'):
  mode(.002,min(.08,dur),.58,328 if sty=='tick' else 260,.021,33,.0035)
  mode(.004,min(.052,dur-.004),.16,641 if sty=='tick' else 463,.014,-8,.003)
  air(.003,min(.036,dur-.003),.07,230,1300,'tap')
 elif sty in ('reveal','bloom','marker','go'):
  pressure(.006,dur*.90,.78)
  mode(dur*.18,dur*.77,.29,274 if sty=='marker' else 373,.10,-93,.033)
  mode(dur*.27,dur*.66,.14,656,.060,-75,.029)
  air(dur*.11,dur*.76,.20,250,1460,'soft')
 else:raise ValueError(sty)
 # Explicit category low-pass; slight high-frequency edge for ice only.
 # Two-pole roll-off on noise/contacts, high-frequency energy cannot dominate.
 cutoff=2850 if sty in ('ice','icebig','bead') else (1780 if sty in ('arc','arcbig','sickle','warning','heel','tideheel') else 1430)
 aa=coef(cutoff);v=w=last=hp=0.;r=[]
 for i,s in enumerate(y):
  v+=aa*(s-v);w+=aa*(v-w);hp=.996*(hp+w-last);last=w
  r.append(hp*min(1.,i/(.003*SR))*min(1.,(n-1-i)/(.012*SR)))
 peak=max(map(abs,r));rms=math.sqrt(sum(v*v for v in r)/n);gain=min(limit/peak,10**(target/20)/rms)
 return array.array('h',(round(v*gain*32767) for v in r))
report={}
for i,(k,(dur,target,limit,style)) in enumerate(spec.items()):
 count=3 if k.startswith('step') or k in ('brace','shard','rift','surf','thorn','veil','signal','comet','creature','crumble','cast_frost','cast_gravity') else 2
 rows=[]
 for take in range(count):
  q=synth(k,890731+157*i+11*take);p=out/f'{k}_{take}.wav'
  with wave.open(str(p),'wb') as f:f.setparams((1,2,SR,len(q),'NONE','not compressed'));f.writeframes(q.tobytes())
  e=sum(x*x for x in q)
  v={'name':p.name,'sha256':hashlib.sha256(p.read_bytes()).hexdigest().upper(),'seconds':len(q)/SR,'peak_dbfs':db(max(map(abs,q))/32768),'rms_dbfs':db(math.sqrt(e/len(q))/32768),'roughness':round(math.sqrt(sum((a-b)**2 for a,b in zip(q[1:],q[:-1]))/e),4),'first':q[0],'last':q[-1],'clipped':sum(abs(x)>=32767 for x in q)}
  assert q[0]==q[-1]==0 and v['clipped']==0 and v['peak_dbfs']<-8.8
  rows.append(v)
 report[k]=rows
(out/'validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
print(f"{len(spec)} original cue families / {sum(map(len,report.values()))} soft PCM variants, no clipped samples; no musical content")

