// Landing skid and wingtip contact. DCS handles the wheels; the skid is not a wheel,
// so its ground reaction is computed here and added to the flight model forces.
#pragma once
#include "me163_core.h"

namespace me163 {

struct GroundState {
    double height = 1000;      // aircraft origin above the surface, m
    Vec3 up{0, 1, 0};          // world up in body axes
    Vec3 v, w;                 // ground velocity and angular velocity, body axes
};

class SkidGear {
public:
    Vec3 force, moment;        // body axes, moment about cg
    double load = 0;           // N on the skid
    double hullLoad = 0;       // N on the fuselage
    double impact = 0;         // highest closing speed at touchdown, m/s
    double peakLoad = 0;
    bool tipContact = false;

    // extension: 0 retracted, 1 down. active is false while the dolly is still attached.
    void step(const GroundState& g, const Vec3& cg, double extension, bool active) {
        force = moment = Vec3{};
        load = hullLoad = 0;
        tipContact = false;
        if (active) {
            // Skid outline and its movement when raised, measured from the 3D model. It hinges at the front.
            static const struct { Vec3 p; double rise; } pts[] = {
                {{1.107, -0.719, 0}, 0.01},
                {{0.70, -0.925, -0.10}, 0.06},   {{0.70, -0.925, 0.10}, 0.06},
                {{-0.20, -0.915, -0.10}, 0.165}, {{-0.20, -0.915, 0.10}, 0.165}};
            // An oleo gives the lowered skid its travel; retracted, the hull rests on a stiff skid.
            const double k = extension > 0.9 ? 90e3 : 220e3;
            const double c = extension > 0.9 ? 11e3 : 14e3;
            for (const auto& s : pts) load += contact(s.p + Vec3{0, s.rise * (1 - extension), 0}, k, c, 0.32, 0.50, g, cg);
        }
        // The hull itself, for steep or nose-low arrivals. Stiff and well damped, so it stops rather than bounces.
        static const Vec3 hull[] = {{2.176, 0, 0}, {1.60, -0.380, 0}, {1.20, -0.623, 0}, {0, -0.829, 0},
                                    {-1.00, -0.703, 0}, {-2.00, -0.593, 0}, {-3.20, -0.536, 0},
                                    {0.309, 0.775, 0}, {-2.865, 1.610, 0}};
        for (const Vec3& p : hull) hullLoad += contact(p, 260e3, 24e3, 0.45, 0.65, g, cg);
        // The parked aircraft leans on the skid bump under the wing, 0.18 m inside the tip. Banked by more than about 19 degrees
        // the tip itself is lower. Only the lower of the two touches, so the wing is never held by two springs at once.
        for (int side = -1; side <= 1; side += 2) {
            const Vec3 bump{-1.236, -0.005, side * 4.42}, tip{-1.24, 0.057, side * 4.60};
            const auto high = [&](const Vec3& p) { return p.x * g.up.x + p.y * g.up.y + p.z * g.up.z; };
            if (contact(high(bump) <= high(tip) ? bump : tip, 25e3, 3e3, 0.35, 0.35, g, cg) > 0) tipContact = true;
        }
        peakLoad = std::max(peakLoad, load);
    }

private:
    double contact(const Vec3& p, double k, double c, double muX, double muZ, const GroundState& g, const Vec3& cg) {
        const double depth = -(g.height + p.x * g.up.x + p.y * g.up.y + p.z * g.up.z);
        if (depth <= 0 || depth > 1.5) return 0;
        const Vec3 u = g.v + cross(g.w, p - cg);
        const double closing = -(u.x * g.up.x + u.y * g.up.y + u.z * g.up.z);
        if (depth < 0.05) impact = std::max(impact, closing);
        const double n = clamp(k * depth + c * closing * smooth(0, 0.02, depth), 0, 120e3);
        // Sliding friction fades out at walking pace so that the parked aircraft does not jitter.
        const Vec3 slide = u + g.up * closing;
        const double s = std::sqrt(slide.x * slide.x + slide.y * slide.y + slide.z * slide.z);
        const double fade = 1 / (s + 0.25);
        const Vec3 f = g.up * n + Vec3{-muX * n * slide.x * fade, -muX * n * slide.y * fade, -muZ * n * slide.z * fade};
        force += f;
        moment += cross(p - cg, f);
        return n;
    }
};

// Tail wheel steering from the pedals. Full travel is for taxiing only: the angle fades as speed builds,
// down to 5 degrees at takeoff speed. Small pedal
// movements near the middle steer gently, and the wheel follows the pedals at a limited rate.
class TailSteering {
public:
    double angle = 0;          // rad, same sign as the pedals

    // yawRate: rad/s, + nose left. The wheel trails a little against a swing, which takes the edge off it.
    void step(double dt, double pedal, double speed, double yawRate) {
        const double wheelbase = 3.465, sideways = 1.0 * 9.81;                 // [tuned] m, m/s2
        const double most = clamp(sideways * wheelbase / (speed * speed + 1e-3), 5 * RAD, 30 * RAD);
        const double p = clamp(pedal, -1, 1);
        const double target = (0.6 * p + 0.4 * p * p * p) * most
                            - clamp(0.35 * yawRate, -4 * RAD, 4 * RAD) * smooth(3, 10, std::fabs(speed));
        angle += clamp(target - angle, -40 * RAD * dt, 40 * RAD * dt);
    }
};

// Stand-in for the DCS wheels. It only works while DCS reports no load on a wheel that is
// plainly below the surface, so the aircraft cannot sink through the runway.
class WheelBackup {
public:
    Vec3 force, moment;        // body axes, moment about cg
    double load[3] = {};       // tail, left, right
    double roll[3] = {};       // rolling speed, m/s
    bool active = false;

    // present: wheel exists and is down. dcsLoad: what DCS says each wheel carries. steer: rad, + turns the nose left (the wheel heads right, so the tail goes right).
    void step(double dt, const GroundState& g, const Vec3& cg, const bool present[3], const double dcsLoad[3], double steer) {
        static const Vec3 pts[] = {{-3.195, -0.894, 0}, {0.27, -1.075, -0.4875}, {0.27, -1.075, 0.4875}};
        force = moment = Vec3{};
        bool sunk = false, carried = false;
        for (int i = 0; i < 3; ++i) {
            load[i] = roll[i] = 0;
            if (!present[i]) continue;
            carried = carried || dcsLoad[i] > 100;
            sunk = sunk || depth(pts[i], g) > 0.04;
        }
        missing_ = carried ? 0 : sunk ? missing_ + dt : missing_;
        if (carried) active = false;
        else if (missing_ > 0.03) active = true;
        if (!active) return;
        for (int i = 0; i < 3; ++i) {
            const double d = depth(pts[i], g);
            if (!present[i] || d <= 0 || d > 1.5) continue;
            const Vec3 u = g.v + cross(g.w, pts[i] - cg);
            const double closing = -(u.x * g.up.x + u.y * g.up.y + u.z * g.up.z);
            const double k = i == 0 ? 120e3 : 330e3, c = i == 0 ? 5e3 : 15e3;
            const double n = clamp(k * d + c * closing * smooth(0, 0.02, d), 0, i == 0 ? 25e3 : 90e3);
            const double a = i == 0 ? steer : 0;                       // wheel heading in the ground plane
            const double along = u.x * std::cos(a) + u.z * std::sin(a);
            const double across = -u.x * std::sin(a) + u.z * std::cos(a);
            const double fa = -0.03 * n * std::tanh(along * 2);
            const double fc = -0.65 * n * std::tanh(across * 1.5);
            const Vec3 f = g.up * n + Vec3{fa * std::cos(a) - fc * std::sin(a), 0, fa * std::sin(a) + fc * std::cos(a)};
            force += f;
            moment += cross(pts[i] - cg, f);
            load[i] = n;
            roll[i] = along;
        }
    }

private:
    double missing_ = 0;
    static double depth(const Vec3& p, const GroundState& g) {
        return -(g.height + p.x * g.up.x + p.y * g.up.y + p.z * g.up.z);
    }
};
}  // namespace me163
