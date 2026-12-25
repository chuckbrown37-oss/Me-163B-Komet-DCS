// The aircraft stands or slides on its skid with a small bank, and a wing drops. Compile against either version of me163_ground.h.
#include <cstdio>
#include <cmath>
#include <algorithm>
#include <initializer_list>
#include "me163_core.h"
#include "me163_ground.h"
using namespace me163;
int main(){
 for(double v0:{0.,8.}) for(int side:{-1,1}) for(double bank0:{2.,8.}){
  SkidGear s; double q0=cos(side*bank0*RAD/2),q1=sin(side*bank0*RAD/2),q2=0,q3=0; Vec3 v{v0,0,0},w,P{0,.93,0}; const double M=2100,dt=.002; const Vec3 I{2700,6500,4300};
  auto rot=[&](Vec3 a,bool inv){Vec3 u{q1,q2,q3};if(inv)u=u*-1;Vec3 k=cross(u,a)*2;return a+k*q0+cross(u,k);};
  double touch=-1,maxRate=0,peakAcc=0,after=0,minTip=9,bankEnd=0,minH=9,first=0,lateRate=0; 
  for(double t=0;t<20;t+=dt){ GroundState g{}; g.up=rot({0,1,0},true); g.height=P.y; g.v=rot(v,true); g.w=w;
   s.step(g,{0,0,0},1.0,true);
   Vec3 f=s.force,m=s.moment; m=m+Vec3{-1500*w.x,-3000*w.y,-3000*w.z};
   if(s.tipContact&&touch<0){touch=t;first=asin(clamp(g.up.z,-1,1))/RAD;}
   v+=(rot(f,false)*(1/M)+Vec3{0,-9.81,0})*dt; P+=v*dt;
   w+=Vec3{(m.x-(I.z-I.y)*w.y*w.z)/I.x,(m.y-(I.x-I.z)*w.z*w.x)/I.y,(m.z-(I.y-I.x)*w.x*w.y)/I.z}*dt;
   double a=q0,b=q1,c=q2,d=q3; q0+=.5*dt*(-b*w.x-c*w.y-d*w.z);q1+=.5*dt*(a*w.x+c*w.z-d*w.y);q2+=.5*dt*(a*w.y-b*w.z+d*w.x);q3+=.5*dt*(a*w.z+b*w.y-c*w.x);
   double n=sqrt(q0*q0+q1*q1+q2*q2+q3*q3);q0/=n;q1/=n;q2/=n;q3/=n;
   if(touch>=0){maxRate=std::max(maxRate,fabs(w.x));peakAcc=std::max(peakAcc,fabs(m.x)/I.x);}
   Vec3 u=rot({0,1,0},true); for(int e:{-1,1}) minTip=std::min(minTip,P.y+-1.24*u.x+.057*u.y+e*4.60*u.z);
   minH=std::min(minH,P.y); bankEnd=asin(clamp(u.z,-1,1))/RAD; if(t>15)lateRate=std::max(lateRate,sqrt(w.x*w.x+w.y*w.y+w.z*w.z)+sqrt(v.x*v.x+v.y*v.y+v.z*v.z)); }
  printf("speed %.0f m/s, start bank %3.0f: wing touches at %.2f s, bank then %.2f, at rest %.2f deg; roll rate after touching %.1f deg/s, hardest roll push %.1f rad/s2; lowest tip height %+.3f m; still moving at the end %.4f; at rest bump %+.3f m, tip %+.3f m\n",v0,side*bank0,touch,first,bankEnd,maxRate/RAD,peakAcc,minTip,lateRate,P.y+rot({-1.236,-.005,side*4.42},false).y,P.y+rot({-1.24,.057,side*4.60},false).y);
 } }
