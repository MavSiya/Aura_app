"""PAMP-7 v15.2: experimental daily migraine-state forecasting.
Direct horizon-specific models; no clinical validation. All inputs are end-of-day.
"""
import re
import json
import hashlib
import copy
from collections import OrderedDict
from threading import RLock
import numpy as np
import pandas as pd
from scipy.special import expit, logit
from scipy.optimize import minimize
from sklearn.pipeline import make_pipeline
from sklearn.impute import SimpleImputer
from sklearn.preprocessing import StandardScaler, FunctionTransformer
from sklearn.linear_model import LogisticRegression

H=7
FRESHNESS_HALF_LIFE=3.0
MIN_HISTORY_DAYS=7
PERSONAL_PRIOR_STRENGTH=30.0
PERSONAL_HALF_LIFE=30.0
PERSONAL_WEIGHT=0.5

def clip_scaled(x):
    return np.clip(x,-4,4)
TRIGGERS='stress oversleep sleep_deprivation exercise fatigue hormonal_change emotional_change weather_change sunlight noise odor alcohol fasting overeating cheese_chocolate caffeine smoking traveling'.split()

def load(path):
    d=pd.read_csv(path,dtype={'patient_id':str})
    cols=['patient_id','date','migraine']+TRIGGERS
    if not set(cols)<=set(d): raise ValueError('Missing required columns')
    d=d[cols].copy(); d.date=pd.to_datetime(d.date,errors='raise').dt.normalize()
    if d.patient_id.isna().any() or d.date.isna().any() or d.duplicated(['patient_id','date']).any(): raise ValueError('Invalid patient/date')
    for c in cols[2:]:
        d[c]=pd.to_numeric(d[c],errors='raise')
        if not d[c].dropna().isin([0,1]).all(): raise ValueError('Nonbinary '+c)
    return d.sort_values(['patient_id','date'])

def calendar(d,end=None):
    if d.empty: raise ValueError('Empty calendar input')
    d=d.sort_values('date').set_index('date'); end=pd.Timestamp(end) if end is not None else d.index[-1]
    if d.index.has_duplicates or d.index[-1]>end: raise ValueError('Duplicate or future date')
    return d.reindex(pd.date_range(d.index[0],end,freq='D')).rename_axis('date')

def design(g):
    """Vectorized causal features; same feature names/order as v15.2."""
    cols=['migraine']+TRIGGERS
    v=g[cols].to_numpy(dtype=float); n,k=v.shape
    known=np.isfinite(v); pos=np.arange(n)[:,None]
    last=np.maximum.accumulate(np.where(known,pos,-1),axis=0)
    age=np.where(last>=0,pos-last,np.nan)
    lastval=np.take_along_axis(v,np.maximum(last,0),axis=0)
    lastval=np.where(last>=0,lastval*np.exp(-np.log(2)*age/FRESHNESS_HALF_LIFE),np.nan)
    sums=np.vstack([np.zeros((1,k)),np.cumsum(np.where(known,v,0.),axis=0)])
    counts=np.vstack([np.zeros((1,k)),np.cumsum(known,axis=0)])
    def ratio(a,b):
        return np.divide(a,b,out=np.full(a.shape,np.nan),where=b>0)
    long=ratio(sums[1:],counts[1:]); windows={}
    for w in (3,7,30):
        start=np.maximum(0,np.arange(1,n+1)-w)
        c=counts[1:]-counts[start]; windows[w]=(ratio(sums[1:]-sums[start],c),c/w)
    f={}
    for j,c in enumerate(cols):
        f[c+'_last']=lastval[:,j]; f[c+'_age']=np.nan_to_num(np.minimum(age[:,j],90),nan=91.)
        f[c+'_known']=known[:,j].astype(float); f[c+'_long']=long[:,j]
        for w,(mean,coverage) in windows.items():
            f[c+'_mean'+str(w)]=mean[:,j]; f[c+'_coverage'+str(w)]=coverage[:,j]
    f['migraine_today']=v[:,0]
    prev=np.maximum.accumulate(np.where(v[:,0]==1,np.arange(n),-1))
    f['days_since_migraine']=np.where(prev>=0,np.minimum(np.arange(n)-prev,90),91.)
    return pd.DataFrame(f,index=g.index)

def evidence(g):
    """Reliability uses only observed standard fields and migraine history."""
    known=g[['migraine']+TRIGGERS].notna().any(axis=1)
    idx=pd.Series(g.index,index=g.index)
    age=(idx-idx.where(known).ffill()).dt.days
    n=known.cumsum().to_numpy(float)
    freshness=np.exp(-np.log(2)*age.to_numpy(float)/FRESHNESS_HALF_LIFE)
    return np.minimum(1,n/MIN_HISTORY_DAYS)*np.nan_to_num(freshness,nan=0.)

def labels(g):
    return np.column_stack([g.migraine.shift(-h).to_numpy(float) for h in range(1,H+1)])

def mask_diary(g,rate,seed,kind='all'):
    rng=np.random.default_rng(seed); a=g.copy(); n=len(g)
    if kind=='triggers': a.loc[rng.random(n)<rate, [c for c in a if c!='migraine']]=np.nan
    elif kind=='all': a.loc[rng.random(n)<rate,:]=np.nan
    elif kind=='block':
        length=int(round(n*rate)); start=int(rng.integers(0,max(1,n-length+1))); a.iloc[start:start+length]=np.nan
    else: raise ValueError(kind)
    return a

def prepare_training(diary,seed=42):
    """Build the five training variants once per fold, shared by all estimators."""
    xs=[]; ys=[]; raw=[]
    for i,(_,d) in enumerate(diary.groupby('patient_id')):
        g=calendar(d.drop(columns='patient_id')); y=labels(g); raw.extend(g.migraine.dropna())
        variants=[g,mask_diary(g,.15,seed+i,'triggers'),mask_diary(g,.30,seed+i+1000),mask_diary(g,.50,seed+i+2000),mask_diary(g,.25,seed+i+3000,'block')]
        for v in variants: xs.append(design(v)); ys.append(y)
    return pd.concat(xs,ignore_index=True),np.concatenate(ys),float((sum(raw)+.5)/(len(raw)+1))

class DailyModel:
    def __init__(self,kind='logistic',seed=42): self.kind=kind; self.seed=seed
    def fit(self,diary=None,*,prepared=None,jobs=1):
        X,Y,self.prior=prepare_training(diary,self.seed) if prepared is None else prepared
        if not 1<=jobs<=H: raise ValueError("jobs must be 1..7")
        def fit_horizon(h):
            ok=np.isfinite(Y[:,h]); target=Y[ok,h].astype(int); prior=float((target.sum()+.5)/(len(target)+1))
            if len(np.unique(target))<2: return prior
            if self.kind=='logistic': est=LogisticRegression(C=.03,max_iter=500)
            elif self.kind=='rf':
                from sklearn.ensemble import RandomForestClassifier
                est=RandomForestClassifier(n_estimators=60,min_samples_leaf=30,max_features=.5,n_jobs=1,random_state=self.seed)
            elif self.kind=='hgb':
                from sklearn.ensemble import HistGradientBoostingClassifier
                est=HistGradientBoostingClassifier(max_iter=60,max_leaf_nodes=7,l2_regularization=5,random_state=self.seed)
            elif self.kind=='knn':
                from sklearn.neighbors import KNeighborsClassifier
                est=KNeighborsClassifier(n_neighbors=min(50,len(target)),weights='distance')
            else: raise ValueError(self.kind)
            model=make_pipeline(SimpleImputer(strategy='constant',fill_value=0,add_indicator=True),StandardScaler(),FunctionTransformer(clip_scaled),est)
            return model.fit(X.loc[ok],target)
        if jobs==1:
            self.models=[fit_horizon(h) for h in range(H)]
        else:
            from joblib import Parallel, delayed
            from threadpoolctl import threadpool_limits
            with threadpool_limits(limits=1):
                self.models=Parallel(n_jobs=jobs,prefer="threads")(delayed(fit_horizon)(h) for h in range(H))
        return self
    def population(self,g,*,features=None,reliability=None):
        X=design(g) if features is None else features
        raw=np.clip(np.column_stack([np.full(len(g),m) if isinstance(m,float) else m.predict_proba(X)[:,1] for m in self.models]),1e-6,1-1e-6)
        reliability=(evidence(g) if reliability is None else reliability)[:,None]
        return expit(logit(self.prior)+reliability*(logit(raw)-logit(self.prior)))
    def predict(self,g,custom=(),personal=True,latest_only=False,*,population=None):
        """Return daily risks, baseline and per-date custom diagnostics.
        Historical outcomes are used only when the target day has already elapsed.
        """
        p=self.population(g) if population is None else population; y=g.migraine.to_numpy(float); n=len(g)
        # Empirical Bayes prevalence, smoothed on the calendar, including unknown days.
        count=np.cumsum(np.isfinite(y)); events=np.nancumsum(y)
        eb=(events+PERSONAL_PRIOR_STRENGTH*self.prior)/(count+PERSONAL_PRIOR_STRENGTH); shift=logit(eb)-logit(self.prior)
        b=pd.Series(shift).ewm(halflife=PERSONAL_HALF_LIFE,adjust=False).mean().to_numpy()
        base=expit(logit(p)+(PERSONAL_WEIGHT*b[:,None] if personal else 0))
        if not personal: return base,base,[{} for _ in range(n)]
        base_eta=logit(base); result=base.copy(); diagnostics=[{} for _ in range(n)]; x=g[list(custom)].to_numpy(float) if custom else np.empty((n,0))
        # Each horizon uses its own matured outcome and regularized custom weights.
        for t in ([n-1] if latest_only else range(n)):
            audit={}
            for h in range(1,H+1):
                stop=t-h+1; weights={c:0. for c in custom}; counts={}; delta=0.
                if stop>0 and custom:
                    yy=y[h:h+stop]; xx=x[:stop]; ok=np.isfinite(yy); yy=yy[ok]; xx=xx[ok]; eta=base_eta[:stop,h-1][ok]; active=[]; means=[]
                    for j,c in enumerate(custom):
                        v=xx[:,j]; k=np.isfinite(v); n0=int((v==0).sum()); n1=int((v==1).sum()); ev=int(yy[k].sum()); ne=int(k.sum()-ev)
                        counts[c]={'absent':n0,'present':n1,'events':ev,'non_events':ne}
                        if min(n0,n1)>=8 and min(ev,ne)>=4: active.append(j); means.append(v[k].mean())
                    if active:
                        z=np.nan_to_num(xx[:,active]-means,nan=0.); cur=np.nan_to_num(x[t,active]-means,nan=0.)
                        def obj(w):
                            v=eta+z@w; return (np.logaddexp(0,v)-yy*v).sum()+6*np.dot(w,w),z.T@(expit(v)-yy)+12*w
                        opt=minimize(obj,np.zeros(len(active)),jac=True,method='L-BFGS-B',bounds=[(-1,1)]*len(active))
                        if opt.success and np.isfinite(opt.x).all():
                            delta=float(np.clip(cur@opt.x,-.5,.5)); weights.update({custom[j]:float(w) for j,w in zip(active,opt.x)})
                            result[t,h-1]=expit(base_eta[t,h-1]+delta)
                audit[str(h)]={'weights':weights,'counts':counts,'log_odds_adjustment':delta}
            diagnostics[t]=audit
        return result,base,diagnostics

def forecast_ios(model,payload):
    pid=payload['patient_id']; ids=payload.get('custom_trigger_ids',[]); end=payload['as_of_date']
    def date(v):
        if not isinstance(v,str) or not re.fullmatch(r'\d{4}-\d{2}-\d{2}',v): raise ValueError('Use YYYY-MM-DD')
        return pd.Timestamp(v)
    end=date(end)
    if not isinstance(pid,str) or not pid.strip(): raise ValueError('Invalid patient_id')
    if not isinstance(ids,list) or any(not isinstance(c,str) or not re.fullmatch(r'[A-Za-z0-9_-]{1,100}',c) for c in ids) or len(set(ids))!=len(ids) or set(ids)&set(TRIGGERS): raise ValueError('Invalid custom IDs')
    names={c:'custom__'+c for c in ids}; cols=['migraine']+TRIGGERS+list(names.values()); rows=[]
    for r in payload.get('diary',[]):
        t=date(r['date']); v=r.get('triggers',{})
        if t>end or not isinstance(v,dict) or set(v)-set(TRIGGERS)-set(ids): raise ValueError('Future date or unknown trigger')
        row={'date':t,'migraine':r.get('migraine'),**{c:v.get(c) for c in TRIGGERS},**{n:v.get(c) for c,n in names.items()}}
        if any(row[c] is not None and (not isinstance(row[c],(int,float,bool)) or row[c] not in (0,1)) for c in cols): raise ValueError('Invalid binary value')
        rows.append(row)
    if not rows: rows=[{'date':end,**{c:None for c in cols}}]
    g=calendar(pd.DataFrame(rows),end)[cols].astype(float); p,b,a=model.predict(g,list(names.values()),latest_only=True); current=g.iloc[-1]; known=g.notna().any(axis=1); last=g.index[known][-1] if known.any() else None
    age=int((end-last).days) if last is not None else None
    mode='population' if last is None else 'history' if age or current.isna().any() else 'current'
    reverse={v:k for k,v in names.items()}; audit=a[-1]
    for item in audit.values():
        for field in ('weights','counts'): item[field]={reverse[k]:v for k,v in item[field].items()}
    return {'model':'PAMP-7 v15.2 research','patient_id':pid,'as_of_date':str(end.date()),'mode':mode,'last_observed_date':str(last.date()) if last is not None else None,'days_since_last_record':age,'standard_signal_reliability':float(evidence(g)[-1]),'known_standard_triggers_today':int(current[TRIGGERS].notna().sum()),'migraine_today':None if pd.isna(current.migraine) else int(current.migraine),'forecast':[{'date':str((end+pd.Timedelta(days=h)).date()),'daily_migraine_probability':float(p[-1,h-1]),'base_daily_probability':float(b[-1,h-1])} for h in range(1,H+1)],'custom':audit,'clinical_validation':False}


class ForecastCache:
    """Optional process-local bounded cache; bind one instance to one immutable model.
    Backend MUST authorize patient access before calling. Clear on model replacement,
    logout/deletion as applicable. Not a persistent store; no cross-worker sharing.
    """
    def __init__(self,model,max_entries=64):
        if max_entries<1: raise ValueError('max_entries must be positive')
        self.model=model; self.max_entries=max_entries; self._cache=OrderedDict(); self._lock=RLock(); self._generation=0
    def forecast(self,payload):
        key=(payload['patient_id'],hashlib.sha256(json.dumps(payload,sort_keys=True,separators=(',',':'),allow_nan=False).encode()).hexdigest())
        with self._lock:
            if key in self._cache:
                self._cache.move_to_end(key); return copy.deepcopy(self._cache[key])
            generation=self._generation
        result=forecast_ios(self.model,payload)
        with self._lock:
            if generation!=self._generation: return result
            self._cache[key]=copy.deepcopy(result); self._cache.move_to_end(key)
            while len(self._cache)>self.max_entries: self._cache.popitem(last=False)
        return result
    def clear(self,patient_id=None):
        with self._lock:
            self._generation+=1
            if patient_id is None: self._cache.clear()
            else:
                for key in list(self._cache):
                    if key[0]==patient_id: del self._cache[key]
