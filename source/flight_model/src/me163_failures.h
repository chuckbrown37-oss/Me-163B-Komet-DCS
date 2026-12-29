// What breaks the aircraft: too much g, too much speed, a hard landing, a slammed throttle.
#pragma once
#include <cstdint>
#include <cstdio>
#include "me163_core.h"
#include "me163_dolly.h"
#include "me163_ground.h"

namespace me163 {

// ================================================================ the limits. S = from a source, E = our estimate, to be tuned.
struct Limits {
    // g, taken from the lift and smoothed, so that one-frame spikes do not count. Ignored on the ground.
    static constexpr double gSmooth = 0.10;       // s   E
    static constexpr double gStrain = 7.0;        // E   shaking starts
    static constexpr double gBend = 8.5;          // E   held for gBendTime: lasting wing damage
    static constexpr double gBendTime = 0.3;      // s   E
    static constexpr double gBreak = 11.0;        // E   a wing fails
    static constexpr double gBreakNeg = -6.0;     // E   a wing fails. One account has Dittmar recovering from -11 g in an Me 163 A, a different version.
    // indicated airspeed, km/h. 900 is the published never-exceed speed (S): nothing breaks there.
    static constexpr double iasDamage = 1000;     // E   damage grows from here
    static constexpr double iasBreak = 1100;      // E   breaks up
    static constexpr double iasDamageTime = 10;   // s   E   from sound to half strength just below iasBreak
    // landing flaps, km/h indicated. Chosen: damage from a little above 300, torn off near 400.
    // Wear per second = share the flaps are down * ((speed - flapSafe) / (flapTear - flapSafe)) ^ flapPower / flapTime. It adds up over the flight; flaps that are up never wear.
    static constexpr double flapSafe = 310;       // E   no wear up to here
    static constexpr double flapTear = 400;       //     full flaps last flapTime at this speed
    static constexpr double flapTime = 1.0;       // s   E
    static constexpr double flapPower = 4;        // E
    static constexpr double flapBend = 0.5;       // E   wear at which they are bent; at 1 they tear off
    static constexpr double flapBent = 0.6;       // E   share of lift, drag and pitch effect that bent flaps keep
    static constexpr double flapSecond = 0.35;    // s   E   the second one follows the first
    // speed towards the ground at touchdown, m/s
    static constexpr double sinkFine = 3.5;       // E   was 3.0; a bounce in test flight 5 reached 3.1
    static constexpr double sinkCollapse = 5.0;   // E   above: the skid (or dolly) collapses; between the two it is damaged
    static constexpr double sinkBreak = 8.0;      // E   above: the airframe breaks
    static constexpr double hitAlways = 12.0;     // E   the same without a flight before it, for example a drop from a building
    static constexpr double airTime = 1.5;        // s   E   in the air at least this long, or it is a bump, not a landing. The 3.6 m drop in flight 7 took 0.9 s.
    static constexpr double landingTime = 1.0;    // s   E   after the first touch, tail and nose still count as part of the landing
    // propellant: an RAF report says an explosion always followed a crash with propellant on board (S)
    static constexpr double fuelExplodes = 50;    // kg  E
    // dolly let go too near the ground: it bounces back up, hits the belly and breaks a T-Stoff line, as happened to Poehs on 30 December 1943 (S)
    static constexpr double dollyDrop = 5.0;      // m   E   wheels above the ground at the release. The right height was 6 to 9 m, 20 to 30 ft (S)
    static constexpr double dollyReach = 15.0;    // m   E   it goes well after all in a climb so steep that the wheels are already this high when the dolly reaches the ground
    // throttle, engine running only
    static constexpr int throttle = 1;            // the chosen setting. 0: off, 1: usually cuts out, sometimes explodes, 2: always explodes
    static constexpr double slamMove = 0.60;      // E   share of the full lever travel ...
    static constexpr double slamWindow = 0.30;    // s   E   ... within this time. That is idle to full in about half a second.
    static constexpr double roughTime = 0.8;      // s   E   rough burning, the warning, before the outcome
    static constexpr double openExplodes = 0.10;  // E   chances after a slam open; the rest is luck
    static constexpr double openCutsOut = 0.80;   // E
    static constexpr double chopCutsOut = 0.50;   // E   after a chop, which never explodes
    // relight
    static constexpr bool relightOn = true;
    static constexpr double relightWait = 120;    // s   S   Hollway and pilotfriend both give about two minutes
};

struct DamageEvent { int element; double integrity; };      // element -1: fire

class Failures {
public:
    enum Cause { None, Bend, WingG, Speed, BreakUp, SkidBent, SkidGone, HullHit, Airframe, Exploded, SlamOpen, SlamShut, CutOut, EngineBlew, Relight, FlapsBent, FlapsTorn, CauseCount };

    bool skidBent = false, skidGone = false, exploded = false, broken = false;
    double strain = 0;            // 0..1, shaking from g
    double rough = 0;             // s of rough burning left
    double cooling = 0;           // s until the engine may be lit again
    int notice = 0, noticeCount = 0;         // last cause to tell the pilot, and how many there have been
    double g = 1, worstSink = 0;
    double flapWear = 0;          // 0 whole .. 1 torn off
    double flapKmh = 0; int flapSide = 0;    // speed at the last flap damage, and which went first: -1 left, 1 right, 0 both
    std::uint32_t seed = 1;

    // Will a dolly dropped now come back up and hit the aircraft? wheels: m above the ground, climb: m/s
    static bool dollyTooLow(double wheels, double climb) { return wheels < Limits::dollyDrop && wheels + FallingDolly::riseUntilTouch(wheels, climb) < Limits::dollyReach; }
    static constexpr int DollyHit = 20;      // cause number for the pilot's message, outside the list above
    bool dollyStrike = false;                // set by the caller: the dolly has hit the belly

    // event(element, integrity) hands damage to DCS, note(text) writes the log
    double skidLower = 1;      // from SkidGear: 1 = hanging free
    template <class Event, class Note>
    void step(double dt, double time, Model& m, const GroundState& gs, const Vec3& cg, bool touching, bool immortal, Event&& event, Note&& note) {
        cooling = m.engine.state == EngineState::Running && Limits::relightOn ? Limits::relightWait : std::max(0.0, cooling - dt);
        const bool settled = time > 2;                       // DCS places the aircraft during the first moments
        const double before = air_;
        const bool landing = settled && (before >= Limits::airTime || sinceArrival_ < Limits::landingTime);
        const double hit = contacts(m, gs, cg);
        const bool hull = hullHit_;
        if (touching || hit >= 0) { if (before >= Limits::airTime) sinceArrival_ = 0; air_ = 0; } else air_ += dt;
        sinceArrival_ += dt;
        g += ((touching ? 1.0 : m.normalG) - g) * (1 - std::exp(-dt / Limits::gSmooth));
        strain = settled ? smooth(Limits::gStrain, Limits::gBend, g) * 0.5 : 0;
        if (!settled) { g = 1; return; }
        if (exploded) return;
        char t[200];
        const auto tell = [&](Cause c, const char* what, double value, const char* unit) {
            snprintf(t, sizeof t, "ME163 FAILURE t %.1f: %s, %.1f %s; %.0f km/h, %.1f g, %.0f kg propellant%s", time, what, value, unit, m.out.ias * 3.6, g, m.propellant(),
                     immortal ? " (invulnerable, nothing done)" : "");
            note(t);
            if (!immortal) { notice = c; ++noticeCount; }
        };
        const auto wing = [&](int side, double k) {
            double& w = side < 0 ? m.wingL : m.wingR;
            if (immortal || k >= w) return;
            w = k;
            const int cell = side < 0 ? 23 : 24;                          // outer; +6 middle, +12 inner
            event(cell, k); event(cell + 6, k); event(cell + 12, k);
        };
        const auto explode = [&] {
            if (exploded || m.propellant() <= Limits::fuelExplodes || !once(Exploded)) return;
            const int why = notice;                                       // the pilot is told the cause as well: cause + 100
            tell(Exploded, "propellant explodes", m.propellant(), "kg");
            if (immortal) return;
            notice = why > 0 && why < 100 ? why + 100 : Exploded;
            exploded = true;
            m.engineHealth = 0; m.in.engineOn = false;
            wing(-1, 0); wing(1, 0); m.fin = 0;
            for (int e : {0, 3, 9, 10, 11, 43, 39, 55}) event(e, 0);
            event(-1, 0);
        };

        // ---- the dolly came back up
        if (dollyStrike && !dollyHit_) {
            dollyHit_ = true;
            snprintf(t, sizeof t, "ME163 FAILURE t %.1f: the dolly bounced back up and hit the belly; %.0f km/h, %.0f kg propellant%s", time, m.out.ias * 3.6, m.propellant(),
                     immortal ? " (invulnerable, nothing done)" : "");
            note(t);
            if (!immortal) { notice = DollyHit; ++noticeCount; m.engineHealth = 0; event(82, 0.4); event(8, 0.5); }
            explode();
        }
        // ---- g
        bendFor_ = g > Limits::gBend ? bendFor_ + dt : 0;
        const int side = m.in.roll < 0 ? 1 : -1;                          // the wing that carries more: rolling left loads the right one
        if ((g > Limits::gBreak || g < Limits::gBreakNeg) && once(WingG)) {
            tell(WingG, side < 0 ? "left wing fails" : "right wing fails", g, "g");
            wing(side, 0); once(Bend);
            if (!immortal) broken = true;
        } else if (bendFor_ > Limits::gBendTime && once(Bend)) {
            tell(Bend, "wings bent by g", g, "g");
            wing(-1, 0.75); wing(1, 0.75);
        }
        // ---- speed
        const double ias = m.out.ias * 3.6;
        if (ias > Limits::iasDamage) {
            if (once(Speed)) tell(Speed, "overspeed damage begins", ias, "km/h");
            over_ += dt * (ias - Limits::iasDamage) / (Limits::iasBreak - Limits::iasDamage) / Limits::iasDamageTime;
            const double k = std::max(0.5, 1 - 0.5 * over_);
            if (k < sent_ - 0.05 || (k <= 0.5 && sent_ > 0.5)) { sent_ = k; wing(-1, k); wing(1, k); if (!immortal) m.fin = std::min(m.fin, k); }
        }
        if (ias > Limits::iasBreak && once(BreakUp)) {
            tell(BreakUp, "breaks up from speed", ias, "km/h");
            wing(-1, 0); wing(1, 0);
            if (!immortal) { m.fin = 0; event(43, 0); event(39, 0); broken = true; }
        }
        // ---- landing flaps
        if (!immortal || !done_[FlapsTorn]) {
            const double over = (ias - Limits::flapSafe) / (Limits::flapTear - Limits::flapSafe);
            if (over > 0 && m.flap > 0 && !m.flapsGone()) flapWear += dt * m.flap * std::pow(over, Limits::flapPower) / Limits::flapTime;
        }
        const auto flapLine = [&](const char* what) {
            snprintf(t, sizeof t, "ME163 FLAPS t %.1f: %s, %.0f km/h, flaps %.0f%% down%s", time, what, ias, 100 * m.flap, immortal ? " (invulnerable, nothing done)" : "");
            note(t);
        };
        if (flapWear >= Limits::flapBend && flapWear < 1 && once(FlapsBent)) {
            flapLine("both bent");
            if (!immortal) { flapKmh = ias; flapSide = 0; flapLimitL_ = flapLimitR_ = Limits::flapBent; event(37, Limits::flapBent); event(38, Limits::flapBent); notice = FlapsBent; ++noticeCount; }
        }
        if (flapWear >= 1 && once(FlapsTorn)) {
            once(FlapsBent);
            const int first = m.flapL <= 0 ? 1 : m.flapR <= 0 ? -1 : random() < 0.5 ? -1 : 1;
            flapLine(first < 0 ? "left torn off" : "right torn off");
            if (!immortal) { flapKmh = ias; flapSide = first; (first < 0 ? flapLimitL_ : flapLimitR_) = 0; event(first < 0 ? 37 : 38, 0); flapNext_ = Limits::flapSecond; notice = FlapsTorn; ++noticeCount; }
        }
        if (flapNext_ > 0 && (flapNext_ -= dt) <= 0) {
            const bool left = flapSide > 0;                               // the other one
            if ((left ? m.flapL : m.flapR) > 0) { flapLine(left ? "left torn off too" : "right torn off too"); event(left ? 37 : 38, 0); }
            flapLimitL_ = flapLimitR_ = 0;
        }
        if (m.flapL > flapLimitL_) m.flapL = std::max(flapLimitL_, m.flapL - dt / 0.12);      // within a tenth of a second, not in one step
        if (m.flapR > flapLimitR_) m.flapR = std::max(flapLimitR_, m.flapR - dt / 0.12);
        if (m.flapsGone() && m.in.flapPump < 0) m.in.flapPump = m.flap;                       // nothing left to move
        // ---- landing
        if (hit >= 0 && (landing || hit > Limits::hitAlways)) {
            worstSink = std::max(worstSink, hit);
            if (hit > Limits::sinkBreak && once(Airframe)) {
                once(SkidGone); once(SkidBent); once(HullHit);
                tell(Airframe, hull ? "airframe breaks, hull hit" : "airframe breaks, hard landing", hit, "m/s");
                if (!immortal) { broken = skidGone = true; m.engineHealth = 0; wing(-1, 0.2); wing(1, 0.2); event(55, 0); event(11, 0); }
                explode();
            } else if (hull && hit > Limits::sinkFine && once(HullHit)) {
                tell(HullHit, "hull damaged at touchdown", hit, "m/s");
                if (!immortal) event(82, 0.5);
            } else if (!hull && hit > Limits::sinkCollapse && once(SkidGone)) {
                once(SkidBent);
                tell(SkidGone, m.dolly ? "dolly collapses" : "skid collapses", hit, "m/s");
                if (!immortal) { skidGone = true; event(8, 0); }
                explode();
            } else if (!hull && hit > Limits::sinkFine && once(SkidBent)) {
                tell(SkidBent, m.dolly ? "dolly damaged" : "skid damaged", hit, "m/s");
                if (!immortal) { skidBent = true; event(8, 0.5); }
            }
        }
        if (broken && (touching || hit >= 0)) explode();                  // a wreck that reaches the ground with propellant on board
        if (skidGone) { m.in.gearDown = false; m.skid = approach(m.skid, 0, dt * 6); }

        // ---- throttle
        runFor_ = m.engine.state == EngineState::Running ? runFor_ + dt : 0;
        if (rough > 0) {
            rough -= dt;
            if (m.engine.state != EngineState::Running) rough = 0, slam_ = 0;
            else if (rough <= 0) {
                const double dice = random();
                const bool open = slam_ > 0;
                if (Limits::throttle == 2 || (open && dice < Limits::openExplodes)) {
                    tell(EngineBlew, "engine explodes", 100 * std::fabs(slam_), "% lever");
                    if (!immortal) { m.engineHealth = 0; m.engine.state = EngineState::FlamedOut; event(11, 0); explode(); }
                } else if (dice < (open ? Limits::openExplodes + Limits::openCutsOut : Limits::chopCutsOut)) {
                    tell(CutOut, "engine cuts out", 100 * std::fabs(slam_), "% lever");
                    if (!immortal) m.engine.state = EngineState::FlamedOut;
                } else { snprintf(t, sizeof t, "throttle slam at t %.1f got away with it", time); note(t); }
                slam_ = 0;
            }
        }
    }

    // Called once per step with the lever as the axis put it. held: a key moves the lever, or the position is new after a spawn or a pause.
    template <class Note> void lever(double dt, double value, bool held, const Model& m, Note&& note) {
        slow_ = held || fresh_ ? value : slow_ + (value - slow_) * (1 - std::exp(-dt / 0.03));      // swallows one-frame axis noise
        if (held || fresh_) { count_ = 0; fresh_ = false; }
        clock_ += dt;
        if (count_ == 0 || clock_ - at(count_ - 1).t >= 0.015) push(clock_, slow_);
        if (Limits::throttle == 0 || rough > 0 || runFor_ < 1.0 || exploded) return;
        double move = 0;
        for (int i = count_ - 1; i >= 0 && clock_ - at(i).t <= Limits::slamWindow; --i)
            if (std::fabs(slow_ - at(i).v) > std::fabs(move)) move = slow_ - at(i).v;
        fastest = std::max(fastest, std::fabs(move));
        if (std::fabs(move) < Limits::slamMove) return;
        slam_ = move; rough = Limits::roughTime; count_ = 0;
        char t[120]; snprintf(t, sizeof t, "throttle %s: %.0f%% of its travel in %.1f s, engine burns roughly", move > 0 ? "slammed open" : "chopped", 100 * std::fabs(move), Limits::slamWindow);
        note(t);
        notice = move > 0 ? SlamOpen : SlamShut; ++noticeCount;
    }
    void forgetLever() { fresh_ = true; }
    double fastest = 0;           // largest lever move seen within the window, for tests

    // May the engine be started now? A refusal tells the pilot why.
    template <class Note> bool mayStart(const Model& m, Note&& note) {
        if (!Limits::relightOn || cooling <= 0 || m.engine.state == EngineState::Running) return true;
        char t[120]; snprintf(t, sizeof t, "engine start refused: %.0f s to wait after the shutdown", cooling);
        note(t); notice = Relight; ++noticeCount;
        return false;
    }

private:
    bool done_[CauseCount] = {};
    bool once(Cause c) { if (done_[c]) return false; return done_[c] = true; }
    double air_ = 0, sinceArrival_ = 99, bendFor_ = 0, over_ = 0, sent_ = 1, runFor_ = 0, slam_ = 0;
    double flapLimitL_ = 1, flapLimitR_ = 1, flapNext_ = 0;
    bool dollyHit_ = false;
    bool was_[12] = {}, hullHit_ = false;

    // Closing speed of the hardest new contact in this step, or -1 for none.
    double contacts(const Model& m, const GroundState& g, const Vec3& cg) {
        struct P { Vec3 p; bool hull, on; };
        const Vec3 at = SkidLink::at(SkidLink::angle(m.skid, skidLower));
        const bool skid = !m.dolly;
        const P pts[12] = {
            {Vec3{0.70, -0.925, 0} + at, false, skid}, {Vec3{-0.20, -0.915, 0} + at, m.skid < 0.9, skid},      // raised, the skid no longer cushions the hull
            {{0.27, -1.075, -0.4875}, false, m.dolly}, {{0.27, -1.075, 0.4875}, false, m.dolly}, {{-3.195, -0.894, 0}, false, m.dolly || m.skid > 0.9},
            {{2.176, 0, 0}, true, true}, {{1.60, -0.380, 0}, true, true}, {{1.20, -0.623, 0}, true, true}, {{-2.00, -0.593, 0}, true, true}, {{-3.20, -0.536, 0}, true, true},
            {{0.309, 0.775, 0}, true, true}, {{-2.865, 1.610, 0}, true, true}};
        double worst = -1; hullHit_ = false;
        for (int i = 0; i < 12; ++i) {
            const Vec3& p = pts[i].p;
            const double depth = -(g.height + p.x * g.up.x + p.y * g.up.y + p.z * g.up.z);
            const bool in = pts[i].on && depth > 0 && depth <= 1.5;
            if (in && !was_[i]) {
                const Vec3 u = g.v + cross(g.w, p - cg);
                const double closing = -(u.x * g.up.x + u.y * g.up.y + u.z * g.up.z);
                if (closing > worst) { worst = closing; hullHit_ = pts[i].hull; }
            }
            was_[i] = in;
        }
        return worst;
    }

    struct S { double t, v; };
    S ring_[64] = {}; int count_ = 0, head_ = 0; double clock_ = 0, slow_ = 0; bool fresh_ = true;
    S& at(int i) { return ring_[(head_ - count_ + i + 128) % 64]; }
    void push(double t, double v) { ring_[head_] = {t, v}; head_ = (head_ + 1) % 64; if (count_ < 64) ++count_; }
    double random() { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return (seed & 0xFFFFFF) / 16777216.0; }
};
}  // namespace me163
