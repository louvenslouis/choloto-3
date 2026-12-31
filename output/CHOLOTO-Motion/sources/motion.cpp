// CHOLOTO • Éclat. 8-second ident, 60 Hz. Coordinates in a 1080-unit safe frame.
// clang++ -std=c++17 -O3 -ffast-math -pthread motion.cpp -o motion
#include <cmath>
#include <cstdio>
#include <cstring>
#include <algorithm>
#include <vector>
#include <array>
#include <thread>
#include <mutex>
#include <condition_variable>
#include <atomic>
#include <cstdint>
using namespace std;
using V = float __attribute__((ext_vector_type(3)));
using U = unsigned char;
constexpr float PI=3.141592654f, TAU=PI*2;
constexpr V white={1,1,1}, gold={1,.57,.113}, pink={1,.035,.46}, cyan={.05,.53,1};
inline float sat(float a){return min(1.f,max(0.f,a));}
inline float sq(float a){return a*a;}
inline float ramp(float a,float b,float x){return sat((x-a)/(b-a));}
inline float ease(float a,float b,float x){float k=ramp(a,b,x);return k*k*(3-2*k);}
inline float pulse(float a,float w,float t){return expf(-sq((t-a)/w));}
inline float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
inline float len(V a){return sqrtf(dot(a,a));}
inline V unit(V a){return a/max(.000001f,len(a));}
inline V v(float x,float y,float z=0){return V{x,y,z};}
inline V polar(float a){return v(cosf(a),sinf(a));}
inline V spin(V p,float a){float s=sinf(a),c=cosf(a);return v(c*p.x-s*p.y,c*p.y+s*p.x,p.z);}
template<class T> T mix(T a,T b,float x){return a+(b-a)*x;}
inline uint32_t hash32(uint32_t a){a^=a>>16; a*=0x7feb352dU; a^=a>>15; a*=0x846ca68bU; return a^(a>>16);}
inline float rnd(int n){return float(hash32(n)&0xffffff)/16777216.f;}
inline V rgb(int x){return v(x>>16,(x>>8)&255,x&255)/255.f;}
constexpr V brand[10]={{334,233,100},{513,277,102},{693,229,100},{306,359,54},{386,374,39},{671,359,48},{324,683,32},{402,718,65},{677,699,78},{583,761,58}};
constexpr V glyph[10]={{334,229,45},{511,273,45},{695,224,46},{306,357,26},{386,375,21},{670,359,24},{324,683,16},{395,719,32},{672,699,40},{585,762,29}};
const int paints[10]={0xe30b78,0x0063cd,0xff9804,0xe30d23,0xc7c506,0xf41d25,0xffbd04,0x009fff,0xe71529,0xffc000};
U logo[1024*1024*4];
inline V texel(int index){return v(logo[4*index],logo[4*index+1],logo[4*index+2])*(1.f/255.f);}
inline V texture(float u,float w){
    int ix=int(u),iy=int(w),i=ix+1024*iy;
    return mix(mix(texel(i),texel(i+1),u-ix),mix(texel(i+1024),texel(i+1025),u-ix),w-iy);
}
// Read letter and digit stencils directly from the white and dark ink of the official icon.
struct Mask {
    static constexpr int N=384;
    float data[N*N]{};
    void load(int id){
        V g=glyph[id];
        for(int j=0;j<N;j++)for(int i=0;i<N;i++){
            float u=(2.f*i/N-1)*1.24f,w=(2.f*j/N-1)*1.24f;
            V p=texture(g.x+g.z*u,g.y+g.z*w);
            float m=id<3? (id==0?p.y:id==1?p.x:p.z) : 1-(p.x+p.y+p.z)/3;
            data[i+j*N]=id<3?ease(.60f,.92f,m):ease(.39f,.72f,m)*ease(1.35f,1.19f,sq(u)+sq(w));
        }
        if(id<3){
            // The specular spot at the rim is separate from the ink. Keep the main connected component.
            vector<int> region,best;
            vector<bool> used(N*N,false);
            for(int k=0;k<N*N;k++)if(data[k]>.001f&&!used[k]){
                region.clear();region.push_back(k);used[k]=true;
                for(size_t n=0;n<region.size();n++){
                    for(int q:{region[n]-1,region[n]+1,region[n]-N,region[n]+N}){
                        if(unsigned(q)<N*N&&!used[q]&&data[q]>.001f){used[q]=true;region.push_back(q);}
                    }
                }
                if(best.size()<region.size())best=region;
            }
            fill(used.begin(),used.end(),false);
            for(int k:best)used[k]=true;
            for(int k=0;k<N*N;k++)if(!used[k])data[k]=0;
        }
        vector<float> src(data,data+N*N);
        for(int j=4;j<N-4;j++)for(int i=4;i<N-4;i++){
            float s=0;
            for(int y=-3;y<=3;y++)for(int x=-3;x<=3;x++)s+=src[(j+y)*N+i+x];
            data[j*N+i]=ease(.21f,.79f,s/49);
        }
    }
    inline float get(float u,float w)const{
        float x=(.5f+u*(.5f/1.24f))*N,y=(.5f+w*(.5f/1.24f))*N;
        int i=int(x),j=int(y); if(unsigned(i)>=N-1||unsigned(j)>=N-1)return 0;
        const float* p=data+j*N+i;
        return mix(mix(p[0],p[1],x-i),mix(p[N],p[N+1],x-i),y-j);
    }
} ink[10];
struct Sprite {
    int id;
    V pos;
    float r,yaw,pitch,roll,blur,opacity;
};
float popScale(float t){
    return .82f*(1-.14f*pulse(5.045f,.119f,t)+.111f*pulse(5.281f,.134f,t)-.037f*pulse(5.519f,.11f,t)+.024f*pulse(5.774f,.157f,t)+.025f*ease(5.6f,8.2f,t));
}
V iconCenter(float t){return v(0,-8-16*pulse(5.34f,.22f,t)+6*pulse(5.62f,.13f,t)-6*ease(5.72f,7.95f,t));}
V iconPoint(int i,float t){return iconCenter(t)+(brand[i]-v(512,512,brand[i].z))*popScale(t);}
float showLogo(float t){return ease(5.053f,5.26f,t);}
struct Key {float t,x,y,r,yaw,pitch,roll;};
// Cubic Hermite keys, monotone tangents through extrema.
Sprite track(int id,float t,const vector<Key>& ks){
    int i=0; while(i+2<int(ks.size())&&ks[i+1].t<t)++i;
    Key a=ks[max(0,i-1)],b=ks[i],c=ks[i+1],d=ks[min(i+2,int(ks.size())-1)];
    float dt=c.t-b.t,s=ramp(b.t,c.t,t);
    auto read=[&](float Key::*k){
        float p=b.*k,q=c.*k;
        float l=(q-a.*k)*dt/(c.t-a.t),r=(d.*k-p)*dt/(d.t-b.t);
        if((q-p)*(p-a.*k)<=0)l=0;if((q-p)*(d.*k-q)<=0)r=0;
        return mix(p,q,s*s*(3-2*s))+s*(1-s)*(l*(1-s)-r*s);
    };
    float r=read(&Key::r);
    return {id,v(read(&Key::x),read(&Key::y),r),r,read(&Key::yaw),read(&Key::pitch),read(&Key::roll),0,1};
}
const vector<Key> solo[3]={
    {{-.18,108,206,868,.935,-.35,-.42},{.05,-14,56,610,.33,-.135,-.255},{.42,-13,-8,373,-.02,.024,-.06},{.69,-44,-58,317,-.115,-.01,.07},{.89,2,-25,289,.08,.05,.16},{1.13,-112,-140,211,-.26,.13,-.11},{1.52,-421,-288,102,-1.1,-.21,-.5},{2,-268,-199,65,-2,.02,-.2},{2.49,-331,-270,82,-.6,.31,.6},{2.91,-311,-183,140,.22,-.06,.17},{3.12,-275,-86,163,-.06,.012,-.09},{3.31,-285,-103,151,.025,.01,.04},{3.5,-277,-85,148,0,0,0}},
    {{0,737,201,100,-1.9,.05,.07},{.68,551,295,124,-1.4,.32,-.2},{.92,444,279,176,-1.1,.3,-.24},{1.21,234,116,255,-.54,.19,-.31},{1.5,11,-6,350,.005,.02,-.08},{1.74,-38,-54,298,.195,-.052,.045},{1.91,-2,-14,251,.11,-.002,.083},{2.2,-197,166,147,-.72,.33,.53},{2.47,-306,120,110,-1.31,.05,.81},{2.81,-184,202,107,-.81,-.21,.26},{3.06,-39,154,132,-.23,.32,-.06},{3.24,9,3,174,.02,-.02,.125},{3.38,6,30,151,-.01,.04,.06},{3.5,0,-6,155,0,0,0}},
    {{0,-669,-221,56,-2,.5,.7},{.99,-674,-245,68,-2,.33,.2},{1.6,474,-300,86,-1.25,-.12,-.1},{1.83,431,-252,112,-.99,-.24,-.14},{2.08,317,-161,190,-.66,-.13,-.12},{2.335,116,-19,321,-.19,-.04,-.09},{2.5,-7,5,367,.03,.01,.025},{2.72,39,-59,285,.13,.04,.18},{2.97,199,-152,194,.37,.1,.31},{3.22,315,-133,153,-.18,-.17,-.02},{3.38,281,-68,163,-.025,.01,.09},{3.5,277,-85,148,0,0,0}}
};
Sprite ball(int id,float t){
    if(id<3&&t<3.5f){
        Sprite b=track(id,t,solo[id]);
        b.blur=(1-ease(75,199,b.r))*6*ease(3.24f,2.70f,t);return b;
    }
    float u=ease(3.69f,4.887f,t),a=TAU*(id-3)/7.f+.5f;
    float r=brand[id].z,rad=487+42*sinf(a*3+t*2);
    float start=1.18f+.24f*((id+1)%7);
    float move=ease(start,3.63f,t),dist=rad+625*(1-move);
    float ang=a+(t-3.6f)*(.7f+.14f*(id%4))+u*3.8f;
    float z=cosf(ang+.53f);
    V p=polar(ang)*dist*v(1.08f,1,0);
    float size=r*(1.10f+.38f*z)+.22f*r*pulse(3.52f,.13f,t);
    float yaw=.851f*sinf(t*2.9f+id),pitch=.33f*cosf(a+t*4),roll=.44f*sinf(t*3+id);
    float blur=(1-move)*8+(1-z)*.88f;
    if(id<3){
        float offset=id-1;
        float k=ease(3.582f,4.065f,t);
        float puff=pulse(3.62f,.095f,t);
        V q=v(offset*277,id==1?-6:-85);
        q.y-=puff*(28-abs(offset)*16);
        float theta=PI*.5f-offset*TAU/3;
        p=spin(mix(q,polar(theta)*282.f,k),u*TAU);
        size=(id==1?155:148)+8*puff+sin(PI*u)*(-10+36*sinf(theta+u*TAU));
        yaw=sin(PI*u)*.376f*sinf(theta+u*TAU);
        pitch=.195f*sin(PI*u)*cosf(theta+u*TAU);
        roll=sin(PI*u)*(.36f*sinf(theta+u*TAU)+.16f);
        blur=0;
    }
    float land=ease((id<3?4.646f:4.47f)+((id+2)%3)*.037f,5.083f,t);
    if(t>=5.095f)land=1;
    p=mix(p,iconPoint(id,t),land);
    size=mix(size,r*popScale(t),land);
    return {id,v(p.x,p.y,id<3?320+size:size),size,yaw*(1-land),pitch*(1-land),roll*(1-land),blur*(1-land),1-ease(5.147f,5.295f,t)};
}


// Studio-lit enamel with a translucent colored return at the silhouette.
struct Lacquer{
    V paint,hot,cold,front,side,normal;
    float phase;
    int id;
    Lacquer(Sprite b,float t){
        id=b.id;paint=rgb(paints[id]);
        float cy=cosf(b.yaw),sy=sinf(b.yaw),cp=cosf(b.pitch),sp=sinf(b.pitch);
        normal=v(sy*cp,sp,cy*cp);
        V right=v(cy,0,-sy),down=v(-sy*sp,cp,-cy*sp);
        front=right*cosf(b.roll)+down*sinf(b.roll);
        side=down*cosf(b.roll)-right*sinf(b.roll);
        phase=(.075f*sinf(t*2.4f+.6f*id))-.08f*b.pos.x/540;
        hot=mix(paint,white,.55f);
        cold=mix(paint,v(.03f,.005f,.23f),.46f);
    }
    inline V shade(float x,float y,float z,float px) const {
        V n=v(x,y,z);
        float lit=.43f-.47f*y+.22f*x+.381f*z;
        float edgeLight=ease(.63f,.02f,z);
        float fac=sat(lit);
        V c=paint*(.454f+.568f*fac)+cold*.18f;
        c*=1-.288f*ease(.36f,.92f,y);
        c*=1-.23f*pulse(z,.048f,.37f)*ease(-.28f,.75f,y);
        c+=v(.109f,.028f,.096f)*sat(.27f-x-y);
        c+=hot*(.165f*sat(-y+x)*z+.091f*sq(fac)*fac);
        c+=paint*(.35f*edgeLight+.349f*pulse(z,.118f,.255f)*sat(2*y));
        c+=v(.06f,.25f,.54f)*ease(.62f,.18f,z)*sat(-x+y+.41f);
        float f=dot(n,normal);
        if(f>.52f){
            float u=dot(n,front),w=dot(n,side);
            float k=id<3?.445f:.50f;
            float letter=ink[id].get(u/k,w/k);
            if(id<3){
                float under=ink[id].get((u+.011f)/k,(w-.044f)/k);
                float hi=ink[id].get((u-.006f)/k,(w+.013f)/k);
                c=mix(c,c*v(.50f,.32f,.53f),under);
                c+=hot*max(0.f,hi-letter)*.62f;
                c=mix(c,v(.99f,.983f,1.f)*(.85f+.16f*fac+.04f*z),letter);
            }else{
                float r2=sq(u)+sq(w);
                float label=ease(.443f+px,.443f-px,r2);
                c*=1-.26f*pulse(r2-.458f,.02f,0);
                V labelC=mix(v(1,.98f,.951f)*(.82f+.19f*fac+.052f*z),v(.068f,.047f,.098f),letter);
                c=mix(c,labelC,label);
            }
        }
        // Moving rectangular softboxes reflected along curved meridians.
        float sx=x-phase,sy=y+.035f*phase;
        float top=sy+.749f-.38f*sx*sx+.032f*sx;
        float strip=ease(.091f,.011f,fabsf(top))*ease(.56f,.25f,abs(sx-.285f));
        float strip2=pulse(top,.035f,-.105f)*ease(.6f,.16f,abs(sx-.18f));
        float hotSpot=sq((sx-.425f)*2.26f)+sq((sy+.638f-sx*.16f)*6.55f);
        float lside=pulse(x,.052f,-.782f+.59f*sq(y+.065f))*pulse(y,.304f,-.157f);
        float right=pulse(x,.039f,.908f-.56f*y*y)*pulse(y,.33f,-.14f);
        c+=v(.45f,.73f,1.f)*lside*.56f+v(1,.68f,.48f)*right*.83f;
        c+=white*((.276f*strip+.29f*strip2+.562f*expf(-hotSpot*1.6f))*(.7f+.35f*sx));
        c+=v(.54f,.8f,1.f)*(.29f*pulse(top,.2f,-.04f)*pulse(x,.69f,.35f));
        c+=mix(v(.52f,.68f,1.f),v(1,.68f,.225f),sat(x+.5f))*(.41f*sq(edgeLight)+.34f*pulse(z,.077f,.18f)*sat(-y+.15f));
        return c;
    }
};
struct Raster{
    int w,h;
    vector<V> pix;
    Raster(int a,int b):w(a),h(b),pix(w*h){}
    inline V& at(int x,int y){return pix[y*w+x];}
    V sample(float x,float y){
        x=min(float(w-1.01f),max(0.f,x)); y=min(float(h-1.01f),max(0.f,y));
        int i=int(x),j=int(y);V* p=&at(i,j);
        return mix(mix(p[0],p[1],x-i),mix(p[w],p[w+1],x-i),y-j);
    }
    void box(int r){
        if(r<1)return;
        vector<V> line(max(w,h));float k=1.f/(2*r+1);
        for(int j=0;j<h;j++){
            V sum=at(0,j)*float(r+1);
            for(int x=1;x<=r;x++)sum+=at(x,j);
            for(int x=0;x<w;x++){line[x]=sum*k;sum+=at(min(w-1,x+r+1),j)-at(max(0,x-r),j);}
            memcpy(&at(0,j),line.data(),w*sizeof(V));
        }
        for(int i=0;i<w;i++){
            V sum=at(i,0)*float(r+1);
            for(int y=1;y<=r;y++)sum+=at(i,y);
            for(int y=0;y<h;y++){line[y]=sum*k;sum+=at(i,min(h-1,y+r+1))-at(i,max(0,y-r));}
            for(int y=0;y<h;y++)at(i,y)=line[y];
        }
    }
};
struct Stage : Raster {
    float t,S,inv;
    V mid;
    Stage(int a,int b,float time,int safe):Raster(a,b),t(time),S(safe/1080.f),inv(1/S),mid(v(w*.5f,h*.5f)){}
    V screen(V p){return mid+p*S;}
    template<class Func> inline void rect(V p,float rx,float ry,Func fn){
        V c=screen(p);rx=rx*S+1;ry=ry*S+1;
        int left=max(0,int(c.x-rx)),right=min(w,int(c.x+rx)+1);
        int top=max(0,int(c.y-ry)),bottom=min(h,int(c.y+ry)+1);
        for(int y=top;y<bottom;y++){
            float dy=(y+.5f-c.y)*inv;
            for(int x=left;x<right;x++) fn(at(x,y),(x+.5f-c.x)*inv,dy);
        }
    }
    void glow(V p,float r,V color,float ry=0){
        if(!ry)ry=r;
        float a=1/sq(r),b=1/sq(ry);
        rect(p,r,ry,[&](V &out,float x,float y){
            float k=sat(1-x*x*a-y*y*b);out+=color*(k*k*k*k);
        });
    }
    void mote(V p,float r,V color,float blur=0){
        float w=r+blur,d0=sq(ramp(0,w,r)),e=inv+blur*.6f;
        rect(p,w+e,w+e,[&](V &out,float x,float y){
            float d=x*x+y*y;
            float k=ease(sq(w+e*.6f),sq(max(0.f,w-e*.6f)),d);
            out+=color*k*d0;
        });
    }
    void star(V p,float r,V c,float strength=1){
        glow(p,r*.76f,c*(.34f*strength));
        glow(p,r*1.54f,c*strength*.65f,r*.066f+1);
        glow(p,r*.068f+1,c*strength*.75f,r);
        glow(p,r*.29f,c*strength*1.65f);
        mote(p,1+r*.033f,white*strength);
    }
    void backdrop(){
        float roll=.14f*t+.62f*ease(3.48f,5.12f,t),impact=pulse(5.145f,.097f,t);
        float hype=.72f*ease(2.83f,3.7f,t)+.42f*ease(4.35f,5.19f,t)-.66f*ease(5.26f,7.64f,t);
        Raster bg(w/5+2,h/5+2);
        for(int j=0;j<bg.h;j++)for(int i=0;i<bg.w;i++){
            float x=(i*5-mid.x)*inv/590.f,y=(j*5-mid.y)*inv/590.f;
            float d=x*x+y*y,r=sqrtf(d),a=atan2f(y,x);
            float ray=.26f+.2f*sin(17*a+6*roll+.28f*r)+.17f*sin(26*a-5*roll-r)+.29f*sin(11*a-3*roll+.49f*r)+.13f*cos(49*a+2*roll);
            float rays=ray*ray*ease(0,.6f,r)*ease(1.99f,.61f,r);
            V c=v(.009f,.017f,.061f);
            c+=v(.011f,.121f,.381f)*expf(-d*1.55f);
            c+=v(.014f,.182f,.44f)*expf(-1.6f*(sq(x+.55f*cos(roll*3))+sq(y+.49f)))*(.63f+.26f*hype);
            c+=v(.21f,.022f,.365f)*expf(-2*(sq(x-.72f*cos(roll*2.2f))+sq(y-.54f)))*(.79f+.11f*hype);
            c+=v(.088f,.216f,.54f)*rays*(.31f+.80f*hype);
            c+=v(.078f,.26f,.465f)*hype*expf(-d*1.5f);
            c+=v(1,.65f,.23f)*impact*(.54f+.56f*rays)*expf(-1.15f*d);
            c*=1-.59f*ease(.78f,1.93f,r);bg.at(i,j)=c;
        }
        for(int j=0;j<h;j++)for(int i=0;i<w;i++)at(i,j)=bg.sample(i*.2f,j*.2f);
        // Floating specks at three depths, including a few out-of-focus points of light.
        for(int i=1;i<1130;i++){
            float z=rnd(i+4700),a=TAU*rnd(i)+roll*(.35f+z);
            float r=45+1190*sqrtf(rnd(i+1200));
            V p=polar(a)*r+v(0,26*sinf(.9f*t+6*z)-17*t*z);
            float phase=3*t+33.2f*i,tw=sq(.54f+.46f*sinf(phase));
            V c=i%4==0?v(1,.64f,.21f):i%3==0?v(.41f,.79f,1):v(.61f,.43f,1);
            if(i%9==0) mote(p,5+12*z,c*(.11f+.088f*tw),8+13*z);
            else{
                float s=.35f+z*z*1.77f;
                mote(p,s,c*(.16f+.79f*tw));
                if(z>.87f)glow(p,12,c*tw*.3f);
                if(i%41==0)star(p,8+16*tw,c,tw*.67f);
            }
        }
    }
    void marble(Sprite b){
        if(b.opacity<.001f)return;
        V p=b.pos;float r=b.r;
        V base=rgb(paints[b.id]);
        glow(p,r*1.72f,base*(.52f*b.opacity));
        Lacquer material(b,t);
        float soft=b.blur*1.6f;
        float ir=1/r;
        if(soft>.95f){
            float k=min(S,2.75f/soft);int m=max(6,int((r+soft*3)*k)+1);
            Raster c(2*m+1,2*m+1);float u=1/(k*r);
            for(int j=-m;j<=m;j++)for(int i=-m;i<=m;i++){
                float x=i*u,y=j*u,d=x*x+y*y;
                if(d<1)c.at(m+i,m+j)=material.shade(x,y,sqrtf(1-d),u);
            }
            int n=max(1,int(.76f*soft*k));
            c.box(n);c.box(n);c.box(n);
            rect(p,r+3*soft,r+3*soft,[&](V& dst,float x,float y){
                float mask=ease(r+1.45f*soft,r-1.45f*soft,sqrtf(x*x+y*y));
                dst=dst*(1-b.opacity*mask)+c.sample(m+x*k,m+y*k)*(b.opacity*(1-.017f*soft));
            });
        }else{
            float px=inv*ir;
            rect(p,r+1,r+1,[&](V& dst,float x,float y){
                x*=ir;y*=ir;float d=x*x+y*y;
                if(d>1+px)return;
                float a=b.opacity*sat(.5f+(1-d)*(.5f/px));
                dst=mix(dst,material.shade(x,y,sqrtf(max(0.f,1-d)),px),a);
            });
        }
    }


    // Tapered metallic strokes. Each sample is interpolated on the projected spine.
    static V foil(float q,V tint,float spec){
        float band=ease(-1,-.68f,q)*ease(.97f,.07f,q);
        V c=tint*(.39f+.55f*band+.28f*spec);
        c+=mix(tint,white,.58f)*(1.19f*pulse(q,.15f,-.64f)+.74f*pulse(q,.14f,.71f));
        c+=mix(tint,white,.7f)*spec*.73f;
        return c;
    }
    void segment(V a,V b,float ra,float rb,V col,float alpha,bool metallic=false,float spec=0){
        V d=b-a;d.z=0;float l2=dot(d,d);
        if(l2<.0001f||alpha<.0001f)return;
        float il=1/sqrtf(l2),margin=max(ra,rb)+inv;
        V center=(a+b)*.5f;
        rect(center,.5f*abs(d.x)+margin,.5f*abs(d.y)+margin,[&](V& out,float x,float y){
            float s=.5f+(x*d.x+y*d.y)/l2;
            if(s<0||s>=1)return;
            float u=(x*d.y-y*d.x)*il,r=mix(ra,rb,s);
            float k=sat((r-abs(u))*S+.5f)*min(1.f,2*r*S)*alpha;
            if(k<.001f)return;
            if(metallic)out=mix(out,foil(u/r,col,spec),k);
            else out+=col*k;
        });
    }
    // Cross sections perpendicular to the shared tangent avoid cracks between consecutive pieces.
    void strip(V a,V b,V A,V B,float ra,float rb,V c,float power,bool metal,float shine){
        V d=b-a;d.z=0;
        float l=len(d);if(l<.05f||power<=.00001f)return;
        V q=d/l; A.z=B.z=0;
        if(dot(q,A)<.55f||dot(q,B)<.55f){
            segment(a,b,ra,rb,c,power,metal,shine);
            return;
        }
        V mid=(a+b)*.5f;float m=1.6f*max(ra,rb)+inv;
        rect(mid,.5f*abs(d.x)+m,.5f*abs(d.y)+m,[&](V& dst,float x,float y){
            V local=v(x,y);
            float left=dot(local+.5f*d,A),right=dot(.5f*d-local,B);
            if(left<0||right<=0)return;
            float k=left/(left+right),r=mix(ra,rb,k);
            float u=x*q.y-y*q.x;
            float mask=sat((r-abs(u))*S+.5f)*min(1.f,r*S*2)*power;
            if(mask<.0001f)return;
            if(metal)dst=mix(dst,foil(u/r,c,shine),mask);
            else dst+=c*mask;
        });
    }
    void sweep(float radius,float squeeze,float tilt,float angle,float arc,V offset,V color,float weight,float power,bool solid,bool beads){
        if(power<.003f)return;
        int count=max(80,int(113*arc));
        V X=polar(tilt),Y=v(-X.y,X.x);
        V prev{},tan0{};float last=0;
        for(int i=0;i<=count;i++){
            float u=i/float(count),a=angle+arc*u;
            float z=sinf(a),k=1/(1-.14f*z);
            V p=offset+(X*cosf(a)+Y*(squeeze*z))*(radius*k);
            V tan1=unit(X*(.14f-z)+Y*(squeeze*cosf(a)));
            float taper=sqrtf(sat(5*u)*sat(5-5*u)),r=.03f+weight*taper*(1+.38f*z);
            float spec=powf(.5f+.5f*sinf(8*a-4.3f*t),6);
            if(i){
                strip(prev,p,tan0,tan1,last,r,color,power*(solid?1:(.35f+.55f*spec)),solid,spec);
                if(beads&&i%4==0){
                    V point=p+(X*cosf(a)+Y*(z/squeeze))*(weight*1.6f);
                    mote(point,1.2f+1.35f*spec,color*power*(1+spec)*taper);
                    if(spec>.74f)glow(point,15,color*power*.48f);
                }
            }
            prev=p;last=r;tan0=tan1;
        }
    }
    void rings(){
        float turn=ease(2.55f,4.32f,t),final=ease(5.18f,7.64f,t);
        float amp=1-.79f*final;
        float tilt=-.47f+.21f*sinf(3*t)-1.12f*turn+4.29f*ease(3.57f,5.13f,t)+.19f*(t-5);
        float flatten=.47f+.13f*sinf(3*t)+.44f*turn-.18f*final;
        float R=648+65*cosf(t*3.4f)-136*turn-148*ease(4.39f,5.035f,t)+246*ease(5.04f,5.58f,t);
        float theta=.84f+1.6f*t+1.3f*turn+1.2f*ease(4.64f,5.22f,t);
        V o=v(38*cosf(4*t),-87+48*sinf(t*2))*(1-turn);
        for(int i=0;i<2;i++){
            float a=theta+i*PI;
            sweep(R,flatten,tilt,a,2.91f,o,gold,7.4f,amp,true,true);
            sweep(R-23,flatten,tilt,a-.14f,2.65f,o,gold,1.4f,amp*1.14f,false,false);
            sweep(R+43,flatten,tilt,a+.38f,1.76f,o,cyan,3.75f,amp*1.85f,false,false);
            sweep(R+57,flatten,tilt,a+.12f,2.41f,o,v(.16f,.33f,1),1.27f,amp,false,false);
            V p=o+spin(v(cosf(a+2.6f),sinf(a+2.6f)*flatten),tilt)*R/(1-.14f*sinf(a+2.6f));
            star(p,42+21*sinf(t*7),v(1,.73f,.28f),amp);
            glow(p,217,gold*.37f*amp);
        }
        float roll=.46f+.06f*t+.21f*sinf(t*3);
        sweep(814,.582f,roll,-t*.92f,4.81f,v(0,67),v(.085f,.37f,1),3.6f,.76f*amp,false,true);
        sweep(847,.582f,roll,-t*.92f+.2f,4.01f,v(0,67),v(.47f,.13f,1),1.5f,.74f*amp,false,false);
        sweep(883,.582f,roll,-t*.92f+.4f,3.86f,v(0,67),v(.08f,.4f,1),12,.15f*amp,false,false);
    }
    void silk(int id){
        float f=ease(3.78f,4.24f,t);
        if(t>5.09f||t<.1f)return;
        float amp=ease(.08f,.62f,t)*ease(5.09f,4.74f,t);
        V color=rgb(paints[id]);
        array<V,77> path;
        for(int i=-1;i<=75;i++){
            float k=i/74.f,tp=t-(1-k)*(.379f+.125f*f);
            Sprite obj=ball(id,tp);
            path[i+1]=obj.pos+polar(6.6f*tp+id*4.f)*(obj.r*.63f*(1-k));
            path[i+1].z=0;
        }
        V tan0=unit(path[2]-path[0]);
        float last=.01f;
        for(int i=1;i<=74;i++){
            V p=path[i+1],prev=path[i],tan1=unit(path[i+2]-path[i]);
            float k=i/74.f,r=.01f+(2.f+25.f*k)*ease(0,.41f,k);
            float alpha=amp*k*ease(.0f,4.f,len(p-prev));
            strip(prev,p,tan0,tan1,last,r,color,.57f*alpha,false,0);
            strip(prev,p,tan0,tan1,last*.24f,r*.24f,mix(color,white,.33f),.94f*alpha,false,0);
            if(i%2==0)glow(p,r*2.48f+3,color*(.125f*alpha));
            if(i%3==0)mote(p+polar(i*1.04f+t)*22,1.6f,hotColor(id)*alpha);
            tan0=tan1;last=r;
        }
    }
    V hotColor(int id){return mix(rgb(paints[id]),white,.34f);}
    void burst(float hit,float power){
        float dt=t-hit;
        if(dt<0||dt>1.43f)return;
        float window=ease(0,.048f,dt)*ease(1.43f,.09f,dt)*power;
        for(int i=1;i<230;i++){
            float speed=250+930*rnd(i+490);
            float theta=rnd(i*3)*TAU;
            V dir=polar(theta),c=i%4==1?v(.52f,.8f,1):mix(gold,white,rnd(i)*.55f);
            float d=180+speed*dt/(1+dt*.58f),l=min(dt*speed,3+speed*.125f*ease(1.2f,0,dt));
            V p=dir*d;
            segment(p-dir*l,p,.17f,.7f+1.58f*rnd(i+227),c,window*.81f);
            if(i%4==0)glow(p,19,c*(.52f*window));
        }
        float f=ease(.67f,0,dt);
        if(f>0){
            float r=172+1380*(1-expf(-dt*2.4f));
            sweep(r,1,0,0,TAU,v(0,0),v(1,.68f,.19f),4,window*1.9f*f,false,false);
        }
    }
    void lightType(){
        if(t<4.816f||t>5.268f)return;
        float scale=popScale(t);
        V center=iconCenter(t)+v(0,42)*scale;
        float rise=ease(4.86f,5.036f,t),fade=ease(5.262f,5.143f,t);
        rect(center,355*scale,185*scale,[&](V& dst,float x,float y){
            float u=x/scale+512,y0=y/scale+554;
            V original=texture(u,y0);
            // Limit illumination to the four original glyphs, excluding the overlaid balls.
            auto oblong=[](float x,float y,float width,float height,float radius){
                float dx=abs(x)-width+radius,dy=abs(y)-height+radius;
                float d=sqrtf(sq(max(dx,0.f))+sq(max(dy,0.f)))+min(max(dx,dy),0.f)-radius;
                return ease(4,-4,d);
            };
            float xL=u-245-.098f*(y0-554),yL=y0-554+.098f*(u-245);
            float xT=u-572-.082f*(y0-553),yT=y0-553+.082f*(u-572);
            float xO=u-420-.061f*(y0-556),yO=y0-556+.061f*(u-420);
            float last=oblong(u-748,y0-552,105,156,96)*(1-oblong(u-747,y0-555,34,85,34));
            float first=oblong(xO,yO,104,164,95);
            float left=max(oblong(xL,yL-6,53,161,44),oblong(xL-55,yL-117,99,53,39));
            float top=max(oblong(xT,yT+113,104,52,32),oblong(xT,yT,50,159,38));
            float lit=max(max(top,last),max(left,first));
            if(u>735&&u<795&&y0>518&&y0<605){
                lit=max(lit,ease(.91f,.98f,original.x)*ease(.79f,.852f,original.y));
            }
            for(int k=3;k<10;k++){
                V c=brand[k];
                lit*=ease(.93f,1.14f,(sq(u-c.x)+sq(y0-c.y))/sq(c.z));
            }
            float a=ease(-.186f,.09f,rise-(x/scale+362)/721)*fade;
            a*=ease(371,400,y0)*ease(736,711,y0)*ease(4.81f,4.865f,t);
            dst=mix(dst,original*1.14f+v(.20f,.12f,.12f),a*lit);
        });
    }
    void plaque(){
        float appear=showLogo(t);
        if(appear<=0)return;
        V pos=iconCenter(t);
        float s=popScale(t)*(.907f+.093f*ease(5.034f,5.163f,t));
        float shine=ease(5.65f,6.61f,t);
        float flick=ease(5.55f,5.86f,t)*ease(6.69f,6.33f,t);
        float impact=pulse(5.154f,.063f,t);
        float angle=t*.64f;
        glow(pos,897.f*s,gold*(.39f*appear));
        glow(pos+v(0,418)*s,616*s,v(.1f,.49f,1)*(.54f*appear),127*s);
        rect(pos,s*493,s*515,[&](V& dst,float x,float y){
            x/=s;y/=s;
            float qx=abs(x)-329,qy=abs(y)-327;
            float d=sqrtf(sq(max(qx,0.f))+sq(max(qy,0.f)))+min(max(qx,qy),0.f)-130;
            float d2=sqrtf(sq(max(qx,0.f))+sq(max(qy-12,0.f)))+min(max(qx,qy-12),0.f)-130;
            float dist=min(d,d2);
            if(dist>25)return;
            float a=atan2f(y,x),spark=sq(sq(.5f+.5f*cosf(7*a-angle*3)));
            float edge= .072f+.58f*spark+.22f*ease(393,-315,y);
            V metal=v(.504f,.187f,.003f)+v(.57f,.47f,.20f)*edge;
            metal+=v(.8f,.57f,.23f)*(pulse(dist,2.35f,-4)+.7f*pulse(dist,1.89f,1)+.4f*pulse(d,3.f,1));
            metal+=white*sq(spark)*.59f;
            V c=metal;
            if(d<4){
                V ico=texture(x+512,y+512);
                float sweep=x+.443f*y+800-shine*1600;
                ico+=white*(flick*(.21f*pulse(sweep,108,0)+.105f*pulse(sweep,34,-149)));
                ico+=v(1,.93f,.58f)*impact*.45f;
                c=mix(ico,metal,ease(-4.1f,-.8f,d));
            }
            float k=appear*ease(4+inv/s,4-inv/s,dist);
            dst=mix(dst,c,k);
            dst+=v(1,.71f,.24f)*(appear*pulse(dist,7.f,6)*(.14f+.22f*edge));
        });
        float tw=pulse(t,.135f,6.29f)+.42f*pulse(t,.2f,7.51f);
        if(tw>.004f)star(pos+v(435,-399)*s,94,v(1,.877f,.51f),1.82f*tw);
        float tw2=pulse(t,.135f,5.85f)+.48f*pulse(t,.2f,6.96f);
        if(tw2>.004f)star(pos+v(-448,380)*s,67,v(1,.83f,.39f),tw2*1.47f);
    }


    void accent(int id){
        const float cue[]={.43f,1.50f,2.50f};
        float dt=t-cue[id];
        if(dt<-.16f||dt>.86f)return;
        float sparkle=pulse(.032f,.088f,dt);
        Sprite sphere=ball(id,t);
        V c=sphere.pos;
        V p=c+polar(-.978f+dt*1.37f)*sphere.r*.961f;
        star(p,98.f,v(1,.88f,.69f),sparkle*1.37f);
        glow(p,242,hotColor(id)*(.26f*sparkle));
        float power=ease(-.03f,.039f,dt)*ease(.81f,.084f,dt);
        Sprite hit=ball(id,cue[id]);V origin=hit.pos;
        for(int i=1;i<=91;i++){
            float angle=TAU*rnd(i+192*id),z=rnd(i*93+17);
            V dir=polar(angle),l=origin+dir*(4+hit.r+dt*(139+z*490));
            V color=i%3==0?mix(white,gold,.72f):hotColor(id);
            segment(l-dir*dt*54,l,.4f,1+1.3f*z,color,power*.72f);
            if(z>.67f)star(l,29*z,color,power*.6f);
        }
    }
    void celebration(){
        if(t<5.055f)return;
        float u=t-5.055f;
        for(int i=1;i<320;i++){
            float age=u-.21f*rnd(i+954);if(age<=0)continue;
            float a=rnd(i)*TAU,d=182+(230+rnd(i+585)*1280)*(1-expf(-age*1.78f));
            float depth=rnd(i+2781);
            V p=polar(a)*d+v(31*sinf(4*age+i),age*(age*(95+depth*78)-174));
            float outside=ease(370,474,max(abs(p.x),abs(p.y)));
            float power=ease(0,.08f,age)*ease(3.5f,1.32f,age)*outside;
            if(power<.01f)continue;
            float r=(3+depth*depth*16)*(.8f+.21f*cosf(5*t+i));
            V c=i%6==0?cyan:i%6==1?pink:i%6==2?rgb(0x864aff):gold;
            float spin=i+age*(2+rnd(i+349)*7),flip=cosf(spin*1.5f);
            if(i%8==0){
                float sx=.19f+.81f*abs(flip);
                rect(p,r,r,[&](V &out,float x,float y){
                    V local=::spin(v(x,y),-spin);
                    local.x/=sx;
                    float b=fmodf(atan2f(local.y,local.x)+TAU*2,TAU/5)-PI/5;
                    float bound=.467f/(cosf(b)-.746f*abs(sinf(b)));
                    float mask=sat(.5f+(bound*r-len(local))*S);
                    V light=gold*(.94f+.26f*flip)+white*(.55f*max(0.f,-local.y/r)+.31f*sq(flip));
                    out=mix(out,light,mask*power);
                });
                if(flip>.92f)star(p,r*1.83f,v(1,.78f,.33f),power*ramp(.92f,.999f,flip));
            }else if(i%11==0){
                V prev{};
                for(int j=0;j<=36;j++){
                    float k=j/36.f-.5f;
                    V q=p+::spin(v(sinf(k*12+spin)*r*.72f,6.8f*r*k),spin*.22f);
                    if(j)segment(prev,q,r*.144f,r*.14f,c,power,true,sq(cosf(k*6+spin)));
                    prev=q;
                }
            }else{
                V along=polar(spin)*r;
                float thickness=r*(.093f+.39f*abs(flip));
                segment(p-along,p+along,thickness,thickness,c,power,true,sq(flip)*.68f);
            }
        }
    }
    // Multiscale optical bloom and subpixel dither.
    void finish(U* bytes){
        constexpr int B=4;Raster bloom(w/B+2,h/B+2);
        for(int j=0;j<h/B;j++)for(int i=0;i<w/B;i++){
            V sum={};
            for(int y=j*B;y<(j+1)*B;y++)for(int x=i*B;x<(i+1)*B;x++){
                V c=at(x,y);float l=.29f*c.x+.53f*c.y+.18f*c.z;
                sum+=c*(sat((l-.68f)*1.87f)*(.28f+.71f*sat(l-.86f)));
            }
            bloom.at(i,j)=sum/float(B*B);
        }
        int rad=max(1,int(2.16f*S));bloom.box(rad);bloom.box(rad);
        Raster spread=bloom;
        spread.box(rad*4);spread.box(rad*5);
        float flash=pulse(5.145f,.077f,t);
        for(int j=0;j<h;j++)for(int i=0;i<w;i++){
            V c=at(i,j)+bloom.sample(.25f*i,.25f*j)*.15f+spread.sample(.25f*i,.25f*j)*.225f;
            c+=v(1,.77f,.48f)*(.169f*flash);
            float noise=(rnd(i+1135*j+int(t*60)*310047)-.5f)*1.38f;
            for(int k=0;k<3;k++){
                float u=c[k];
                if(u>.89f)u=1-.11f/(1+9.09f*(u-.89f));
                bytes[(j*w+i)*3+k]=U(clamp(u*255+.5f+noise,0.f,255.f));
            }
        }
    }
    void draw(U* frame){
        backdrop();rings();
        if(t<5.32f)for(int i=0;i<3;i++)silk(i);
        burst(3.47f,.69f);burst(5.074f,1.24f);
        plaque();
        lightType();
        if(t<5.30f){
            array<Sprite,10> balls;
            for(int i=0;i<10;i++)balls[i]=ball(i,t);
            sort(balls.begin(),balls.end(),[](Sprite a,Sprite b){return a.pos.z<b.pos.z;});
            for(Sprite b:balls)marble(b);
        }
        for(int i=0;i<3;i++)accent(i);
        celebration();
        finish(frame);
    }
};
int main(int argc,char** argv){
    if(argc<7){fprintf(stderr,"motion logo.rgba W H first last step [workers] [samples] [safe-side]\n");return 1;}
    FILE* input=fopen(argv[1],"rb");if(!input||fread(logo,1,sizeof logo,input)!=sizeof logo)return 2;
    fclose(input);for(int i=0;i<10;i++)ink[i].load(i);
    int W=atoi(argv[2]),H=atoi(argv[3]),first=atoi(argv[4]),last=atoi(argv[5]),step=atoi(argv[6]),nt=argc>7?atoi(argv[7]):5;
    if(W<128||H<128||step<1||last<first||nt<=0)return 1;
    atomic<int> next{first};int ready=first;mutex m;condition_variable cv;
    auto render=[&](){
        const int safe=argc>9?clamp(atoi(argv[9]),128,min(W,H)):min(W,H);
        const int samples=clamp(argc>8?atoi(argv[8]):1,1,9);
        vector<U> raw(size_t(W)*H*3);
        vector<uint16_t> sum(samples>1?raw.size():0);
        for(int i=next.fetch_add(step);i<=last;i=next.fetch_add(step)){
            // Temporal supersampling with a short shutter and subpixel spatial jitter.
            float time=i/60.f;
            int n=(time>5.85f||time<.035f)?min(2,samples):samples;
            if(n>1)fill(sum.begin(),sum.end(),0);
            for(int s=0;s<n;s++){
                float delta=((s+.5f)/n-.5f)*.395f;
                Stage scene(W,H,time+delta/60.f,safe);
                if(n>1)scene.mid+=v((s+.5f)/n-.5f,((s*(n-1))%n+.5f)/n-.5f);
                scene.draw(raw.data());
                if(n>1)for(size_t k=0;k<raw.size();k++)sum[k]+=raw[k];
            }
            if(n>1)for(size_t k=0;k<raw.size();k++)raw[k]=U((sum[k]+n/2)/n);
            unique_lock<mutex> guard(m);cv.wait(guard,[&]{return i==ready;});
            if(fwrite(raw.data(),1,raw.size(),stdout)!=raw.size())exit(3);
            if(i%30==0)fprintf(stderr,"%d / %d\n",i,last);
            ready+=step;guard.unlock();cv.notify_all();
        }
    };
    vector<thread> pool;for(int n=0;n<nt;n++)pool.emplace_back(render);
    for(auto& worker:pool)worker.join();
}
