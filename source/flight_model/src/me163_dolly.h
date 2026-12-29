// The take-off dolly after its release: it falls, hits the ground, bounces, rolls on behind the aircraft and comes to rest.
// Dropped too low it does what the pilots were warned about: it comes back up and hits the belly.
// The height for that, and what the hit does, are in me163_failures.h. This file only moves the dolly and never touches the aircraft.
// No DCS types. World axes: y up. Aircraft and dolly axes: x forward, y up, z right. SI units, radians.
// [est] = our estimate, to be tuned by eye.
#pragma once
#include "me163_core.h"

namespace me163 {

struct Quat {                                            // own axes to world axes
    double x = 0, y = 0, z = 0, w = 1;
    Vec3 out(const Vec3& v) const { const Vec3 u{x, y, z}, t = cross(u, v) * 2; return v + t * w + cross(u, t); }
    Vec3 in(const Vec3& v) const { return Quat{-x, -y, -z, w}.out(v); }
    void turn(const Vec3& r) {                           // by a small angle about its own axes
        const Quat o = *this; const Vec3 a = r * 0.5;
        x = o.x + o.w * a.x + o.y * a.z - o.z * a.y; y = o.y + o.w * a.y + o.z * a.x - o.x * a.z;
        z = o.z + o.w * a.z + o.x * a.y - o.y * a.x; w = o.w - o.x * a.x - o.y * a.y - o.z * a.z;
        const double k = 1 / std::sqrt(x * x + y * y + z * z + w * w); x *= k; y *= k; z *= k; w *= k;
    }
};

struct Pose { Vec3 at, v; Quat q; Vec3 w; };             // the aircraft: place, speed (world), attitude, turning (own axes)

// DCS reports the ground only straight below the aircraft. The dolly trails along the same path, so the heights are remembered.
class GroundTrack {
public:
    void add(double x, double z, double height) {        // a point every two metres
        if (count_ > 0) { const P& p = ring_[(count_ - 1) % N]; if ((x - p.x) * (x - p.x) + (z - p.z) * (z - p.z) < 4) return; }
        ring_[count_++ % N] = {x, z, height};
    }
    double height(double x, double z) const {            // on the nearest piece of the path
        if (count_ == 0) return 0;
        const P* a = &ring_[(count_ - 1) % N];
        double best = (x - a->x) * (x - a->x) + (z - a->z) * (z - a->z), h = a->h;
        for (long i = count_ - 2; i >= std::max(0L, count_ - N); --i) {
            const P* b = &ring_[i % N];
            const double ux = b->x - a->x, uz = b->z - a->z;
            const double k = clamp(((x - a->x) * ux + (z - a->z) * uz) / (ux * ux + uz * uz), 0, 1);
            const double dx = a->x + k * ux - x, dz = a->z + k * uz - z, d = dx * dx + dz * dz;
            if (d < best) { best = d; h = a->h + k * (b->h - a->h); }
            a = b;
        }
        return h;
    }
private:
    struct P { double x, z, h; };
    static constexpr long N = 1024;                      // the last two kilometres
    P ring_[N] = {};
    long count_ = 0;
};

class FallingDolly {
public:
    // ---- to be tuned by eye
    static constexpr double bounce = 0.60;               // [est] share of the falling speed that comes back
    static constexpr double dragArea = 0.30;             // [est] m2, two tyres and the axle across the wind: how fast it falls behind
    static constexpr double push = 0.8;                  // [est] m/s downwards at release
    static constexpr double grip = 0.60;                 // [est] tyre on grass or concrete
    static constexpr double rolling = 0.045;             // [est] rolling resistance, share of the load

    // ---- measures of the model
    static constexpr double mass = Model::dollyMass, wheelR = 0.35, halfTrack = 0.4875, tread = 0.06, side = 0.575, sideR = 0.28;
    static constexpr double homeX = 0.27, homeY = -0.725;       // axle while it hangs on the skid
    static constexpr double bellyX = -1.00, bellyY = -0.76;     // axle when it meets the keel behind the skid, under the T-Stoff tank
    static constexpr double range = 600;                 // m, travel of the three place arguments each way. Hidden beyond that
    static constexpr int firstArg = 720, args = 8;       // 720 shown, 721 forward, 722 up, 723 right, 724 yaw, 725 roll, 726 pitch (-1..1), 727 wheels (0..1)

    // ---- results
    enum class Phase { None, Free, Under, ComingUp, Resting };
    Phase phase = Phase::None;
    bool hitGround = false, struck = false;
    int bounces = 0;
    double age = 0, impact = 0, behind = 0, highest = 0; // s; m/s and m behind the aircraft at the first touch; m, highest hop
    double arg[args] = {};                               // the picture of this moment
    Vec3 pos, vel;                                       // world
    bool shown() const { return phase != Phase::None; }

    // low: it will come back up and hit the aircraft
    void release(const Pose& a, bool low) {
        *this = FallingDolly{};
        phase = low ? Phase::Under : Phase::Free;
        const Vec3 home{homeX, homeY, 0};
        q_ = a.q;
        pos = a.at + q_.out(home);
        vel = a.v + q_.out(cross(a.w, home) + Vec3{0, -push, 0});
        w_ = a.w + Vec3{0.12, 0, 0.3};                   // [est] it never leaves quite level
        spin_[0] = spin_[1] = -q_.in(vel).x / wheelR;    // the wheels still turn from the take-off run
        picture(a);                                      // in the same moment as the attached one disappears
    }

    // Once per step. The aircraft and the dolly belong to the same moment when this is called; afterwards the dolly is dt ahead.
    void step(double dt, double rho, const Pose& a, const GroundTrack& ground) {
        if (phase == Phase::None || dt <= 0) return;
        if (phase == Phase::Under || phase == Phase::ComingUp) guide(a, ground);
        picture(a);
        if (phase == Phase::None) return;
        age += dt;
        turned_ += 0.5 * (spin_[0] + spin_[1]) * dt - w_.z * dt;
        if (phase == Phase::Under) { pos.y += vel.y * dt - 0.5 * G * dt * dt; vel.y -= G * dt; q_.turn(w_ * dt); }
        else if (phase == Phase::ComingUp) { up_ += dt; q_.turn(w_ * dt); }
        else if (phase == Phase::Free) {
            const int n = std::max(1, static_cast<int>(std::ceil(dt / 0.0005)));
            for (int i = 0; i < n && phase == Phase::Free; ++i) move(dt / n, rho, a, ground);
        }
    }

    // How high the aircraft will be above its present height over the ground when a dolly dropped now touches down. h: wheels above the ground, climb: m/s
    static double riseUntilTouch(double h, double climb) {
        const double v = climb - push;
        return climb * (v + std::sqrt(v * v + 2 * G * std::max(0.0, h))) / G;
    }

    // Place and attitude as seen from the aircraft, as model arguments. All zero when it is out of range. turned: the wheels about the axle, seen from the frame
    static void show(const Pose& a, const Vec3& pos, const Quat& q, double turned, double* arg) {
        const Vec3 r = a.q.in(pos - a.at);
        const double d[3] = {r.x - homeX, r.y - homeY, r.z};
        for (int i = 0; i < args; ++i) arg[i] = 0;
        if (std::max({std::fabs(d[0]), std::fabs(d[1]), std::fabs(d[2])}) > range) return;
        // attitude = yaw, then roll, then pitch, in the order the model turns
        const Vec3 ex = a.q.in(q.out({1, 0, 0})), ey = a.q.in(q.out({0, 1, 0})), ez = a.q.in(q.out({0, 0, 1}));
        arg[0] = 1;
        for (int i = 0; i < 3; ++i) arg[1 + i] = d[i] / range;
        arg[4] = std::atan2(ez.x, ez.z) / PI;
        arg[5] = std::asin(clamp(-ez.y, -1, 1)) / PI;
        arg[6] = std::atan2(ex.y, ey.y) / PI;
        arg[7] = -turned / (2 * PI) - std::floor(-turned / (2 * PI));
    }

    double energy(double ground) const {                 // J, for the tests: it must never grow after the release
        return 0.5 * mass * (vel.x * vel.x + vel.y * vel.y + vel.z * vel.z) + mass * G * (pos.y - ground)
             + 0.5 * (I * (w_.x * w_.x + w_.y * w_.y) + frameI * w_.z * w_.z + wheelI * (spin_[0] * spin_[0] + spin_[1] * spin_[1]));
    }
    double lowest() const { return lowest(pos, q_); }    // underside of the tyres, world height
    static double lowest(const Vec3& p, const Quat& q) {
        const double t = std::min(1.0, std::fabs(q.in({0, 1, 0}).z)), flat = std::sqrt(1 - t * t);
        return p.y - std::max((halfTrack + tread) * t + wheelR * flat, side * t + sideR * flat);
    }

private:
    static constexpr double G = 9.80665;
    static constexpr double I = 15, frameI = 1.5, wheelI = 0.9;        // [est] kg m2: across the axle, the frame about the axle, each wheel
    static constexpr double frameKg = 30, frameDown = 0.10;            // [est] the frame hangs below the axle
    Quat q_;
    Vec3 w_;                                             // own axes; z is the frame swinging about the axle
    double spin_[2] = {};                                // each wheel about the axle, + = the same way as w_.z, so rolling forward is -
    double turned_ = 0, still_ = 0, top_ = 0;
    bool touching_ = false;
    double up_ = 0, upTime_ = 0; Vec3 from_;             // coming up: s since the ground, s it takes, where it started as seen from the belly
    double seenX_ = 1e18, seenZ_ = 0, seenH_ = 0;

    // Dropped too low. It stays under the aircraft while it falls, and is thrown up from the ground so that it meets the belly:
    // its path is worked out from the belly backwards, as a throw against gravity, and therefore cannot miss whatever the pilot does.
    void guide(const Pose& a, const GroundTrack& ground) {
        const Vec3 belly = a.at + a.q.out({bellyX, bellyY, 0});
        if (phase == Phase::Under) {
            const Vec3 home = a.at + a.q.out({homeX, homeY, 0}), nose = a.q.out({1, 0, 0});
            const double level = std::max(0.05, std::sqrt(nose.x * nose.x + nose.z * nose.z)), lag = 0.35 * age * age / level;
            pos.x = home.x - lag * nose.x; pos.z = home.z - lag * nose.z; vel.x = a.v.x; vel.z = a.v.z;
            const double h = ground.height(pos.x, pos.z);
            if (lowest() > h && pos.y < belly.y + 1) return;
            hitGround = true; impact = -vel.y; behind = lag; phase = Phase::ComingUp; pos.y += std::max(0.0, h - lowest());
            from_ = pos - belly;
            const double gap = std::max(0.02, -from_.y);
            upTime_ = std::min(0.35 + 0.03 * gap, 0.6 * std::sqrt(2 * gap / G));        // [est]
            w_ = {upTime_ > 0.15 ? 25 * RAD / upTime_ : 0, 0.5, -6};                      // one wheel up, frame tumbling
        }
        if (up_ < upTime_) {
            const double k = up_ / upTime_;
            pos = belly + from_ * (1 - k) + Vec3{0, 0.5 * G * up_ * (upTime_ - up_), 0};
            return;
        }
        struck = true; phase = Phase::Free; pos = belly;
        vel = a.v + a.q.out(cross(a.w, {bellyX, bellyY, 0}) + Vec3{-6, -3.5, 0.8});       // [est] knocked down and back
        w_ = {3, 1, -9};
    }

    void picture(const Pose& a) {
        show(a, pos, q_, turned_, arg);
        if (arg[0] == 0) phase = Phase::None;             // out of sight for good
    }

    void move(double h, double rho, const Pose& a, const GroundTrack& ground) {
        if ((pos.x - seenX_) * (pos.x - seenX_) + (pos.z - seenZ_) * (pos.z - seenZ_) > 0.04) { seenX_ = pos.x; seenZ_ = pos.z; seenH_ = ground.height(pos.x, pos.z); }
        const double speed = std::sqrt(vel.x * vel.x + vel.y * vel.y + vel.z * vel.z);
        Vec3 force = vel * (-0.5 * rho * dragArea * speed) + Vec3{0, -mass * G, 0}, moment = w_ * (-0.03 * speed);
        double drive[2] = {};
        bool contact = false;
        const Vec3 up = q_.in({0, 1, 0});
        const double m = std::sqrt(up.x * up.x + up.y * up.y);
        const auto touch = [&](int wheel, double z, double r, double k, double c) {       // lowest point of a circle around the axle
            const Vec3 p = m > 0.02 ? Vec3{-r * up.x / m, -r * up.y / m, z} : Vec3{0, 0, z};
            const double depth = seenH_ - (pos.y + q_.out(p).y);
            if (depth <= 0) return;
            contact = true;
            const Vec3 s = vel + q_.out(cross(Vec3{w_.x, w_.y, spin_[wheel]}, p));
            const double rim = 1 + (depth / 0.07) * (depth / 0.07);                            // beyond a few centimetres the tyre is flat and the rim carries
            const double load = clamp((k * depth - c * s.y) * rim, 0, 400e3), slip = std::sqrt(s.x * s.x + s.z * s.z);
            const double f = grip * load * std::tanh(slip / 0.5) / std::max(slip, 1e-6);
            const Vec3 F{-f * s.x, load, -f * s.z}, M = cross(p, q_.in(F));
            force += F; moment.x += M.x; moment.y += M.y; drive[wheel] += M.z - rolling * load * r * std::tanh(spin_[wheel] / 2);      // the wheel turns freely on the axle
        };
        // spring and damper of one wheel for the wanted bounce
        static const double k = 500e3, L = -std::log(bounce), c = 2 * L / std::sqrt(L * L + PI * PI) * std::sqrt(k * mass / 2);
        for (int i = 0; i < 2; ++i) {
            const double z = i ? halfTrack : -halfTrack;
            touch(i, z - tread, wheelR, k / 2, c / 2); touch(i, z + tread, wheelR, k / 2, c / 2);
            touch(i, i ? side : -side, sideR, k / 4, c / 2);                                // lying on its side
        }
        // the frame swings about the axle, and the wheels drag it along a little
        const Vec3 pull = q_.in(Vec3{0, -G, 0} - force * (1 / mass));
        moment.z += clamp(frameKg * frameDown * pull.x, -400, 400);
        for (int i = 0; i < 2; ++i) { const double b = 1.0 * std::tanh((spin_[i] - w_.z) / 3); moment.z += b; spin_[i] += (drive[i] - b) / wheelI * h; }
        if (contact) moment = moment + w_ * -2.0;

        vel += force * (h / mass);
        pos += vel * h;
        // turning wheels are a gyroscope: they keep the axle steady in the air
        const double turn = ((frameI * w_.z + wheelI * (spin_[0] + spin_[1])) / I - w_.z) * h, sn = std::sin(turn), cs = std::cos(turn);
        w_ = Vec3{w_.x * cs - w_.y * sn, w_.x * sn + w_.y * cs, w_.z} + Vec3{moment.x / I, moment.y / I, moment.z / frameI} * h;
        q_.turn(w_ * h);

        const double gap = lowest() - seenH_;
        if (contact) {
            if (!hitGround) { hitGround = true; impact = -vel.y; behind = -a.q.in(pos - a.at).x; }
            if (!touching_ && top_ > 0.10) ++bounces;
            top_ = 0;
        } else if (hitGround) { top_ = std::max(top_, gap); highest = std::max(highest, gap); }
        touching_ = contact;
        const double turning = std::fabs(w_.x) + std::fabs(w_.y) + std::fabs(w_.z), calm = age > 40 ? 8 : 1;      // ends a slow last wobble
        still_ = gap < 0.02 && speed < 0.15 * calm && turning < 0.3 * calm ? still_ + h : 0;
        if (still_ > 0.4) { phase = Phase::Resting; vel = w_ = Vec3{}; spin_[0] = spin_[1] = 0; }
    }
};

}  // namespace me163
