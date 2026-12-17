// Bake the arena's machined surface. From project root:
// g++ -std=c++17 -O3 tools/mill.cpp -lpng -o build/mill && build/mill
#include <png.h>
#include <cmath>
#include <algorithm>
#include <cstdint>
#include <vector>
#include <cstdio>
using namespace std;
constexpr int scale=3,W=800*scale,H=425*scale;
constexpr float tau=6.2831853f;
using byte_t=unsigned char;
float sat(float x){return clamp(x,0.f,1.f);}
float sq(float x){return x*x;}
float fract(float x){return x-floor(x);}
float mod(float a,float b){return a-b*floor(a/b);}
float rep(float a,float b){return abs(mod(a+b/2,b)-b/2);}
float smooth(float a){return a*a*(3-2*a);}
float mix(float a,float b,float t){return a*(1-t)+b*t;}
float hash2(int x,int y) {
    uint32_t h=uint32_t(x)*374761393u+uint32_t(y)*668265263u;
    h=(h^(h>>13))*1274126177u;
    return float(h^(h>>16))*(1.f/4294967296.f);
}
float noise(float x,float y,int mask=65535) {
    int i=floor(x),j=floor(y);
    float a=smooth(fract(x)),b=smooth(fract(y));
    return mix(mix(hash2(i&mask,j&mask),hash2((i+1)&mask,j&mask),a),
               mix(hash2(i&mask,(j+1)&mask),hash2((i+1)&mask,(j+1)&mask),a),b);
}
void save(const char* file,int w,int h,const vector<byte_t>& pixels){
    png_image pic{};
    pic.version=PNG_IMAGE_VERSION;pic.width=w;pic.height=h;pic.format=PNG_FORMAT_RGBA;
    if(!png_image_write_to_file(&pic,file,0,pixels.data(),0,nullptr)) {puts(pic.message);exit(1);}
}
struct Material {
    float z=0,steel=.52,paint=0;
    void slot(float d,float deep=1.0,float width=.68){
        float a=sat(.5f-d/width);
        z-=deep*a;steel*=1-.78*a;paint*=1-a;
    }
    void rim(float d,float h=1){
        z+=sat(.5f-d)*h;
    }
    void bolt(float x,float y,float r=1.35f){
        float d=sqrt(x*x+y*y);
        if(d>r+.5)return;
        slot(d-r,.82,.42);
        if(d<r*.7){z+=.48;steel=.46;if(abs(x+y*.7)<.26)slot(-1,.3);}
    }
};
Material surface(float x,float y){
    float u=abs(x-400),v=abs(y-212.5),a=400-u,b=212.5-v;
    float r=sqrt(u*u+v*v),angle=atan2(y-212.5,x-400)/tau;
    float dx=mod(x,80),dy=mod(y+27.5,80);
    float nx=min(dx,80-dx),ny=min(dy,80-dy);
    float dust=noise(x*.39,y*.39);
    Material m;
    m.steel=.40+.15*hash2(floor(x/80),floor((y+27.5)/80));
    float chamfer=min(min(nx,ny),(nx+ny-4)*.707f);
    m.rim(.94f-chamfer,.12f);
    m.slot(chamfer-.58f,1.0f);
    m.bolt(nx-4,ny-4,1.18f);
    if(min(nx,ny)<2.1)m.steel*=.72;
    if(max(nx,ny)>30 && min(nx,ny)<3 && rep(max(nx,ny),32)<2)m.steel+=.18;
    if(ny<4 && nx>30)m.slot(abs(ny-2.9f)-.52,.6);
    if(u>178 && u<306 && v<117){
        if(abs(u-234)<1||abs(u-240)<.35)m.paint=.46;
        if(abs(u-246)<3&&mod(y,24)<1.4)m.paint=.5;
        if(abs(u-225)<4 && abs(v-80)<4 && min(abs(u-225),abs(v-80))<.4)m.paint=.72;
    }
    // Inset ventilation tunnels at either end of the dance floor.
    if(a<75 && abs(v-77)<71){
        float edge=max(max(abs(a-47)-22,abs(v-77)-64),abs(a-47)+abs(v-77)-81);
        if(edge<3){
            m.slot(edge-2,1.4);m.rim(edge-.7,1.1);
            if(edge<.7)m.steel=.46;
            if(edge<-2){
                m.z-=1.8;m.steel=.11;
                if(rep(x+3,8)<1.2){m.steel=.28;m.z+=.75;}
                if(rep(y,5.4)<1.1){m.steel=.52;m.z+=1.3;}
                if(rep(y,34)<1.5){m.steel=.3;m.z+=.6;}
            }
        }
    }
    if(abs(a-78)<1.5&&mod(y+x*.7,8)<5)m.paint=.85;
    if(abs(b-23)<2 && u>174 && u<305 && mod(u+b*.6,9)<5)m.paint=.89;
    if(abs(b-29)<.5&&u>168&&u<306)m.paint=.48;
    // Turntable, concentric bearing races and six interchangeable sector plates.
    if(r<182){
        float t=rep(angle*12,1)*r*tau/12;
        m={};m.z=-.22;m.steel=.4;
        if(r>170){
            m.steel=.54;
            m.slot(abs(r-180)-1.1,1.8);
            m.slot(abs(r-174)-1,1.2);
            if(t<3)m.slot(t-1,1);
            m.bolt(r-176.7,t-6,.84);
            if(r<173&&rep(angle*144,1)<.23)m.paint=.9;
        }else if(r>152){
            m.steel=.12;m.z=-1.8;
            if(rep(angle*144,1)<.17){m.z=-.78;m.steel=.33;}
            if(r<156 ||r>167){m.steel=.43;m.z=-.48;}
            if(t<3){m.z=.08;m.steel=.44;}
            m.slot(abs(r-154)-.59);
            m.slot(abs(r-168)-.58);
        }else{
            m.steel=.46+hash2(floor(angle*12),2)*.085;
            m.slot(abs(r-150)-.75,1.3);
            m.slot(abs(r-146)-.25,.48);
            if(r>144 && r<146 && t>5)m.paint=.63;
            if(r>103&&r<149){
                m.slot(t-.6);
                m.bolt(t-4,r-141);
                m.bolt(t-4,r-107);
                if(r>128&&r<137&&t>10){
                    m.slot(abs(r-132.5f)-4.1,.55);
                    if(rep(angle*216,1)<.14){m.z+=.44;m.steel=.44;}
                }
                if(r>116&&r<120&&t<11&&t>5)m.paint=.66;
            }
            m.slot(abs(r-102)-1.15,1.4);
            m.slot(abs(r-97)-.68);
            if(r<96 && r>51){
                m.steel=.48+sin(r*4.7)*.028;
                m.slot(t-.43,.6);
                if(r>84&&r<90&&rep(angle*96,1)<.11)m.paint=.78;
            }
            if(r<52){
                m.steel=.51;
                m.slot(abs(r-49)-2.2,1.55);
                m.slot(abs(r-40)-.7,1.2);
                m.bolt(r-44,rep(angle*12,1)*23,1.5);
                if(r<34)m.steel+=.06;
                if(abs(y-212.5)<11&&abs(x-400+.27*(y-212.5))<15&&rep(x-400+.27*(y-212.5),10)<3.1)m.paint=.9;
            }
        }
    }
    float lip=min(min(a,b),(a+b-20)*.707f);
    if(lip<17){
        float along=a<b?y:x;
        m={};m.steel=.42;m.z=.9;
        m.slot(abs(lip-16)-1.3,2.2);
        m.slot(abs(lip-13)-.55,1.4);
        m.slot(abs(lip-5)-1.65,1.4);
        m.slot(rep(along,39)-.65);
        m.bolt(rep(along,39)-4,lip-9,1.6);
        if(lip<2.5)m.steel=.18;
        if(lip>11 && lip<12 && mod(along,14)<10)m.paint=.72;
    }
    // Worn coating and machining striations.
    float grit=hash2(x*scale,y*scale);
    float scratches=pow(noise(.035*x+.015*y,2*y-.62*x),9.f);
    float mottling=.50*noise(x*.037,y*.037)+.23*noise(x*.13,y*.13)+.27*dust;
    float wet=noise(x*.017,y*.028);
    m.z+=(grit-.5)*.04+(dust-.5)*.09+(mottling-.5)*.18-scratches*.18;
    m.steel*=.58+mottling*.62+grit*.22+.23*scratches;
    m.paint*=sat((dust*.48+grit*.52-.29)*6);
    m.steel*=.9+wet*.2;
    return m;
}
int main(){
    vector<Material> s(W*H);
    vector<byte_t> pixels(W*H*4);
    for(int y=0;y<H;y++)for(int x=0;x<W;x++)s[y*W+x]=surface((x+.5)/scale,(y+.5)/scale);
    auto z=[&](int x,int y){return s[clamp(y,0,H-1)*W+clamp(x,0,W-1)].z;};
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){
        auto m=s[y*W+x];int p=(y*W+x)*4;
        float dx=(z(x+1,y)-z(x-1,y))*1.4,dy=(z(x,y+1)-z(x,y-1))*1.4;
        float f=.49/sqrt(1+dx*dx+dy*dy);
        float ao=0;
        for(int k:{2,5,11})ao+=max(0.f,(z(x+k,y)+z(x-k,y)+z(x,y-k)+z(x,y+k))*.25f-m.z)/k;
        pixels[p]=255*sat(.5-dx*f);pixels[p+1]=255*sat(.5-dy*f);
        pixels[p+2]=255*sat(m.steel*expf(-1.4*ao));pixels[p+3]=255*sat(.1+.89*m.paint);
    }
    save("art/machined.png",W,H,pixels);
    // Seamlessly tiling flow noise. Separate low, high and uncorrelated channels.
    for(int y=0;y<512;y++)for(int x=0;x<512;x++){
        int p=(y*512+x)*4;
        for(int ch=0;ch<3;ch++){
            float n=0,weight=.5;
            for(int k=4;k<=256;k*=2){
                n+=weight*noise(x*k/512.f+ch*5.72,y*k/512.f+ch*7.15,k-1);
                weight*=.52;
            }
            pixels[p+ch]=255*sat((n-.5)*1.7+.5);
        }
        pixels[p+3]=255;
    }
    save("art/vapour.png",512,512,pixels);
    // Feathered wisps and radial chips for impact stamps.
    for(int scorch=0;scorch<2;scorch++){
        for(int y=0;y<256;y++)for(int x=0;x<256;x++){
            int p=(y*256+x)*4;
            float u=(x-127.5)/128,v=(y-127.5)/128,r=hypot(u,v),a=atan2(v,u);
            float w=noise(u*3,v*3),t=noise(u*5+w,v*5-w);
            float f=.4*w+.28*t+.18*noise(u*10+t,v*10+w)+.09*noise(u*25,v*25)+.05*noise(u*62,v*62);
            float line=noise(72*cos(a),72*sin(a));
            float cut=sat(2.9*(.33-r+.68*(f-.5)+.39*line*line));
            float value=scorch ? .04+.035*line : .45+f*.54;
            float alpha=scorch ? sat(cut+.46*(1-r)+.32*hash2(x,y)*cut) : sat((f-.30)*3.3+(1-r)*.2);
            pixels[p]=pixels[p+1]=pixels[p+2]=value*255;
            pixels[p+3]=255*sat(alpha*smooth(sat((1-r)*1.55)));
        }
        save(scorch?"art/scorch.png":"art/plume.png",256,256,pixels);
    }
}
