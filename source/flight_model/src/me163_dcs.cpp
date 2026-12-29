// Me 163B external flight model: the layer between DCS World and me163_core.h.
// The API header is Eagle Dynamics' own: DCS World\API\include\FM. It is not part of this repository.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>

#define EXPORT_ED_FM_PHYSICS_IMP extern "C" __declspec(dllexport)
#include <wHumanCustomPhysicsAPI.h>
#include "me163_core.h"
#include "me163_ground.h"
#include "me163_dolly.h"
#include "me163_failures.h"

#define API EXPORT_ED_FM_PHYSICS_IMP
using namespace me163;

namespace {

// ---------------------------------------------------------------- cockpit parameters
class CockpitParams {
public:
    void set(int i, double value) {
        if (!ready_) connect();
        if (update_ && handle_[i]) update_(handle_[i], value);
    }
    enum { Turbine, Chamber, TStoff, CStoff, Dolly, Skid, EngineStateId, Throttle, Flaps, Canopy, StickPitch, StickRoll, Rudder, PitchTrim, Trigger, GunRounds, Notice, NoticeCount, RelightWait, CanopyAway, FlapKmh, FlapSide, FlapsGone, Upset, Count };
private:
    using GetHandle = void* (*)(const char*);
    using Update = void (*)(void*, double);
    void connect() {
        // CockpitBase.dll loads after the flight model, so keep looking until it is there.
        const HMODULE dll = GetModuleHandleW(L"CockpitBase.dll");
        if (!dll) return;
        const auto get = reinterpret_cast<GetHandle>(reinterpret_cast<void*>(GetProcAddress(dll, "ed_cockpit_get_parameter_handle")));
        update_ = reinterpret_cast<Update>(reinterpret_cast<void*>(GetProcAddress(dll, "ed_cockpit_update_parameter_with_number")));
        static const char* names[Count] = {"ME163_TURBINE_RPM", "ME163_CHAMBER_PRESSURE", "ME163_TSTOFF_KG", "ME163_CSTOFF_KG",
                                           "ME163_DOLLY", "ME163_SKID", "ME163_ENGINE_STATE", "ME163_THROTTLE", "ME163_FLAPS",
                                           "ME163_CANOPY", "ME163_STICK_PITCH", "ME163_STICK_ROLL", "ME163_RUDDER", "ME163_PITCH_TRIM",
                                           "ME163_TRIGGER", "ME163_GUN_ROUNDS", "ME163_NOTICE", "ME163_NOTICE_COUNT", "ME163_RELIGHT_WAIT", "ME163_CANOPY_AWAY",
                                           "ME163_FLAP_KMH", "ME163_FLAP_SIDE", "ME163_FLAPS_GONE", "ME163_UPSET"};
        if (get && update_) for (int i = 0; i < Count; ++i) handle_[i] = get(names[i]);
        ready_ = true;
    }
    bool ready_ = false;
    Update update_ = nullptr;
    void* handle_[Count] = {};
};

// ---------------------------------------------------------------- flight log
// Saved Games\DCS\Logs\Me163_flight.csv, ten lines a second. The previous flight is kept as Me163_flight_prev.csv.
class FlightLog {
public:
    ~FlightLog() { close(); }
    void setPath(const char* cfg) {
        std::string s = cfg ? cfg : "";
        for (char& c : s) if (c == '/') c = '\\';
        std::string low = s;
        for (char& c : low) c = static_cast<char>(tolower(static_cast<unsigned char>(c)));
        const size_t at = low.find("\\mods\\");
        if (at != std::string::npos && at > 2) dir_ = s.substr(0, at) + "\\Logs\\";
        else if (const char* home = getenv("USERPROFILE")) dir_ = std::string(home) + "\\Saved Games\\DCS\\Logs\\";
    }
    void open() {
        close();
        if (dir_.empty()) return;
        const std::string now = dir_ + "Me163_flight.csv", old = dir_ + "Me163_flight_prev.csv";
        MoveFileExA(now.c_str(), old.c_str(), MOVEFILE_REPLACE_EXISTING);
        file_ = fopen(now.c_str(), "w");
    }
    void close() { if (file_) fclose(file_); file_ = nullptr; }
    void note(const char* text) { if (file_) { fprintf(file_, "# %s\n", text); fflush(file_); } }
    FILE* file() { return file_; }
private:
    std::string dir_;
    FILE* file_ = nullptr;
};

struct MassPiece { double kg; Vec3 pos; };

// ---------------------------------------------------------------- everything about the player's aircraft
// DCS repeats a held trim key once per frame, so the trim moves by time, not by the number of repeats.
struct TrimSwitch {
    static constexpr double rate = 0.15;   // per second, of full travel each way
    double left = 0;                       // s still to run
    int direction = 0;

    void press(int d) { direction = d; left = 0.06; }
    void step(double dt, double& trim) {
        const double run = std::min(left, dt);
        trim = clamp(trim + direction * rate * run, -1, 1);
        left -= run;
    }
};

// The two cannon. DCS fires them; this only watches. A round weighs 0.58 kg, so shots show as mass that leaves without our asking.
// During the first shots the slowing of the aircraft is measured. If DCS turns out not to apply recoil, it is added here from then on.
struct GunWatch {
    static constexpr double roundMass = 0.58, impulse = 190;     // N s per round: 0.33 kg at 500 m/s plus the powder gas [est]
    static constexpr double height = 0.077;                      // m, gun axis above the model origin; the guns sit evenly left and right
    enum class Recoil { Unknown, ByDcs, Added };
    Recoil recoil = Recoil::Unknown;
    int rounds = 0, burst = 0, tested = 0;
    double own = 0;                 // kg we asked DCS to add since the last look
    double force = 0;               // N, backwards
    bool trigger = false;

    void step(double dt, double time, double mass, double vx, double cross, double fx, double upX) {
        if (lastMass > 0 && time > 3) {
            const double change = mass - lastMass - own;
            open = std::fabs(change) > 5 ? 0 : (open + change) * (1 - dt / 0.4);        // the dolly and refuelling are not shots
            if (open < -0.45) {
                const int n = std::max(1, static_cast<int>(std::lround(-open / roundMass)));
                open += n * roundMass;
                rounds += n; burst += n; sinceShot = 0;
                if (recoil == Recoil::Unknown) tested += n;
                if (recoil == Recoil::Added) left += n * impulse;
            }
            const double extra = (vx - lastV) / dt + cross - fx / mass + 9.80665 * upX;     // what our own forces do not explain
            if (sinceShot < 0.12) { if (recoil == Recoil::Unknown) felt -= (extra - usual) * mass * dt; }
            else usual += (extra - usual) * std::min(1.0, dt / 0.5);
        }
        own = 0; lastMass = mass; lastV = vx; sinceShot += dt;
        force = left / 0.04; left -= force * std::min(dt, 0.04);
    }
    bool burstOver() const { return burst > 0 && sinceShot > 0.5; }
    bool decide() {
        if (recoil != Recoil::Unknown || tested < 10 || sinceShot < 0.12) return false;
        share = felt / (tested * impulse);
        recoil = share > 0.35 ? Recoil::ByDcs : Recoil::Added;
        return true;
    }
    double share = 0;
private:
    double lastMass = 0, lastV = 0, open = 0, usual = 0, felt = 0, left = 0, sinceShot = 9;
};

struct Aircraft {
    Model fm;
    GunWatch guns;
    TrimSwitch pitchTrim, rollTrim, yawTrim;
    TailSteering tail;
    double rollDamping = 0;    // N m, yaw damping while the dolly rolls
    SkidGear skid;
    WheelBackup wheels;            // used only when DCS's own wheels carry nothing
    GroundState ground;
    Environment env;
    CockpitParams cockpit;

    Vec3 vAir, cg, accel;
    double mass = 0, inertia[3] = {};
    double altitude = 0, surface = 0, posY = 0, headingRad = 0, pitchRad = 0, rollRad = 0;
    bool haveState = false, haveMass = false;

    // controls
    double axisPitch = 0, axisRoll = 0, axisYaw = 0;
    double keyPitch = 0, keyRoll = 0, keyYaw = 0;         // target from held keys
    double keyPitchPos = 0, keyRollPos = 0, keyYawPos = 0;
    double lever = 0, leverRate = 0;
    double canopy = 0;
    bool canopyOpen = false;
    bool canopyGone = false;       // emergency release pulled: it is not coming back in this flight
    double canopyAway = 0;         // 0..1, flying off

    // wheels
    double wheelLoad[3] = {};
    double wheelTurn[3] = {}, wheelSpeed[3] = {};

    // propellant bookkeeping towards DCS
    double pendingT = 0, pendingC = 0, pendingDolly = 0;  // kg still to hand over, positive adds mass
    double massSign = -1;          // DCS value for "remove mass"; confirmed at run time
    bool signKnown = false, fuelChecked = false;
    double testStartMass = 0, testSent = 0;
    double deferredT = 0, deferredC = 0;

    double time = 0, logTimer = 0;
    bool immortal = false, easy = false;
    double shakePhase = 0;

    // the dolly after its release
    Pose place;                    // of the aircraft, in the world
    GroundTrack track;
    FallingDolly falling;
    bool saidTouch = false;
    size_t modelArgs = 0;          // how many model arguments DCS takes

    // failures, and the damage still to be handed to DCS
    Failures failures;
    bool keyLever = false;         // a key moved the lever since the last step
    unsigned long long lastStep = 0;       // wall clock, ms: a gap means DCS was paused
    DamageEvent queue[48] = {};
    int queued = 0, taken = 0;
};

Aircraft* ac = new Aircraft;
FlightLog flightLog;
std::string configPath;

const auto noteFailure = [](const char* text) { flightLog.note(text); };
void queueDamage(int element, double integrity) {
    if (ac->queued < 48) ac->queue[ac->queued++] = {element, integrity};
}

// M_empty in the aircraft definition: 2,074 kg without propellant (1944 manual, with pilot and ammunition) less 120 rounds of 0.58 kg, which DCS adds.
double kEmptyMass = 2004.4;
bool oldMass = false;                   // only for the handling proof: weights as until 0.3.22, see me163_old_mass

void reset(bool engineRunning, bool airborne) {
    const double t = ac->fm.tStoff, c = ac->fm.cStoff;
    const bool unlimited = ac->fm.unlimitedFuel, immortal = ac->immortal, easy = ac->easy;
    delete ac;
    ac = new Aircraft;
    ac->fm.tStoff = t; ac->fm.cStoff = c;
    ac->fm.unlimitedFuel = unlimited; ac->immortal = immortal; ac->easy = easy;
    ac->failures.seed = GetTickCount() | 1;
    ac->skid.lower = 0;                              // every start is on the dolly or with the skid up
    if (engineRunning) { ac->fm.in.engineOn = true; ac->fm.engine.setRunning(); }
    if (airborne) {
        ac->fm.dolly = false;
        ac->fm.in.gearDown = false;
        ac->fm.skid = 0;
        ac->lever = 0.8;
    }
    if (!engineRunning && !airborne) { ac->canopyOpen = true; ac->canopy = 1; }
    flightLog.open();
    if (FILE* f = flightLog.file()) {
        fprintf(f, "# Me 163 flight model, built %s %s; start: %s\n", __DATE__, __TIME__,
                airborne ? "air" : engineRunning ? "runway, engine running" : "cold");
        fprintf(f, "t,alt,height,ias_kmh,tas_kmh,mach,alpha,beta,g,vs,pitch,roll,heading,p,q,r,"
                   "in_pitch,in_roll,in_yaw,lever,trim,elevL,elevR,rudder,flap,engine,thrust,tstoff,cstoff,"
                   "mass,cgx,cgy,cgz,Ix,Iy,Iz,dolly,skid,skidload,w0,w1,w2,wv0,wv1,wv2,stall,Mx,My,Mz,hullload,bw0,bw1,bw2,tailwheel,rolldamp,upset\n");
    }
}

bool onGround() {
    const double wheels = ac->wheelLoad[0] + ac->wheelLoad[1] + ac->wheelLoad[2]
                        + ac->wheels.load[0] + ac->wheels.load[1] + ac->wheels.load[2];
    return wheels > 200 || ac->skid.load > 200 || ac->skid.hullLoad > 200;
}

// DCS reports the current mass, which settles two points its documentation leaves open:
// whether the starting propellant is already included, and which sign takes mass away.
void checkMass() {
    if (!ac->haveMass) return;
    char text[160];
    if (!ac->fuelChecked) {
        ac->fuelChecked = true;
        const double fuel = ac->fm.propellant();
        const bool missing = fuel > 400 && ac->mass < kEmptyMass + 0.5 * fuel;
        // Send a small amount first: the rest follows once the sign is confirmed.
        if (missing) { ac->pendingT += 5; ac->deferredT = ac->fm.tStoff - 5; ac->deferredC = ac->fm.cStoff; }
        if (ac->fm.dolly && !oldMass) ac->pendingDolly += Model::dollyMass;       // DCS does not know the dolly; its release takes the same amount away
        snprintf(text, sizeof text, "mass at start %.1f kg, propellant %.1f kg, %s", ac->mass, fuel,
                 missing ? "not included by DCS, adding it" : "already included");
        flightLog.note(text);
        ac->testStartMass = ac->mass;
        return;
    }
    if (!ac->signKnown && std::fabs(ac->testSent) > 4) {
        const double got = ac->mass - ac->testStartMass;     // positive: grew
        // Gun ammunition only ever removes mass, so a change against the request is conclusive.
        if (std::fabs(got) < 0.5 * std::fabs(ac->testSent)) return;      // not visible yet
        if (got * ac->testSent < 0) {
            ac->massSign = -ac->massSign;
            const double again = ac->testSent - got;    // undo the wrong change, then apply the right one
            ac->pendingT += again * Engine::tFraction;
            ac->pendingC += again * (1 - Engine::tFraction);
            snprintf(text, sizeof text, "mass sign reversed: asked %.2f kg, got %.2f kg", ac->testSent, got);
        } else {
            snprintf(text, sizeof text, "mass sign as expected: asked %.2f kg, got %.2f kg", ac->testSent, got);
        }
        ac->signKnown = true;
        ac->pendingT += ac->deferredT; ac->pendingC += ac->deferredC;
        ac->deferredT = ac->deferredC = 0;
        flightLog.note(text);
    }
}

void writeLog(double dt) {
    ac->logTimer += dt;
    if (ac->logTimer < 0.1) return;
    ac->logTimer = 0;
    FILE* f = flightLog.file();
    if (!f) return;
    const auto& o = ac->fm.out;
    const auto& m = ac->fm;
    const auto& g = ac->ground;
    fprintf(f, "%.2f,%.1f,%.2f,%.1f,%.1f,%.3f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.1f,%.3f,%.3f,%.3f,",
            ac->time, ac->altitude, g.height, o.ias * 3.6, o.tas * 3.6, o.mach, o.alpha / RAD, o.beta / RAD, m.normalG,
            g.v.x * g.up.x + g.v.y * g.up.y + g.v.z * g.up.z, ac->pitchRad / RAD, ac->rollRad / RAD, ac->headingRad / RAD,
            g.w.x, g.w.y, g.w.z);
    fprintf(f, "%.2f,%.2f,%.2f,%.2f,%.2f,%.1f,%.1f,%.1f,%.2f,%d,%.0f,%.1f,%.1f,",
            m.in.pitch, m.in.roll, m.in.yaw, m.in.throttle, m.in.pitchTrim, m.elevonL / RAD, m.elevonR / RAD, m.rudder / RAD,
            m.flap, static_cast<int>(m.engine.state), m.engine.thrust, m.tStoff, m.cStoff);
    fprintf(f, "%.1f,%.3f,%.3f,%.3f,%.0f,%.0f,%.0f,%d,%.2f,%.0f,%.0f,%.0f,%.0f,%.1f,%.1f,%.1f,%.2f,%.0f,%.0f,%.0f,%.0f,%.0f,%.0f,%.0f,%.2f,%.0f,%.2f\n",
            ac->mass, ac->cg.x, ac->cg.y, ac->cg.z, ac->inertia[0], ac->inertia[1], ac->inertia[2], m.dolly ? 1 : 0, m.skid,
            ac->skid.load, ac->wheelLoad[0], ac->wheelLoad[1], ac->wheelLoad[2], ac->wheelSpeed[0], ac->wheelSpeed[1],
            ac->wheelSpeed[2], o.stall, o.moment.x, o.moment.y, o.moment.z,
            ac->skid.hullLoad, ac->wheels.load[0], ac->wheels.load[1], ac->wheels.load[2],
            ac->tail.angle / RAD, ac->rollDamping, m.upset);
    static int lines = 0;
    if (++lines % 10 == 0) fflush(f);
}

// Used by the dolly button (command 10163, sent only by the cockpit click) and by the gear lever.
void dropDolly(const char* note) {
    if (!ac->fm.dolly) return;
    if (onGround()) { flightLog.note("dolly release ignored on the ground"); return; }
    ac->fm.dolly = false;
    ac->pendingDolly -= Model::dollyMass;
    ac->place.w = ac->ground.w;
    const double wheels = FallingDolly::lowest(ac->place.at + ac->place.q.out({FallingDolly::homeX, FallingDolly::homeY, 0}), ac->place.q) - ac->surface, climb = ac->place.v.y;
    const bool low = ac->time > 2 && Failures::dollyTooLow(wheels, climb);
    ac->track.add(ac->place.at.x, ac->place.at.z, ac->surface);
    ac->falling.release(ac->place, low);
    char text[200];
    snprintf(text, sizeof text, "%s: t %.1f, wheels %.1f m above the ground, climb %.1f m/s, %.0f km/h: %s", note, ac->time, wheels, climb, ac->fm.out.ias * 3.6,
             low ? "TOO LOW, it will come back up" : "high enough");
    flightLog.note(text);
}

// Hand pump of the landing flaps: five strokes for the full travel (our choice).
// The flaps run to the new place at their usual speed and stay there. Any use of the flap lever or its keys ends this.
constexpr double kStroke = 0.2;
void pumpFlaps(int way) {
    if (ac->fm.flapsGone()) return;          // torn off: the pump moves nothing
    auto& in = ac->fm.in;
    in.flapPump = clamp((in.flapPump >= 0 ? in.flapPump : ac->fm.flap) + way * kStroke, 0, 1);
    in.flapsDown = way > 0;
}

// Emergency release of the canopy. The canopy has no part in the flight model, so the handling does not change.
void releaseCanopy() {
    if (ac->canopyGone) return;
    ac->canopyGone = ac->canopyOpen = true;
    char text[80];
    snprintf(text, sizeof text, "canopy thrown off: t %.1f, %.0f km/h", ac->time, ac->fm.out.ias * 3.6);
    flightLog.note(text);
}

void setGear(bool down) {
    if (!down && onGround()) { flightLog.note("gear lever up ignored on the ground"); return; }
    if (!down) dropDolly("dolly released");
    ac->fm.in.gearDown = down;
}

}  // namespace

// ================================================================ forces

// Rough burning after a throttle slam: the thrust stumbles, so that the pilot feels it before the engine goes.
static double roughBurn() {
    if (ac->failures.rough <= 0) return 0;
    return -ac->fm.engine.thrust * (0.35 + 0.35 * std::sin(ac->time * 47) * std::sin(ac->time * 19));
}

API void ed_fm_add_local_force(double& x, double& y, double& z, double& px, double& py, double& pz) {
    const Vec3 f = ac->fm.out.force + ac->skid.force + ac->wheels.force + Vec3{-ac->guns.force + roughBurn(), 0, 0};
    x = f.x; y = f.y; z = f.z;
    px = ac->cg.x; py = ac->cg.y; pz = ac->cg.z;      // moments are handed over separately, already about the CG
}
API void ed_fm_add_global_force(double& x, double& y, double& z, double& px, double& py, double& pz) {
    x = y = z = px = py = pz = 0;
}
API void ed_fm_add_local_moment(double& x, double& y, double& z) {
    const Vec3 m = ac->fm.out.moment + ac->skid.moment + ac->wheels.moment + Vec3{0, ac->rollDamping, ac->guns.force * (GunWatch::height - ac->cg.y)};
    x = m.x; y = m.y; z = m.z;
}
API void ed_fm_add_global_moment(double& x, double& y, double& z) { x = y = z = 0; }

API void ed_fm_simulate(double dt) {
    if (!ac->haveState || dt <= 0) return;
    dt = std::min(dt, 0.05);
    ac->time += dt;
    checkMass();
    if (ac->haveMass) {      // the forces still held here are the ones that brought the aircraft to its present speed
        const auto& g = ac->ground;
        const double fx = ac->fm.out.force.x + ac->skid.force.x + ac->wheels.force.x - ac->guns.force;
        ac->guns.step(dt, ac->time, ac->mass, g.v.x, g.w.y * g.v.z - g.w.z * g.v.y, fx, g.up.x);
        char text[160];
        if (ac->guns.decide()) {
            snprintf(text, sizeof text, "gun recoil: felt %.0f%% of what %d rounds should give, %s", ac->guns.share * 100, ac->guns.tested,
                     ac->guns.recoil == GunWatch::Recoil::ByDcs ? "so DCS applies it" : "so it is added here");
            flightLog.note(text);
        }
        if (ac->guns.burstOver()) {
            snprintf(text, sizeof text, "guns: t %.1f burst of %d rounds, %d fired so far", ac->time, ac->guns.burst, ac->guns.rounds);
            flightLog.note(text);
            ac->guns.burst = 0;
        }
    }

    // Keys move the stick at a believable speed; an axis and the keys add up.
    ac->keyPitchPos = approach(ac->keyPitchPos, ac->keyPitch, dt * (ac->keyPitch != 0 ? 1.2 : 3.0));
    ac->keyRollPos = approach(ac->keyRollPos, ac->keyRoll, dt * (ac->keyRoll != 0 ? 2.0 : 4.0));
    ac->keyYawPos = approach(ac->keyYawPos, ac->keyYaw, dt * (ac->keyYaw != 0 ? 1.5 : 3.0));
    ac->lever = clamp(ac->lever + ac->leverRate * dt, 0, 1);
    ac->canopy = approach(ac->canopy, ac->canopyOpen ? 1 : 0, dt / (ac->canopyGone ? 0.15 : 1.5));
    ac->canopyAway = ac->canopyGone && ac->canopy >= 1 ? std::min(1.0, ac->canopyAway + dt / 0.4) : 0;
    auto& in = ac->fm.in;
    in.pitch = clamp(ac->axisPitch + ac->keyPitchPos, -1, 1);
    in.roll = clamp(ac->axisRoll + ac->keyRollPos, -1, 1);
    in.yaw = clamp(ac->axisYaw + ac->keyYawPos, -1, 1);
    in.throttle = ac->lever;
    const unsigned long long clock = GetTickCount64();
    if (ac->lastStep && clock - ac->lastStep > 300) ac->failures.forgetLever();
    ac->lastStep = clock;
    ac->failures.lever(dt, ac->lever, ac->keyLever || ac->leverRate != 0, ac->fm, noteFailure);
    ac->keyLever = false;
    ac->pitchTrim.step(dt, in.pitchTrim);
    ac->rollTrim.step(dt, in.rollTrim);
    ac->yawTrim.step(dt, in.yawTrim);

    ac->fm.step(dt, ac->vAir, ac->ground.w, ac->env, ac->cg);
    const double m = ac->haveMass && ac->mass > 500 ? ac->mass : 3000;
    ac->fm.normalG = onGround() ? 1.0 : ac->fm.out.force.y / (m * 9.80665);
    ac->pendingT -= ac->fm.burnedT;
    ac->pendingC -= ac->fm.burnedC;

    ac->skid.hang(dt, !ac->fm.dolly && in.gearDown);
    ac->skid.step(ac->ground, ac->cg, ac->fm.skid, !ac->fm.dolly);
    ac->failures.skidLower = ac->skid.lower;
    const bool dolly = ac->fm.dolly, present[3] = {dolly || ac->fm.skid > 0.9, dolly, dolly};
    const bool before = ac->wheels.active;
    ac->tail.step(dt, in.yaw, ac->ground.v.x, ac->ground.w.y);
    ac->wheels.step(dt, ac->ground, ac->cg, present, ac->wheelLoad, dolly ? ac->tail.angle : 0);
    // Tyre scrub of the dolly and tail wheel, which DCS leaves out: it slows a swing on the takeoff roll. [tuned]
    double carried = 0;
    for (int i = 0; i < 3; ++i) carried += std::max(ac->wheelLoad[i], ac->wheels.load[i]);
    ac->rollDamping = dolly ? -9000 * smooth(500, 12000, carried) * smooth(3, 12, std::fabs(ac->ground.v.x)) * ac->ground.w.y : 0;
    ac->place.w = ac->ground.w;
    ac->track.add(ac->place.at.x, ac->place.at.z, ac->surface);
    ac->falling.step(dt, ac->env.rho, ac->place, ac->track);
    if (ac->falling.hitGround && !ac->saidTouch) {
        ac->saidTouch = true;
        char text[160];
        snprintf(text, sizeof text, "dolly on the ground: t %.1f, %.1f s after the release, %.1f m/s down, %.1f m behind", ac->time, ac->falling.age, ac->falling.impact, ac->falling.behind);
        flightLog.note(text);
    }
    ac->failures.dollyStrike = ac->falling.struck;
    ac->failures.step(dt, ac->time, ac->fm, ac->ground, ac->cg, onGround(), ac->immortal, queueDamage, noteFailure);
    if (ac->wheels.active != before)
        flightLog.note(ac->wheels.active ? "DCS wheels carry no load, using the built-in ones" : "DCS wheels carry load, built-in ones off");

    for (int i = 0; i < 3; ++i) {
        const double r = i == 0 ? 0.134 : 0.35;
        ac->wheelTurn[i] = std::fmod(ac->wheelTurn[i] + (ac->wheels.active ? ac->wheels.roll[i] : ac->wheelSpeed[i]) * dt / (2 * PI * r), 1.0);
        if (ac->wheelTurn[i] < 0) ac->wheelTurn[i] += 1;
    }
    ac->shakePhase += dt;

    auto& c = ac->cockpit;
    using P = CockpitParams;
    c.set(P::Turbine, ac->fm.engine.turbine * (ac->fm.engine.state == EngineState::Running ? 0.55 + 0.45 * ac->fm.engine.chamber : 0.55) * 100);
    c.set(P::Chamber, ac->fm.engine.chamber);
    c.set(P::TStoff, ac->fm.tStoff);
    c.set(P::CStoff, ac->fm.cStoff);
    c.set(P::Dolly, ac->fm.dolly ? 1 : 0);
    c.set(P::Skid, ac->fm.skid);
    c.set(P::EngineStateId, static_cast<int>(ac->fm.engine.state));
    c.set(P::Throttle, ac->lever);
    c.set(P::Flaps, ac->fm.flap);
    c.set(P::Canopy, ac->canopy);
    c.set(P::StickPitch, in.pitch);       // +1 pulled back
    c.set(P::StickRoll, in.roll);         // +1 to the right
    c.set(P::Rudder, -in.yaw);            // +1 right pedal
    c.set(P::PitchTrim, in.pitchTrim);    // +1 nose up
    c.set(P::Trigger, ac->guns.trigger ? 1 : 0);
    c.set(P::GunRounds, ac->guns.rounds);  // rounds that have left, counted by their weight
    c.set(P::Notice, ac->failures.notice);           // Failures::Cause, for the message to the pilot
    c.set(P::NoticeCount, ac->failures.noticeCount);
    c.set(P::RelightWait, ac->failures.cooling);
    c.set(P::CanopyAway, ac->canopyAway);
    c.set(P::FlapKmh, ac->failures.flapKmh);
    c.set(P::FlapSide, ac->failures.flapSide);
    c.set(P::FlapsGone, ac->fm.flapsGone() ? 1 : 0);
    c.set(P::Upset, ac->fm.upset);        // 0 flying, 1 out of control
    writeLog(dt);
}

// ================================================================ state from DCS

API void ed_fm_set_atmosphere(double h, double, double a, double ro, double p, double, double, double) {
    ac->altitude = h;
    ac->env.rho = ro > 0 ? ro : 1.225;
    ac->env.sound = a > 100 ? a : 340;
    ac->env.pressure = p;
}
API void ed_fm_set_surface(double h, double hObj, unsigned, double, double, double) {
    ac->surface = std::max(h, hObj);
    ac->ground.height = ac->posY - ac->surface;
    ac->env.agl = std::max(0.0, ac->ground.height);
}
API void ed_fm_set_current_mass_state(double mass, double cx, double cy, double cz, double ix, double iy, double iz) {
    ac->mass = mass;
    ac->cg = {cx, cy, cz};
    ac->inertia[0] = ix; ac->inertia[1] = iy; ac->inertia[2] = iz;
    ac->haveMass = mass > 0;
}
API void ed_fm_set_current_state(double, double, double, double vx, double vy, double vz, double px, double py, double pz,
                                 double, double, double, double, double, double,
                                 double qx, double qy, double qz, double qw) {
    ac->place.at = {px, py, pz}; ac->place.v = {vx, vy, vz}; ac->place.q = {qx, qy, qz, qw};
    ac->posY = py;
    ac->ground.height = py - ac->surface;
    ac->env.agl = std::max(0.0, ac->ground.height);
    ac->ground.up = {2 * (qx * qy + qw * qz), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz - qw * qx)};
}
API void ed_fm_set_current_state_body_axis(double ax, double ay, double az, double vx, double vy, double vz,
                                           double wx, double wy, double wz, double, double, double,
                                           double ox, double oy, double oz, double yaw, double pitch, double roll,
                                           double, double) {
    ac->accel = {ax, ay, az};
    ac->ground.v = {vx, vy, vz};
    ac->ground.w = {ox, oy, oz};
    ac->vAir = {vx - wx, vy - wy, vz - wz};
    ac->headingRad = yaw; ac->pitchRad = pitch; ac->rollRad = roll;
    ac->haveState = true;
}
API void ed_fm_suspension_feedback(int idx, const ed_fm_suspension_info* info) {
    if (idx < 0 || idx > 2 || !info) return;
    const double* f = info->acting_force;
    ac->wheelLoad[idx] = std::sqrt(f[0] * f[0] + f[1] * f[1] + f[2] * f[2]);
    ac->wheelSpeed[idx] = info->wheel_speed_X;
}

// ================================================================ controls

API void ed_fm_set_command(int command, float value) {
    auto& in = ac->fm.in;
    const auto lever = [&] { return clamp(0.5 * (1.0 - value), 0, 1); };
    switch (command) {
    case 2001: ac->axisPitch = clamp(value, -1, 1); break;
    case 2002: ac->axisRoll = clamp(value, -1, 1); break;
    case 2003: ac->axisYaw = clamp(-value, -1, 1); break;
    case 2004: case 2005: case 2006: ac->lever = lever(); ac->leverRate = 0; break;

    case 195: ac->keyPitch = 1; break;
    case 193: ac->keyPitch = -1; break;
    case 194: case 196: ac->keyPitch = 0; break;
    case 197: ac->keyRoll = -1; break;
    case 199: ac->keyRoll = 1; break;
    case 198: case 200: ac->keyRoll = 0; break;
    case 201: ac->keyYaw = 1; break;
    case 203: ac->keyYaw = -1; break;
    case 202: case 204: ac->keyYaw = 0; break;

    case 95: ac->pitchTrim.press(1); break;
    case 96: ac->pitchTrim.press(-1); break;
    case 93: ac->rollTrim.press(-1); break;
    case 94: ac->rollTrim.press(1); break;
    case 98: ac->yawTrim.press(1); break;
    case 99: ac->yawTrim.press(-1); break;
    case 97: in.pitchTrim = in.rollTrim = in.yawTrim = 0; break;

    case 1032: ac->leverRate = 0.35; ac->keyLever = true; break;
    case 1033: ac->leverRate = -0.35; ac->keyLever = true; break;
    case 1034: ac->leverRate = 0; ac->keyLever = true; break;
    case 161: case 163: ac->keyLever = true; ac->lever = clamp(ac->lever + 0.05, 0, 1); break;
    case 162: case 164: ac->keyLever = true; ac->lever = clamp(ac->lever - 0.05, 0, 1); break;

    case 309: case 311: case 312:
        if (!ac->failures.mayStart(ac->fm, noteFailure)) break;
        if (ac->fm.engine.state == EngineState::FlamedOut) ac->fm.engine.state = EngineState::Off;
        in.engineOn = true;
        break;
    case 310: case 313: case 314: in.engineOn = false; break;

    case 68: setGear(!in.gearDown); break;
    case 430: setGear(false); break;
    case 431: setGear(true); break;
    case 10163: dropDolly("dolly released by button"); break;      // the skid stays where it is
    case 10164: pumpFlaps(1); break;           // hand pump, sent only by the cockpit
    case 10165: pumpFlaps(-1); break;
    case 10166: releaseCanopy(); break;        // emergency handle, sent only by the cockpit
    case 72: case 145: case 146:
        if (ac->fm.flapsGone()) break;         // torn off
        in.flapsDown = command == 72 ? !in.flapsDown : command == 145;      // 145 iCommandPlaneFlapsOn, 146 iCommandPlaneFlapsOff
        in.flapPump = -1;
        break;
    case 71: if (!ac->canopyGone) ac->canopyOpen = !ac->canopyOpen; break;
    case 84:                                   // iCommandPlaneFire, noted only: DCS fires the guns
        if (!ac->guns.trigger) {
            char text[160];
            snprintf(text, sizeof text, "trigger pressed: t %.1f, %d rounds fired so far, dolly %s, wheel load %.0f N", ac->time, ac->guns.rounds,
                     ac->fm.dolly ? "on" : "off", ac->wheelLoad[0] + ac->wheelLoad[1] + ac->wheelLoad[2]);
            flightLog.note(text);
        }
        ac->guns.trigger = true; break;
    case 113: flightLog.note("cannon chosen (iCommandPlaneModeCannon)"); break;
    case 101: flightLog.note("weapon change (iCommandPlaneChangeWeapon)"); break;
    case 85: ac->guns.trigger = false; break;
    default: break;
    }
}

// ================================================================ mass and propellant

API bool ed_fm_change_mass(double& dm, double& x, double& y, double& z, double& ix, double& iy, double& iz) {
    ix = iy = iz = 0;
    const auto take = [&](double& pending, const Vec3& pos, bool force) {
        if (std::fabs(pending) < (force ? 1e-9 : 0.02)) return false;
        // massSign is the value DCS wants for removal, so a positive amount here (add) flips it.
        dm = -ac->massSign * pending;
        x = pos.x; y = pos.y; z = pos.z;
        if (!ac->signKnown) ac->testSent += pending;
        ac->guns.own += pending;
        pending = 0;
        return true;
    };
    if (take(ac->pendingT, ac->fm.geo.tStoffTank, false)) return true;
    if (take(ac->pendingC, ac->fm.geo.cStoffTank, false)) return true;
    return take(ac->pendingDolly, {0.27, -0.70, 0}, true);
}
API void ed_fm_set_internal_fuel(double fuel) {
    ac->fm.setPropellant(fuel);
}
API double ed_fm_get_internal_fuel() { return ac->fm.propellant(); }
API void ed_fm_set_external_fuel(int, double, double, double, double) {}
API double ed_fm_get_external_fuel() { return 0; }
API void ed_fm_refueling_add_fuel(double fuel) {
    const double t = ac->fm.tStoff, c = ac->fm.cStoff;
    ac->fm.setPropellant(ac->fm.propellant() + fuel);
    ac->pendingT += ac->fm.tStoff - t;
    ac->pendingC += ac->fm.cStoff - c;
}
// Not called by DCS. The handling proof switches the weights of 0.3.23 off with it.
API void me163_old_mass(bool on) {
    oldMass = on;
    kEmptyMass = on ? 1905 : 2004.4;
    Model::tCapacity = on ? 1530 : 1534; Model::cCapacity = on ? 490 : 492;
}
API void ed_fm_unlimited_fuel(bool value) { ac->fm.unlimitedFuel = value; }

// ================================================================ outside model animation

API void ed_fm_set_draw_args_v2(float* a, size_t size) {
    const auto put = [&](size_t i, double v) { if (i < size) a[i] = static_cast<float>(v); };
    const auto& m = ac->fm;
    // Split the two elevons back into the common (pitch) and opposite (roll) parts the model uses.
    const double pitch = 0.5 * (m.elevonL + m.elevonR) / RAD;
    const double roll = 0.5 * (m.elevonR - m.elevonL) / RAD;
    const double pitchArg = clamp(pitch >= 0 ? pitch / 18 : pitch / 14, -1, 1);
    const double rollArg = clamp(roll / 13, -1, 1);
    put(0, std::max(m.dolly ? 1.0 : 0.0, m.skid));
    put(2, m.dolly ? clamp(-ac->tail.angle / (30 * RAD), -1, 1) : 0);
    put(3, m.skid);
    put(246, m.dolly ? 0 : ac->skid.shown);          // the last 13 cm of the skid, only without the dolly; it gives way to the ground
    put(5, m.dolly ? 1 : 0);
    put(9, m.flapR > 0 ? m.flap : 0); put(10, m.flapL > 0 ? m.flap : 0);
    const auto flapArg = [](double health) { return health <= 0 ? 1.0 : health < 1 ? 0.5 : 0.0; };
    put(247, flapArg(m.flapR)); put(248, flapArg(m.flapL));      // landing flap right, left: 0 whole, 0.5 bent, 1 torn off (hide it from 0.75)
    put(15, pitchArg); put(16, pitchArg);
    put(11, rollArg); put(12, -rollArg);
    put(17, clamp(m.rudder / RAD / 24, -1, 1));
    put(38, 0.9 * ac->canopy + 0.1 * ac->canopyAway);      // above 0.9: thrown off, gone at 0.95 as in other DCS aircraft
    put(240, clamp(m.trimFlap / Model::trimTravel, -1, 1));      // inboard trim flaps, +1 = trailing edge up
    // Rocket flame length follows chamber pressure, with a slight flicker. 0 hides it.
    const double flicker = 1 + 0.02 * std::sin(ac->time * 71) + 0.01 * std::sin(ac->time * 173);
    const double stumble = ac->failures.rough > 0 ? 0.6 + 0.4 * std::sin(ac->time * 47) : 1;
    put(241, clamp(m.engine.chamber * flicker * stumble, 0, 1));
    put(245, ac->failures.exploded ? 1 : 0);         // nothing in the model uses it: a mission can read it and add a big explosion
    put(101, ac->wheelTurn[0]); put(102, ac->wheelTurn[2]); put(103, ac->wheelTurn[1]);
    for (int i = 0; i < FallingDolly::args; ++i) put(FallingDolly::firstArg + i, ac->falling.arg[i]);      // the dolly after its release, 720 to 727
    if (size != ac->modelArgs) {
        ac->modelArgs = size;
        char text[120];
        snprintf(text, sizeof text, "DCS takes %zu model arguments, so the falling dolly %s", size, size >= FallingDolly::firstArg + FallingDolly::args ? "can be shown" : "CANNOT be shown");
        flightLog.note(text);
    }
}

// ================================================================ parameters DCS asks for

API double ed_fm_get_param(unsigned id) {
    const auto& m = ac->fm;
    const auto& e = m.engine;
    const double rpm = e.turbine * (e.state == EngineState::Running ? 0.55 + 0.45 * e.chamber : 0.55);
    // The dolly wheels exist until release; the tail wheel moves with the skid.
    const double tail = std::max(m.dolly ? 1.0 : 0.0, m.skid);
    const double main = m.dolly ? 1.0 : 0.0;
    switch (id) {
    case ED_FM_ENGINE_1_RPM: case ED_FM_ENGINE_1_CORE_RPM: return rpm * 27000;
    case ED_FM_ENGINE_1_RELATED_RPM: case ED_FM_ENGINE_1_CORE_RELATED_RPM: return rpm;
    case ED_FM_ENGINE_1_THRUST: case ED_FM_ENGINE_1_CORE_THRUST: return e.thrust;
    case ED_FM_ENGINE_1_RELATED_THRUST: case ED_FM_ENGINE_1_CORE_RELATED_THRUST: return clamp(e.thrust / Engine::thrustSL, 0, 1);
    case ED_FM_ENGINE_1_FUEL_FLOW: return e.flow;
    case ED_FM_ENGINE_1_COMBUSTION: return e.chamber > 0.02 ? 1 : 0;
    case ED_FM_ENGINE_1_TEMPERATURE: return 15 + 700 * e.chamber;

    case ED_FM_SUSPENSION_0_GEAR_POST_STATE: return tail;
    case ED_FM_SUSPENSION_0_DOWN_LOCK: return tail > 0.99;
    case ED_FM_SUSPENSION_0_UP_LOCK: return tail < 0.01;
    case ED_FM_SUSPENSION_0_WHEEL_YAW: return m.dolly ? -ac->tail.angle : 0;
    case ED_FM_SUSPENSION_1_GEAR_POST_STATE: case ED_FM_SUSPENSION_2_GEAR_POST_STATE: return main;
    case ED_FM_SUSPENSION_1_DOWN_LOCK: case ED_FM_SUSPENSION_2_DOWN_LOCK: return main;
    case ED_FM_SUSPENSION_1_UP_LOCK: case ED_FM_SUSPENSION_2_UP_LOCK: return 1 - main;
    case ED_FM_SUSPENSION_0_RELATIVE_BRAKE_MOMENT:
    case ED_FM_SUSPENSION_1_RELATIVE_BRAKE_MOMENT:
    case ED_FM_SUSPENSION_2_RELATIVE_BRAKE_MOMENT: return 0;      // the dolly had no brakes
    case ED_FM_ANTI_SKID_ENABLE: return 0;

    case ED_FM_OXYGEN_SUPPLY: return 101325;
    case ED_FM_FUEL_INTERNAL_FUEL: case ED_FM_FUEL_TOTAL_FUEL: return m.propellant();
    case ED_FM_FUEL_LOW_SIGNAL: return m.propellant() < 200;

    case ED_FM_STICK_FORCE_CENTRAL_PITCH: return 0;
    case ED_FM_STICK_FORCE_FACTOR_PITCH: case ED_FM_STICK_FORCE_FACTOR_ROLL: return 1;
    case ED_FM_STICK_FORCE_SHAKE_AMPLITUDE_PITCH: return 0.15 * m.out.buffet;
    case ED_FM_STICK_FORCE_SHAKE_FREQUENCY_PITCH: return 12;

    case ED_FM_FC3_GEAR_HANDLE_POS: return m.in.gearDown ? 1 : 0;
    case ED_FM_FC3_FLAPS_HANDLE_POS: return m.in.flapsDown ? 1 : 0;
    case ED_FM_FC3_STICK_PITCH: return m.in.pitch;
    case ED_FM_FC3_STICK_ROLL: return m.in.roll;
    case ED_FM_FC3_RUDDER_PEDALS: return -m.in.yaw;
    case ED_FM_FC3_THROTTLE_LEFT: case ED_FM_FC3_THROTTLE_RIGHT: return ac->lever;
    default: return 0;
    }
}

API double ed_fm_get_shake_amplitude() {
    const double run = ac->skid.load > 200 ? clamp(std::fabs(ac->ground.v.x) / 60, 0, 1) * 0.35 : 0;
    const auto& m = ac->fm;          // bent flaps in the airstream
    const double flaps = std::min(m.flapL, m.flapR) < 1 && !m.flapsGone() ? 0.25 * m.flap * smooth(150, 320, m.out.ias * 3.6) : 0;
    return clamp(0.5 * ac->fm.out.buffet + 0.06 * ac->fm.engine.chamber + run + ac->failures.strain + (ac->failures.rough > 0 ? 0.5 : 0) + flaps, 0, 1);
}

// ================================================================ life cycle

API void ed_fm_configure(const char* path) {
    configPath = path ? path : "";
    flightLog.setPath(path);
}
API void ed_fm_set_plugin_data_install_path(const char* path) {
    if (configPath.empty()) flightLog.setPath(path);
}
API void ed_fm_cold_start() { reset(false, false); }
API void ed_fm_hot_start() { reset(true, false); }
API void ed_fm_hot_start_in_air() { reset(true, true); }
API void ed_fm_release() {
    char text[120];
    snprintf(text, sizeof text, "end; hardest skid touchdown %.1f m/s, highest skid load %.0f N", ac->skid.impact, ac->skid.peakLoad);
    flightLog.note(text);
    flightLog.close();
    delete ac;
    ac = new Aircraft;
}

// ================================================================ damage

API void ed_fm_on_damage(int element, double integrity) {
    char text[80];
    snprintf(text, sizeof text, "damage element %d integrity %.2f", element, integrity);
    flightLog.note(text);
    if (ac->immortal) return;
    const double k = clamp(integrity, 0, 1);
    auto& m = ac->fm;
    switch (element) {
    case 11: m.engineHealth = std::min(m.engineHealth, k); break;
    case 23: case 29: case 35: m.wingL = std::min(m.wingL, k); break;
    case 24: case 30: case 36: m.wingR = std::min(m.wingR, k); break;
    case 37: m.flapL = std::min(m.flapL, k); break;
    case 38: m.flapR = std::min(m.flapR, k); break;
    case 39: case 40: case 41: case 42: case 43: case 44: case 53: case 54: m.fin = std::min(m.fin, k); break;
    default: break;
    }
}
API void ed_fm_repair() {
    auto& m = ac->fm;
    if (m.flapsGone()) { m.flap = 0; m.in.flapsDown = false; m.in.flapPump = -1; }      // new flaps come retracted
    m.wingL = m.wingR = m.fin = m.engineHealth = m.flapL = m.flapR = 1;
    const auto seed = ac->failures.seed; const int count = ac->failures.noticeCount;
    ac->failures = Failures{}; ac->failures.seed = seed; ac->failures.noticeCount = count;
    ac->queued = ac->taken = 0;
    ac->canopyGone = false; ac->canopyAway = 0;
    ac->falling.struck = false;
}
// DCS asks after every step whether anything broke.
API bool ed_fm_pop_simulation_event(ed_fm_simulation_event& out) {
    if (ac->taken >= ac->queued) { ac->queued = ac->taken = 0; return false; }
    const DamageEvent e = ac->queue[ac->taken++];
    out = ed_fm_simulation_event{};
    if (e.element >= 0) {
        out.event_type = ED_FM_EVENT_STRUCTURE_DAMAGE;
        out.event_params[0] = static_cast<float>(e.element);
        out.event_params[1] = static_cast<float>(e.integrity);
    } else {
        out.event_type = ED_FM_EVENT_FIRE;
        snprintf(out.event_message, sizeof out.event_message, "propellant fire");
        const float at[] = {1, -1.0f, 0.1f, 0, -1, 0.3f, 0, 8, 3};      // handle, position, direction, speed, size
        for (int i = 0; i < 9; ++i) out.event_params[i] = at[i];
    }
    return true;
}
API bool ed_fm_need_to_be_repaired() {
    const auto& m = ac->fm;
    return std::min({m.wingL, m.wingR, m.fin, m.engineHealth, m.flapL, m.flapR}) < 1 || ac->failures.skidBent || ac->failures.skidGone || ac->failures.exploded || ac->canopyGone;
}
API void ed_fm_set_immortal(bool value) { ac->immortal = value; }
API void ed_fm_set_easy_flight(bool value) { ac->easy = value; }
API bool ed_fm_enable_debug_info() { return false; }

API size_t ed_fm_debug_watch(int level, char* buffer, size_t maxlen) {
    const auto& m = ac->fm;
    const int n = snprintf(buffer, maxlen, "Me163 M%.2f a%.1f b%.1f g%.1f thrust %.0f T %.0f C %.0f mass %.0f%s", m.out.mach,
                           m.out.alpha / RAD, m.out.beta / RAD, m.normalG, m.engine.thrust, m.tStoff, m.cStoff, ac->mass,
                           level > 0 && ac->skid.load > 0 ? " skid" : "");
    return n < 0 ? 0 : std::min(static_cast<size_t>(n), maxlen);
}
