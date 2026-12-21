// Oscillators, filters, formant choir, reverb and mastering for riot.py, which compiles this file.
#include <cmath>
#include <cstdint>
#include <vector>
#include <random>
#include <algorithm>
using std::vector;
static const double SR=48000, TAU=6.283185307179586;
static inline double blep(double p,double d){
  if(p<d){p/=d;return p+p-p*p-1;} if(p>1-d){p=(p-1)/d;return p*p+p+p+1;} return 0;}
struct Svf{double a=0,b=0;
  inline void run(double x,double fc,double k,double&lp,double&bp,double&hp){
    double g=std::tan(3.14159265*std::min(fc,SR*.45)/SR),a1=1/(1+g*(g+k)),a2=g*a1,a3=g*a2;
    double v3=x-b,v1=a1*a+a2*v3,v2=b+a2*a+a3*v3; a=2*v1-a; b=2*v2-b; lp=v2;bp=v1;hp=x-k*v1-v2;}};
extern "C"{
void saws(const double*f,int n,int voices,double cents,double width,int seed,double*L,double*R){
  std::mt19937 g(seed); std::uniform_real_distribution<double>u(0,1);
  for(int v=0;v<voices;v++){
    double pos=voices>1?2.0*v/(voices-1)-1:0, det=std::pow(2,(cents*pos*(.75+.25*std::fabs(pos))+u(g)*1.5)/1200);
    double p=u(g),pan=width*pos*((v&1)?1:-1),gl=std::sqrt((1-pan)/2/voices),gr=std::sqrt((1+pan)/2/voices);
    double lev=1-.35*std::fabs(pos);
    for(int i=0;i<n;i++){double d=f[i]*det/SR; p+=d; if(p>=1)p-=1; double s=(2*p-1-blep(p,d))*lev; L[i]+=s*gl; R[i]+=s*gr;}
  }}
// mode 0 lp, 1 bp, 2 hp
void svf(const double*x,const double*fc,double q,int n,int mode,int poles,double*y){
  Svf s[4]; double k=1/q;
  for(int i=0;i<n;i++){double v=x[i],lp,bp,hp; for(int j=0;j<poles;j++){s[j].run(v,fc[i],j?1.41:k,lp,bp,hp); v=mode==0?lp:mode==1?bp*k:hp;} y[i]=v;}}
// four-pole ladder, 2x oversampled
void ladder(const double*x,const double*fc,double res,double drive,int n,double*y){
  double s[4]={0},last=0,px=0;
  for(int i=0;i<n;i++){double g=1-std::exp(-TAU*std::min(fc[i],15000.)/(2*SR)),o=0;
    for(int h=0;h<2;h++){double in=h?x[i]:.5*(px+x[i]);
      double v=std::tanh(drive*in*(1+.5*res)-res*4*last);
      for(int j=0;j<4;j++){s[j]+=g*(std::tanh(v)-std::tanh(s[j])); v=s[j];} last=s[3]; o+=s[3];}
    px=x[i]; y[i]=.5*o;}}
// Formant choir. part 0 soprano 1 alto 2 tenor 3 bass. vow: 0 u, 1 o, 2 a, 3 e
static const double F[4][4][5]={
 {{325,700,2700,3800,4950},{450,800,2830,3800,4950},{800,1150,2900,3900,4950},{350,2000,2800,3600,4950}},
 {{325,700,2530,3500,4950},{450,800,2830,3500,4950},{800,1150,2800,3500,4950},{400,1600,2700,3300,4950}},
 {{350,600,2700,2900,3300},{400,800,2600,2800,3000},{650,1080,2650,2900,3250},{400,1700,2600,3200,3580}},
 {{350,600,2400,2675,2950},{400,750,2400,2600,2900},{600,1040,2250,2450,2750},{400,1620,2400,2800,3100}}};
static const double A[4][4][5]={
 {{0,-16,-32,-36,-55},{0,-11,-22,-22,-45},{0,-5,-26,-22,-42},{0,-18,-15,-34,-50}},
 {{0,-12,-28,-36,-58},{0,-9,-16,-28,-50},{0,-4,-20,-32,-52},{0,-20,-22,-34,-52}},
 {{0,-18,-17,-16,-26},{0,-10,-12,-12,-26},{0,-6,-9,-10,-22},{0,-14,-12,-14,-20}},
 {{0,-18,-28,-26,-34},{0,-11,-19,-19,-36},{0,-7,-10,-10,-20},{0,-12,-10,-13,-18}}};
static const double B[5]={75,95,130,150,180};
void choir(const double*f,const double*vow,int n,int singers,int part,double breath,double vib,double width,double pan0,int seed,double*L,double*R){
  std::mt19937 g(seed); std::uniform_real_distribution<double>u(0,1); std::normal_distribution<double>nn(0,1);
  for(int s=0;s<singers;s++){
    double p=u(g),det=(u(g)-.5)*22,size=1+(u(g)-.5)*.09,vr=4.9+u(g)*1.1,vp=u(g)*TAU,vd=vib*(.7+.6*u(g)),onset=.18+.25*u(g);
    double late=.022*u(g)*SR, scoop=-50-90*u(g), pan=std::clamp(pan0+width*(2*(s+.5)/singers-1),-.95,.95);
    double gl=std::sqrt((1-pan)/2/singers),gr=std::sqrt((1+pan)/2/singers),drift=0,t1=0,t2=0,nz=0; Svf q[5]; double fr[5]={0},am[5]={0};
    double shim=0,ratio=1,a1[5]={0},a2[5],a3[5],kk[5]; uint32_t rs=seed*7919u+s*104729u+1;
    for(int i=0;i<n;i++){ if(i<late)continue; double t=(i-late)/SR;
      if(i%64==0||fr[0]==0){double v=std::clamp(vow[i],0.,3.);int a=std::min(2,(int)v);double m=v-a;
        for(int j=0;j<5;j++){fr[j]=size*(F[part][a][j]*(1-m)+F[part][a+1][j]*m);am[j]=std::pow(10,(A[part][a][j]*(1-m)+A[part][a+1][j]*m)/20);}
        // sopranos tune the first formant up to the sung pitch
        if(f[i]>fr[0]*.96)fr[0]=f[i]*1.04;
        drift+=-.02*drift+nn(g)*.9; shim+=-.03*shim+nn(g)*.012;}
      if(i%64==0||a1[0]==0)for(int j=0;j<5;j++){double w=std::tan(3.14159265*std::min(fr[j],SR*.45)/SR);kk[j]=B[j]*1.15/fr[j];a1[j]=1/(1+w*(w+kk[j]));a2[j]=w*a1[j];a3[j]=w*a2[j];}
      if(i%16==0||ratio==1){double c=det+drift+scoop*std::exp(-t*28)+vd*std::min(1.,std::max(0.,(t-onset)*3))*std::sin(TAU*vr*t+vp);ratio=std::exp2(c/1200);}
      double d=f[i]*ratio/SR; p+=d; if(p>=1)p-=1;
      double x=2*p-1-blep(p,d); t1+=.17*(x-t1); t2+=.33*(t1-t2); double src=t2*1.6+.10*x;
      rs^=rs<<13;rs^=rs>>17;rs^=rs<<5; nz=((int32_t)rs)*(1.732/2147483648.); src=src*(1+shim)+breath*nz*(.35+.65*(p<.45));
      double o=0; for(int j=0;j<5;j++){double v3=src-q[j].b,v1=a1[j]*q[j].a+a2[j]*v3,v2=q[j].b+a2[j]*q[j].a+a3[j]*v3;q[j].a=2*v1-q[j].a;q[j].b=2*v2-q[j].b; o+=am[j]*v1*kk[j]*((j&1)?-1:1)*(j<2?1:1.5);}
      L[i]+=o*gl;R[i]+=o*gr;}
  }}
// Eight-line feedback delay reverb with diffused input
void verb(const double*il,const double*ir,int n,double t60,double damp,double size,double pre,double*ol,double*orr){
  static const int base[8]={1433,1601,1867,2053,2251,2399,2617,2903}, dif[2][4]={{142,107,379,277},{151,113,367,293}};
  vector<double>d[8],ap[2][4]; int k[8]={0},ak[2][4]={{0}}; double fb[8],lp[8]={0},hpz[2]={0};
  for(int i=0;i<8;i++){int N=(int)(base[i]*size);d[i].assign(N+64,0);fb[i]=std::pow(10,-3.0*N/SR/t60);}
  for(int c=0;c<2;c++)for(int i=0;i<4;i++)ap[c][i].assign((int)(dif[c][i]*1.3),0);
  double dc=1-std::exp(-TAU*damp/SR),hc=1-std::exp(-TAU*170/SR); int P=(int)(pre*SR);
  for(int i=0;i<n;i++){ double in[2]={i>=P?il[i-P]:0,i>=P?ir[i-P]:0};
    for(int c=0;c<2;c++){hpz[c]+=hc*(in[c]-hpz[c]);double x=in[c]-hpz[c];
      for(int j=0;j<4;j++){auto&b=ap[c][j];int&q=ak[c][j];double z=b[q],v=x-.62*z;b[q]=v;x=z+.62*v;if(++q==(int)b.size())q=0;} in[c]=x;}
    double o[8]; for(int j=0;j<8;j++){int N=(int)d[j].size(); double m=22+18*std::sin(TAU*(5+j)/16.*i/SR+j);
      double r=k[j]+64-m;int ri=(int)std::floor(r);double f=r-ri;double z=d[j][ri%N]*(1-f)+d[j][(ri+1)%N]*f; lp[j]+=dc*(z-lp[j]);o[j]=lp[j]*fb[j];}
    ol[i]=.4*(o[0]-o[2]+o[4]-o[6]+.5*o[1]);orr[i]=.4*(o[1]-o[3]+o[5]-o[7]+.5*o[0]);
    double s[8];for(int j=0;j<8;j++)s[j]=o[j]; for(int h=1;h<8;h*=2)for(int a=0;a<8;a+=2*h)for(int b=a;b<a+h;b++){double x=s[b],y=s[b+h];s[b]=x+y;s[b+h]=x-y;}
    for(int j=0;j<8;j++){int N=(int)d[j].size();d[j][k[j]]=s[j]*.35355339+in[j&1]*.35;if(++k[j]==N)k[j]=0;}
  }}
// Lookahead limiter preceded by a slow glue compressor
void glue(double*L,double*R,int n,double thr,double ratio,double att,double rel){
  double e=0,ca=std::exp(-1/(att*SR)),cr=std::exp(-1/(rel*SR)),h1=0,h2=0;
  for(int i=0;i<n;i++){h1+=.013*(L[i]-h1);h2+=.013*(R[i]-h2);double x=std::max(std::fabs(L[i]-h1),std::fabs(R[i]-h2));double db=20*std::log10(x+1e-9)-thr,g=db>0?db*(1-1/ratio):0;
    e=g>e?ca*e+(1-ca)*g:cr*e+(1-cr)*g; double m=std::pow(10,-e/20);L[i]*=m;R[i]*=m;}}
void limit(double*L,double*R,int n,double ceil){
  int A=192; vector<double>g(n+A,1.),h(n+A,1.); for(int i=0;i<n;i++){double x=std::max(std::fabs(L[i]),std::fabs(R[i]));g[i]=x>ceil?ceil/x:1;}
  vector<int>q(n+A);int a=0,b=0; for(int i=0;i<n+A;i++){while(b>a&&g[q[b-1]]>=g[i])b--;q[b++]=i;while(q[a]<=i-A)a++;h[i]=g[q[a]];}
  double r=1,c=std::exp(-1/(.09*SR));for(int i=0;i<n+A;i++){r=h[i]<r?h[i]:1-(1-r)*c; if(r>h[i])r=h[i]; h[i]=r;}
  double sum=A; vector<double>s(n+A); for(int i=0;i<n+A;i++){sum+=h[i]-(i>=A?h[i-A]:1);s[i]=sum/A;}
  for(int i=0;i<n;i++){double m=std::min(s[std::min(i+A-1,n+A-1)],1.);L[i]*=m;R[i]*=m;}}
}
