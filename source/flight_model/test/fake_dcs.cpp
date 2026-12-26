// Loads the real DLL the way DCS does and flies it: takeoff, dolly drop, climb, glide, skid landing.
#define NOMINMAX
#include <windows.h>
#include <cstdio>
#include <cstdlib>
#include <wHumanCustomPhysicsAPI.h>
#include "../src/me163_core.h"
using namespace me163;
template <class F> static F get(HMODULE d,const char*n){F f=(F)(void*)GetProcAddress(d,n);if(!f){printf("MISSING %s\n",n);exit(1);}return f;}
static const double DH=getenv("DH")?atof(getenv("DH")):0;
int main(int argc,char**argv){
 int sign=argc>1?atoi(argv[1]):-1;      // what a removal looks like to this fake DCS: -1 negative delta removes
 bool fuelIn=argc>2?atoi(argv[2]):1; double sinkTarget=argc>3?atof(argv[3]):1.0;
 HMODULE d=LoadLibraryA("build\\Me163FM.dll");if(!d){printf("load failed %lu\n",GetLastError());return 1;}
 auto force=get<PFN_FORCE_SOURCE>(d,"ed_fm_add_local_force");auto mom=get<PFN_MOMENT_SOURCE>(d,"ed_fm_add_local_moment");
 auto sim=get<PFN_SIMULATE>(d,"ed_fm_simulate");auto atm=get<PFN_SET_ATMOSPHERE>(d,"ed_fm_set_atmosphere");auto surf=get<PFN_SET_SURFACE>(d,"ed_fm_set_surface");
 auto ms=get<PFN_CURRENT_MASS_STATE>(d,"ed_fm_set_current_mass_state");auto cs=get<PFN_CURRENT_STATE>(d,"ed_fm_set_current_state");auto cb=get<PFN_CURRENT_STATE_BODY_AXIS>(d,"ed_fm_set_current_state_body_axis");
 auto cmd=get<PFN_SET_COMMAND>(d,"ed_fm_set_command");auto chg=get<PFN_CHANGE_MASS>(d,"ed_fm_change_mass");auto fuel=get<PFN_SET_INTERNAL_FUEL>(d,"ed_fm_set_internal_fuel");auto gfuel=get<PFN_GET_INTERNAL_FUEL>(d,"ed_fm_get_internal_fuel");
 auto par=get<PFN_GET_PARAM>(d,"ed_fm_get_param");auto args=get<PFN_SET_DRAW_ARGS_V2>(d,"ed_fm_set_draw_args_v2");auto fb=get<PFN_FM_SUSPENSION_FEEDBACK>(d,"ed_fm_suspension_feedback");
 get<PFN_CONFIGURE>(d,"ed_fm_configure")(argc>4?argv[4]:"C:\\t\\DCS\\Mods\\aircraft\\Me-163B\\FM\\config.lua");
 auto pop=get<PFN_FM_POP_SIMULATION_EVENT>(d,"ed_fm_pop_simulation_event");auto rep_=get<void(*)()>(d,"ed_fm_repair");auto nr=get<bool(*)()>(d,"ed_fm_need_to_be_repaired");auto imm=get<void(*)(bool)>(d,"ed_fm_set_immortal");if(getenv("IMMORTAL"))imm(true);int dmg=0,fires=0;double slamAt=getenv("SLAM")?atof(getenv("SLAM")):-1;
 fuel(2020);get<PFN_HOT_START>(d,"ed_fm_hot_start")();
 double M=1905+80+220+(fuelIn?2020:0);Vec3 cg{0,0,0};double dt=.006,t=0;
 double q0=1,q1=0,q2=0,q3=0;Vec3 v{0,0,0},w,P{0,1.0,0};float a[500]={};
 int phase=0;double trim=0,sumT=0,maxAlt=0,tdV=0,tdS=0,stopX=0,maxR=0;double lastPrint=-1;bool dropped=false,down=false;
 auto rot=[&](Vec3 a,bool inv){Vec3 u{q1,q2,q3};if(inv)u=u*-1;Vec3 k=cross(u,a)*2;return a+k*q0+cross(u,k);};
 const Vec3 wp[3]={{-3.195,-.894,0},{.27,-1.075,-.4875},{.27,-1.075,.4875}};double last[3]={};
 // PULSE=km/h: a half-pedal push of 0.4 s at that speed, no other pedal use for 2 s. LAG=1: a pilot who reacts 0.25 s late.
 double pulseT=-1,hist[64]={};int hi=0;double pk=0,h0=0;bool rep=false;
 auto pedal=[&](double V,double t,double wy,int ph){hist[hi=(hi+1)%64]=wy;if(ph!=0&&ph!=4)return 0.;
  if(ph==0&&getenv("PULSE")){if(pulseT<0&&V*3.6>atof(getenv("PULSE"))){pulseT=t;h0=atan2(-2*(q1*q3-q0*q2),1-2*(q2*q2+q3*q3));}
   if(pulseT>=0&&t-pulseT<2){pk=std::max(pk,fabs(wy));static double l2=0;if(getenv("PT")&&t-l2>.1&&t-pulseT<1){l2=t;printf("   p+%.2f yawrate%.2f wheel%.2f\n",t-pulseT,wy/RAD,par(ED_FM_SUSPENSION_0_WHEEL_YAW)/RAD);}return t-pulseT<.4?.5:0.;}
   if(pulseT>=0&&!rep){rep=true;double h=atan2(-2*(q1*q3-q0*q2),1-2*(q2*q2+q3*q3));printf("pulse: peak yaw rate %.1f deg/s, heading change after 2 s %.1f deg\n",pk/RAD,fabs(h-h0)/RAD);}}
  double g=getenv("GAIN")?atof(getenv("GAIN")):6;return clamp(g*(getenv("LAG")?hist[(hi+64-41)%64]:wy),-1,1);};
 double wpk=0;
 while(t<(phase==0?60:900)){
  double T=288.15-.0065*std::min(P.y,11000.),p=101325*pow(T/288.15,5.2559);
  Vec3 vb=rot(v,true);Vec3 X=rot({1,0,0},false),Y=rot({0,1,0},false),Z=rot({0,0,1},false);double pit=asin(clamp(X.y,-1,1)),rol=atan2(-Z.y,Y.y);
  atm(P.y,T,sqrt(1.4*287.05*T),p/287.05/T,p,0,0,0);surf(0,0,0,0,1,0);
  double Ix=2900+.4*(M-2200),Iy=6500+.35*(M-2200),Iz=4400+.3*(M-2200);
  ms(M,cg.x,cg.y,cg.z,Ix,Iy,Iz);cs(0,0,0,v.x,v.y,v.z,P.x,P.y,P.z,0,0,0,0,0,0,q1,q2,q3,q0);
  cb(0,0,0,vb.x,vb.y,vb.z,0,0,0,0,0,0,w.x,w.y,w.z,0,pit,rol,0,0);
  double V=sqrt(v.x*v.x+v.y*v.y+v.z*v.z);
  // pilot
  double want=0,el;
  if(phase==1&&getenv("ROLLONLY"))break;if(phase==0){static bool air=false;if(!air&&P.y>1.25){air=true;printf("t%.1f airborne %.0f km/h x %.0f pitch %.1f\n",t,V*3.6,P.x,pit/RAD);}cmd(2004,-1);want=V>65?.13:.09;if(P.y>12){cmd(getenv("BUTTON")?10163:68,0);phase=1;dropped=true;printf("t%.1f dolly drop at %.0f km/h, h %.1f, x %.0f m\n",t,V*3.6,P.y,P.x);}}
  else if(phase==1){want=V>150?.75:.10;if(P.y>3000){cmd(2004,1);cmd(310,0);if(!getenv("BUTTON"))cmd(431,0);phase=2;printf("t%.1f motor off at %.0f m, fuel %.0f, mass %.0f\n",t,P.y,gfuel(),M);}}
  else if(phase==2){double Vt=getenv("VT")?atof(getenv("VT"))/3.6:P.y>300?75:66;want=clamp(-.12+.012*(V-Vt),-.5,.3);if(P.y<14)phase=3;}
  else if(phase==3){double vs=-sinkTarget-.12*std::max(0.,P.y-1.-DH);want=clamp(pit+ .10*(vs-v.y),-.1,.22);}
  else want=0;if(getenv("DIVEIN")&&phase>=3)want=-atof(getenv("DIVEIN"))*RAD;
  double e=want-pit;trim=clamp(trim+dt*.5*e,-.8,.8);el=clamp(3*e-1.3*w.z+trim,-1,1);if(phase==4&&getenv("NTRIM")){static int k=0;if(k<atoi(getenv("NTRIM"))){++k;cmd(96,0);}}if(phase==4)el=getenv("HOLD")?atof(getenv("HOLD")):0;if(phase==0&&P.y<1.15){el=getenv("ROTATE")&&V>atof(getenv("ROTATE"))/3.6?.5:0;trim=.1;}if(phase==0&&t<.1&&getenv("FLAPS"))cmd(145,0);if(phase==1&&P.y>60&&getenv("FLAPS"))cmd(146,0);
  cmd(2001,(float)el);cmd(2002,(float)clamp(-1.5*rol-.5*w.x,-1,1));cmd(2003,(float)pedal(V,t,w.y,phase));
  if(getenv("KICK")&&t>8&&t<8.006)w.y+=.05;if(getenv("GUST")&&phase==0){static double g=0;static unsigned r=7;if(t>g){g=t+1.1;r=r*1103515245u+12345u;w.y+=(((r>>16)&1023)/1023.-.5)*.24;w.x+=(((r>>8)&1023)/1023.-.5)*.1;}}
  sim(dt);if(phase==0&&getenv("YT")){static double l=0;if(t-l>.5){l=t;printf("  y t%.1f V%.0f pit%.1f rol%.1f yawrate%.2f slip%.1f z%.1f wheel%.2f tail? h%.2f\n",t,V*3.6,pit/RAD,rol/RAD,w.y/RAD,atan2(vb.z,vb.x)/RAD,P.z,par(ED_FM_SUSPENSION_0_WHEEL_YAW)/RAD,P.y);}}if(phase==0&&t>10&&P.y<1.15)wpk=std::max(wpk,fabs(w.y));
  if(getenv("GUNS")&&phase==1&&P.y>300){static double t0=t,next[2]={0,.04};static int shot=0;double u=t-t0;if((u>3&&u<4)||(u>6&&u<7))for(int i=0;i<2;i++)if(u>=next[i]){next[i]=u+60./660;M-=.58;++shot;if(atoi(getenv("GUNS"))==1)v=v+X*(-190./M);}
   static double pr=-1;if(u>2.9&&u<7.6&&t-pr>.5){pr=t;printf("  guns u%.1f shots %d V%.1f pitch%.2f yawrate%.3f M%.1f\n",u,shot,V*3.6,pit/RAD,w.y/RAD,M);}}
  double m;Vec3 pos,I;while(chg(m,pos.x,pos.y,pos.z,I.x,I.y,I.z)){double real=sign<0?m:-m;Vec3 s=cg*M+pos*real;M+=real;cg=s*(1/M);}
  double tailN=0;Vec3 F,Q,at;force(F.x,F.y,F.z,at.x,at.y,at.z);mom(Q.x,Q.y,Q.z);Q+=cross(at-cg,F);
  for(int i=0;i<3;i++){double ext=par(ED_FM_SUSPENSION_0_GEAR_POST_STATE+10*i);ed_fm_suspension_info inf{};if(ext>.9&&!getenv("NOWHEELS")){double dep=-(P.y+rot(wp[i],false).y);if(dep>0){Vec3 u=v+rot(cross(w,wp[i]-cg),false);static const double tk=getenv("TK")?atof(getenv("TK")):200e3,tc=getenv("TC")?atof(getenv("TC")):5e3;double k=i?300e3:tk,n=std::max(0.,k*dep-(i?14e3:tc)*u.y);Vec3 h=rot(u,true);double yaw=i?0:(getenv("NOSTEER")?0:-1*par(ED_FM_SUSPENSION_0_WHEEL_YAW));double lat=h.z*cos(yaw)-h.x*sin(yaw);Vec3 f{-.03*n*tanh(h.x),0,-.8*n*tanh(atan2(lat,fabs(h.x)+1)/(getenv("TYRE")?atof(getenv("TYRE"))*RAD:5*RAD))};Vec3 g=rot({0,n,0},true)+f;F+=g;Q+=cross(wp[i]-cg,g);if(!i)tailN=n;inf.acting_force[1]=n;inf.wheel_speed_X=h.x;}}fb(i,&inf);}
  args(a,500);
  {ed_fm_simulation_event e;while(pop(e)){if(e.event_type==ED_FM_EVENT_STRUCTURE_DAMAGE){++dmg;if(getenv("EV"))printf("   t%.2f event: element %.0f integrity %.2f\n",t,e.event_params[0],e.event_params[1]);}else if(e.event_type==ED_FM_EVENT_FIRE){++fires;printf("   t%.2f event: fire\n",t);}}}
  Vec3 wd=Q-cross(w,{Ix*w.x,Iy*w.y,Iz*w.z});w+=Vec3{wd.x/Ix,wd.y/Iy,wd.z/Iz}*dt;
  v+=(rot(F,false)*(1/M)+Vec3{0,-9.80665,0})*dt;P+=v*dt;
  double A=q0,B=q1,C=q2,D=q3;q0+=.5*dt*(-B*w.x-C*w.y-D*w.z);q1+=.5*dt*(A*w.x+C*w.z-D*w.y);q2+=.5*dt*(A*w.y-B*w.z+D*w.x);q3+=.5*dt*(A*w.z+B*w.y-C*w.x);double n=sqrt(q0*q0+q1*q1+q2*q2+q3*q3);q0/=n;q1/=n;q2/=n;q3/=n;
  t+=dt;maxAlt=std::max(maxAlt,P.y);
  if(!(V<1000)){printf("BLEW UP t%.1f\n",t);return 2;}
  if((phase==0||phase>=3)&&t-lastPrint>=4){lastPrint=t;printf("  t%.1f ph%d V%.0f km/h h%.2f pitch%.1f roll%.1f z%.1f el%.2f M%.0f cg%.3f fuel%.0f\n",t,phase,V*3.6,P.y,pit/RAD,rol/RAD,P.z,el,M,cg.x,gfuel());}
  if(phase==3&&!down&&P.y<.93+DH&&F.y>0){down=true;tdV=V;tdS=v.y;stopX=P.x;phase=4;printf("t%.1f skid touchdown %.0f km/h sink %.1f pitch %.1f\n",t,V*3.6,v.y,pit/RAD);}
  if(phase==4){static double lp=-1,lo=0,t0=t;lo=std::min(lo,pit);if(getenv("TRACE")&&t-lp>=(t-t0<.6?.03:.5)&&t-t0<3){lp=t;printf("   +%.2f V%.0f h%.2f vy%.1f pitch%.1f roll%.1f slip%.0f tail%.0f F%.0f M%.0f arg246 %.2f\n",t-t0,V*3.6,P.y,v.y,pit/RAD,rol/RAD,atan2(vb.z,vb.x)/RAD,tailN,F.y,Q.z,a[246]);}maxR=std::max(maxR,fabs(rol));if(V<.4){if(1){static const double r=.25,m=71.02*RAD,q=32.31*RAD;double A=m+a[246]*(q-m);Vec3 o{r*(sin(m)-sin(A)),r*(cos(m)-cos(A)),0};printf("at rest: pitch %.1f, argument 246 %.2f, visible skid above ground: front %+.3f m, rear %+.3f m\n",pit/RAD,a[246],P.y+rot(Vec3{.70,-.925,0}+o,false).y,P.y+rot(Vec3{-.20,-.915,0}+o,false).y);}printf("stopped after %.0f m, roll %.1f deg, h %.2f; args skid %.1f dolly %.1f\n",P.x-stopX,rol/RAD,P.y,a[3],a[5]);break;}}
 }
 printf("damage events %d, fires %d, needs repair %d, exploded mark %.0f",dmg,fires,(int)nr(),a[245]);rep_();printf(", after repair %d\n",(int)nr());
 double expect=1905+220+gfuel();printf("takeoff roll: highest yaw rate %.1f deg/s\n",wpk/RAD);printf("mass %.1f expected %.1f\n",M,expect);
 get<PFN_FM_RELEASE>(d,"ed_fm_release")();FreeLibrary(d);return 0;}
