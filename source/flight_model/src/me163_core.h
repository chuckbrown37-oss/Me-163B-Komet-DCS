// Me 163B flight model core. Platform independent, no DCS types.
// Body axes as in DCS: x forward, y up, z right. SI units, radians.
// Values marked [src] come from published figures, [est] are engineering estimates.
#pragma once
#include <algorithm>
#include <cmath>

namespace me163 {

constexpr double PI = 3.14159265358979323846;
constexpr double RAD = PI / 180.0;

struct Vec3 {
    double x = 0, y = 0, z = 0;
    Vec3 operator+(const Vec3& o) const { return {x + o.x, y + o.y, z + o.z}; }
    Vec3 operator-(const Vec3& o) const { return {x - o.x, y - o.y, z - o.z}; }
    Vec3 operator*(double k) const { return {x * k, y * k, z * k}; }
    Vec3& operator+=(const Vec3& o) { x += o.x; y += o.y; z += o.z; return *this; }
};
inline Vec3 cross(const Vec3& a, const Vec3& b) {
    return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x};
}
inline double clamp(double v, double lo, double hi) { return std::max(lo, std::min(hi, v)); }
inline double approach(double v, double target, double step) {
    return v < target ? std::min(target, v + step) : std::max(target, v - step);
}
inline double smooth(double e0, double e1, double v) {
    const double t = clamp((v - e0) / (e1 - e0), 0.0, 1.0);
    return t * t * (3 - 2 * t);
}

// Positions are relative to the reference centre of gravity (empty aircraft).
struct Geometry {
    double span = 9.3;                 // [src]
    double area = 18.5;                // [src]
    double rootChord = 2.80;           // [est] trapezoid that gives the published area
    double tipChord = 1.18;            // [est]
    double sweepQc = 23.3 * RAD;       // [src]
    double staticMargin = 0.085;       // [est] fraction of mean chord
    double wingY = 0.05;              // [est]
    double washout = 5.7 * RAD;        // [src] twist, root to tip
    double elevonY0 = 2.85, elevonY1 = 4.58;  // from the 3D model
    double trimY0 = 1.08, trimY1 = 2.65;      // trailing-edge trim flaps, from the 3D model
    double flapY0 = 0.96, flapY1 = 2.45;      // from the 3D model
    double finX = -2.45, finY = 0.90;  // [est] fin aerodynamic centre
    double finArea = 1.95;             // [est] fin and rudder including the lower fin
    double nozzleX = -3.4, nozzleY = 0.0;
    Vec3 tStoffTank{0.0, 0.05, 0};   // [est]
    Vec3 cStoffTank{-0.06, -0.05, 0};  // [est]
};

struct Environment {
    double rho = 1.225, sound = 340.3, pressure = 101325.0, agl = 1000.0;
};

struct Controls {          // raw pilot demands
    double pitch = 0;      // -1 push .. +1 pull
    double roll = 0;       // -1 left .. +1 right
    double yaw = 0;        // -1 right .. +1 left (nose)
    double throttle = 0;   // 0..1 lever
    double pitchTrim = 0;  // -1..1
    double rollTrim = 0, yawTrim = 0;
    bool engineOn = false;
    bool gearDown = true;
    bool flapsDown = false;
    double flapPump = -1;  // 0..1: where the hand pump has brought the flaps; below 0: the flap lever moves them, all the way
    double brake = 0;
};

enum class EngineState { Off = 0, Starting = 1, Running = 2, FlamedOut = 3 };

// Walter HWK 109-509A two-propellant rocket.
class Engine {
public:
    static constexpr double thrustSL = 14710.0;    // N [src] full thrust at sea level
    static constexpr double thrustMin = 980.0;     // N [src] idle
    static constexpr double exitArea = 0.0265;     // m2 [est] gives about 16.7 kN near 11 km [src]
    static constexpr double flowFull = 8.1;        // kg/s [est] about 4 min at full thrust [src]
    static constexpr double flowIdle = 1.1;        // kg/s [est] low chamber pressure is inefficient
    static constexpr double tFraction = 0.757;     // share of the flow that is T-Stoff [est]
    static constexpr double spoolTime = 5.0;       // s [est] turbine run-up

    EngineState state = EngineState::Off;
    double turbine = 0;    // 0..1
    double chamber = 0;    // 0..1 relative pressure
    double thrust = 0;     // N
    double flow = 0;       // kg/s

    // Lever to chamber command: idle, then three thrust stages with smooth joins.
    static double stage(double lever) {
        static const double l[] = {0.0, 0.10, 0.30, 0.40, 0.60, 0.70, 0.92, 1.0};
        static const double c[] = {0.0, 0.0, 0.28, 0.32, 0.58, 0.64, 1.00, 1.0};
        for (int i = 1; i < 8; ++i)
            if (lever <= l[i]) return c[i - 1] + (c[i] - c[i - 1]) * (lever - l[i - 1]) / (l[i] - l[i - 1]);
        return 1.0;
    }
    void setRunning() { state = EngineState::Running; turbine = 1; negG_ = 0; }

    void step(double dt, bool on, double lever, bool hasPropellant, double normalG, double ambient, double integrity) {
        if (!on) state = EngineState::Off;
        else if (state == EngineState::Off) { state = EngineState::Starting; }
        if (state == EngineState::Starting) {
            turbine = approach(turbine, 1.0, dt / spoolTime);
            if (turbine >= 0.999) state = EngineState::Running;
        } else if (state != EngineState::Running) {
            turbine = approach(turbine, 0.0, dt / 8.0);
        }
        // Propellant pickups uncover under sustained negative g and the motor cuts out. [est timing]
        negG_ = normalG < -0.1 ? negG_ + dt : std::max(0.0, negG_ - 2 * dt);
        if (state == EngineState::Running && (!hasPropellant || negG_ > 1.5 || integrity < 0.3))
            state = EngineState::FlamedOut;

        const bool lit = state == EngineState::Running;
        const double cmd = lit ? stage(clamp(lever, 0, 1)) : 0.0;
        const double tau = lit ? 0.35 : 0.15;
        level_ += (cmd - level_) * (1 - std::exp(-dt / tau));
        burn_ += ((lit ? 1.0 : 0.0) - burn_) * (1 - std::exp(-dt / tau));

        const double sl = burn_ * (thrustMin + (thrustSL - thrustMin) * level_);
        // The nozzle gains thrust as outside pressure falls, in proportion to the flow through it.
        const double altGain = exitArea * std::max(0.0, 101325.0 - ambient) * burn_ * level_;
        thrust = (sl + altGain) * clamp(integrity, 0, 1);
        flow = burn_ * (flowIdle + (flowFull - flowIdle) * level_);
        if (state == EngineState::Starting) flow += 0.15;   // turbine burns T-Stoff alone
        chamber = burn_ * (0.07 + 0.93 * level_);
    }
private:
    double negG_ = 0, level_ = 0, burn_ = 0;
};

struct Output {
    Vec3 force, moment;    // body axes, moment about the current centre of gravity
    double alpha = 0, beta = 0, mach = 0, tas = 0, ias = 0, q = 0, cl = 0, cd = 0;
    double stall = 0;      // 0..1 share of the wing that is separated
    double buffet = 0;     // 0..1
};

class Model {
public:
    Geometry geo;
    Engine engine;
    Controls in;
    Output out;

    // 2,026 kg together (1944 manual); how they share it is our estimate, in the ratio the engine burns them
    static inline double tCapacity = 1534.0;      // kg, 1,160 l of T-Stoff
    static inline double cCapacity = 492.0;       // kg, 500 l of C-Stoff
    static constexpr double dollyMass = 80.0;     // kg [est]
    double tStoff = tCapacity, cStoff = cCapacity;
    static constexpr double trimTravel = 12 * RAD;  // [est] each way
    bool unlimitedFuel = false;
    bool dolly = true;         // still attached
    double skid = 1;           // 1 down
    double flap = 0;           // 0..1
    double trimFlap = 0;       // rad, trailing edge up positive
    double elevonL = 0, elevonR = 0, rudder = 0;  // rad, trailing edge up positive for elevons
    double wingL = 1, wingR = 1, fin = 1, engineHealth = 1;
    double normalG = 1;
    double burnedT = 0, burnedC = 0;   // kg used during the last step

    double propellant() const { return tStoff + cStoff; }
    void setPropellant(double kg) {
        const double f = clamp(kg / (tCapacity + cCapacity), 0, 1);
        tStoff = tCapacity * f; cStoff = cCapacity * f;
    }
    double meanChord() const {
        const double t = geo.tipChord / geo.rootChord;
        return 2.0 / 3.0 * geo.rootChord * (1 + t + t * t) / (1 + t);
    }

    // vAir: velocity through the air, body axes. w: angular velocity, body axes.
    // cg: current centre of gravity relative to the reference one.
    void step(double dt, const Vec3& vAir, const Vec3& w, const Environment& env, const Vec3& cg) {
        out = Output{};
        out.tas = std::sqrt(vAir.x * vAir.x + vAir.y * vAir.y + vAir.z * vAir.z);
        out.q = 0.5 * env.rho * out.tas * out.tas;
        out.mach = out.tas / env.sound;
        out.ias = std::sqrt(2 * out.q / 1.225);
        if (out.tas > 1) {
            out.alpha = std::atan2(-vAir.y, vAir.x);
            out.beta = std::asin(clamp(vAir.z / out.tas, -1, 1));
        }
        stepControls(dt);
        wing(vAir, w, env, cg);
        body(vAir, w, env, cg);

        engine.step(dt, in.engineOn, in.throttle, tStoff > 0.5 && cStoff > 0.5, normalG, env.pressure, engineHealth);
        add({engine.thrust, 0, 0}, {geo.nozzleX, geo.nozzleY, 0}, cg);
        burnedT = burnedC = 0;
        if (!unlimitedFuel) {
            const bool starting = engine.state == EngineState::Starting;
            const double kg = engine.flow * dt;
            burnedT = std::min(tStoff, starting ? kg : kg * Engine::tFraction);
            burnedC = std::min(cStoff, starting ? 0 : kg * (1 - Engine::tFraction));
            tStoff -= burnedT; cStoff -= burnedC;
        }
    }

private:
    void add(const Vec3& f, const Vec3& pos, const Vec3& cg) {
        out.force += f;
        out.moment += cross(pos - cg, f);
    }

    void stepControls(double dt) {
        // Unboosted controls: above about 360 km/h stick force, not travel, sets the limit. [est]
        const double qFree = 5600.0;
        const double reach = out.q > qFree ? std::pow(qFree / out.q, 1.15) : 1.0;
        const double reachP = out.q > qFree ? std::pow(qFree / out.q, 1.35) : 1.0;
        const double p = clamp(in.pitch, -1, 1) * reachP;
        const double r = clamp(in.roll, -1, 1) * reach + in.rollTrim * 0.15;
        const double pitchDef = p >= 0 ? p * 18 * RAD : p * 14 * RAD;
        const double rollDef = r * 11 * RAD;
        const double rate = 90 * RAD * dt;
        elevonL = approach(elevonL, clamp(pitchDef - rollDef, -20 * RAD, 26 * RAD), rate);
        elevonR = approach(elevonR, clamp(pitchDef + rollDef, -20 * RAD, 26 * RAD), rate);
        trimFlap = approach(trimFlap, clamp(in.pitchTrim, -1, 1) * trimTravel, 4 * RAD * dt);
        rudder = approach(rudder, clamp(in.yaw * reach + in.yawTrim * 0.2, -1, 1) * 25 * RAD, rate);
        flap = approach(flap, in.flapPump >= 0 ? in.flapPump : in.flapsDown ? 1 : 0, dt / 6.0);
        // Raising the lever drops the dolly for good, then the skid retracts.
        skid = approach(skid, in.gearDown ? 1 : 0, dt / 4.0);
    }

    // Strip theory: each strip sees its own airflow, so roll and pitch damping,
    // dihedral effect from sweep, tip behaviour and asymmetric stall come out of the geometry.
    void wing(const Vec3& v, const Vec3& w, const Environment& env, const Vec3& cg) {
        const int N = 12;
        const double half = geo.span / 2, dy = half / N;
        const double ar = geo.span * geo.span / geo.area;
        const double m = std::min(out.mach, 0.88);
        const double b2 = 1 - m * m * std::cos(geo.sweepQc) * std::cos(geo.sweepQc);
        const double tn = std::tan(geo.sweepQc);
        const double slope = 2 * PI * ar / (2 + std::sqrt(4 + ar * ar * b2 * (1 + tn * tn / b2) / (0.95 * 0.95)));
        const double yMac = half / 3 * (1 + 2 * geo.tipChord / geo.rootChord) / (1 + geo.tipChord / geo.rootChord);
        const double mac = meanChord();
        // Shock effects: drag rise, nose-down tuck and loss of elevon power near the limit.
        const double shock = smooth(0.81, 0.88, out.mach);
        const double xAc = -geo.staticMargin * mac - 0.055 * mac * shock;
        const double wave = out.mach > 0.785 ? 9.0 * std::pow(out.mach - 0.785, 2.0) : 0.0;
        const double elevonPower = 0.60 * (1 - 0.60 * shock);
        // Close to the ground the trailing vortices are blocked, which cuts induced drag.
        const double hb = 16 * std::max(0.5, env.agl) / geo.span;
        const double ground = hb * hb / (1 + hb * hb);
        double lift = 0, drag = 0, separated = 0;

        for (int side = -1; side <= 1; side += 2) {
            const double health = side < 0 ? wingL : wingR;
            const double elevon = side < 0 ? elevonL : elevonR;
            for (int i = 0; i < N; ++i) {
                const double y = (i + 0.5) * dy;
                const double eta = y / half;
                const double c = geo.rootChord + (geo.tipChord - geo.rootChord) * eta;
                const double s = c * dy * geo.area / (half * (geo.rootChord + geo.tipChord));
                const Vec3 pos{xAc - (y - yMac) * tn, geo.wingY, side * y};
                const Vec3 u = v + cross(w, pos - cg);
                const double vx = std::max(0.0, u.x * std::cos(geo.sweepQc) + side * u.z * std::sin(geo.sweepQc)) / std::cos(geo.sweepQc);
                const double speed2 = vx * vx + u.y * u.y;
                if (speed2 < 1) continue;
                const double qs = 0.5 * env.rho * speed2 * s * clamp(health, 0, 1);
                const double al = std::atan2(-u.y, vx);
                // 2.6 deg root incidence plus 1.2 deg for the slightly cambered section. [est]
                const double twist = 3.8 * RAD - geo.washout * eta;

                const double el = y > geo.elevonY0 && y < geo.elevonY1 ? elevon
                                : y > geo.trimY0 && y < geo.trimY1 ? trimFlap : 0;
                const double fl = y > geo.flapY0 && y < geo.flapY1 ? flap : 0;

                // Fixed slots ahead of the elevons keep the outer wing flying longest.
                const double aStall = (eta > 0.5 ? 19.5 : 15.5) * RAD - 7 * RAD * smooth(0.6, 0.85, out.mach) - 2.0 * RAD * fl;
                const double ae = al + twist;
                const double sep = smooth(aStall - 2.0 * RAD, aStall + 5.0 * RAD, std::fabs(ae));
                const double eff = elevonPower * (1 - 0.65 * sep);
                const double linear = slope * (ae - eff * el) + 0.80 * fl;
                const double plate = 1.05 * std::sin(2 * al);
                const double cl = linear * (1 - sep) + plate * sep;
                const double cd = 0.0092 + 0.004 * std::fabs(cl) * std::fabs(cl) + ground * cl * cl * (1 - sep) / (PI * ar * 0.82)
                                + sep * 1.7 * std::sin(al) * std::sin(al) + 0.070 * fl + 0.10 * el * el + wave;
                // Net section moment (sets a hands-off trim near cruise speed), plus the aft-loaded lift from the elevon and split flap.
                const double cm = -0.019 + 0.46 * eff * el * (1 - 0.5 * sep) - 0.035 * fl - 0.18 * sep * std::sin(al)
                                - 0.022 * shock;

                const double L = qs * cl, D = qs * cd;
                const double ca = std::cos(al), sa = std::sin(al);
                add({L * sa - D * ca, L * ca + D * sa, 0}, pos, cg);
                out.moment.z += qs * c * cm;
                lift += L; drag += D; separated += sep / (2 * N);
            }
        }
        const double qS = std::max(1.0, out.q * geo.area);
        out.cl = lift / qS; out.cd = drag / qS; out.stall = separated;
        out.buffet = clamp(1.2 * separated + smooth(0.79, 0.86, out.mach), 0, 1);
    }

    void body(const Vec3& v, const Vec3& w, const Environment& env, const Vec3& cg) {
        const double S = geo.area;
        // Fuselage, canopy, slots, dolly and skid drag.
        double cd = 0.0040 + 0.0012 + 0.006 * skid + (dolly ? 0.022 : 0);
        cd += out.mach > 0.80 ? 4.0 * std::pow(out.mach - 0.80, 2.0) : 0;
        if (out.tas > 1) {
            const Vec3 dir = v * (-1 / out.tas);
            add(dir * (out.q * S * cd), {0, dolly ? -0.12 : 0.0, 0}, cg);
        }
        // Slender body: side force and the usual destabilising yaw and pitch moments.
        out.force.z += -out.q * S * 0.22 * out.beta;
        out.moment.y += out.q * S * geo.span * 0.030 * out.beta;
        out.moment.z += out.q * S * meanChord() * 0.10 * std::sin(out.alpha) * std::cos(out.alpha);

        // Fin and rudder. Positive rudder pushes the tail right and the nose left.
        const Vec3 pos{geo.finX, geo.finY, 0};
        const Vec3 u = v + cross(w, pos - cg);
        const double s2 = u.x * u.x + u.z * u.z;
        if (s2 > 1) {
            const double b = std::atan2(u.z, std::max(0.1, u.x));
            const double sep = smooth(18 * RAD, 26 * RAD, std::fabs(b));
            const double lin = -2.6 * b + 1.25 * rudder * (1 - 0.4 * smooth(0.82, 0.90, out.mach));
            const double cz = lin * (1 - sep) - 1.0 * std::sin(2 * b) * 0.6 * sep;
            const double q = 0.5 * env.rho * s2 * geo.finArea * clamp(fin, 0, 1);
            add({-q * (0.009 + 0.12 * cz * cz), 0, q * cz}, pos, cg);
        }
    }
};
}  // namespace me163
