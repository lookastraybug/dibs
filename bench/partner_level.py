"""Estimates how loud the other person is in `both`, by extracting each voice."""
import sys,numpy as np,torch
sys.path[:0]=['bench','directions/extraction']
sys.argv=['x']
import harness
import wesep_bsrnn as w
both=harness.load('both')
def target(name,x):
    v=torch.from_numpy(harness.load(name))[None]
    y=w.model.extract_speech_from_pcm(torch.from_numpy(x)[None],16000,v,16000)[0].numpy()
    g=float(y@x/(y@y)); return y*g,g      # least squares scale onto the mixture
db=lambda x:20*np.log10(np.sqrt(np.mean(x**2))+1e-9)
def active(x):
    f=x[:len(x)//1600*1600].reshape(-1,1600);e=20*np.log10(np.sqrt((f**2).mean(1))+1e-9);return e
me,g1=target('me_enroll',both); ot,g2=target('other_solo',both)
res=both-me
for n,x in(('both',both),('me est',me),('other est',ot),('residual both-me',res)):
    e=active(x);print(n,'rms %.1f'%db(x),'pct50/75/90',np.round(np.percentile(e,[50,75,90]),1))
print('gains',g1,g2)
# validation on a mix with known level
for lv in(-10,-5,0):
    x=harness.load(f'mix1,{lv}');a,_=target('me_enroll',x);b,_=target('other_solo',x);print('known',lv,'est %.1f'%(db(b)-db(a)),'residual est %.1f'%(db(x-a)-db(a)))
print('both est %.1f residual %.1f'%(db(ot)-db(me),db(res)-db(me)))
import soundfile as sf
print(harness.transcribe(ot,-1,'other_in_both'))
print(harness.transcribe(res,-1,'residual_in_both'))
