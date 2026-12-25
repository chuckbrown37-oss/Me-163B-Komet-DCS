// Every failure and every near miss, on the failure code alone.
#define NOMINMAX
#include <cstring>
#include <functional>
#include <string>
#include <vector>
#include "../src/me163_failures.h"
using namespace me163;
static int bad = 0;
struct Rig {
    Model m; Failures x; GroundState g; double t = 0, lever = .5; bool touch = false, immortal = false, held = false; std::vector<std::string> log; std::vector<DamageEvent> ev;
    Rig() { m.dolly = false; m.skid = 1; m.engine.state = EngineState::Running; m.out.ias = 300 / 3.6; g.height = 500; g.v = {80, 0, 0}; }
    void run(double s, std::function<void(double)> f = nullptr) { const double t0 = t, dt = .006; auto note = [&](const char* q) { log.push_back(q); };
        while (t - t0 < s) { if (f) f(t - t0); x.lever(dt, lever, held, m, note); x.step(dt, t, m, g, {0, 0, 0}, touch, immortal, [&](int e, double k) { ev.push_back({e, k}); }, note); g.height += g.v.y * dt; t += dt; } }
    void land(double v, double pitch = 0) { run(5); const double s = std::sin(pitch * RAD), c = std::cos(pitch * RAD); g.height = 1.6; g.up = {s, c, 0}; g.v = {80 * c - v * s, -80 * s - v * c, 0};
        for (int i = 0; i < 300 && g.height > .80; ++i) { const double h = g.height; run(.005); g.height = h - v * .006; } g.v = {80, 0, 0}; g.up = {0, 1, 0}; touch = true; run(1); }
    bool has(const char* s) { for (auto& l : log) if (l.find(s) != std::string::npos) return true; return false; }
    bool fail() { return has("ME163 FAILURE"); }
    std::string all() { std::string s; for (auto& l : log) s += "\n        " + l; return s; }
};
static void say(bool ok, const char* what, Rig& r) { printf("%s %s%s\n", ok ? "ok  " : "FAIL", what, r.all().c_str()); if (!ok) ++bad; }
int main() {
    { Rig r; r.run(3); r.run(1, [&](double) { r.m.normalG = 8.3; }); say(!r.fail(), "8.3 g for 1 s: shaking only", r); }
    { Rig r; r.run(3); r.run(.012, [&](double) { r.m.normalG = 25; }); r.m.normalG = 1; r.run(1); say(!r.fail(), "25 g for two frames: nothing", r); }
    { Rig r; r.run(3); r.run(1, [&](double) { r.m.normalG = 9.5; }); say(r.has("wings bent") && r.m.wingL == .75 && r.m.wingR == .75 && !r.x.exploded, "9.5 g for 1 s: wings bent, once", r); }
    { Rig r; r.run(3); r.m.in.roll = -.5; r.run(1, [&](double) { r.m.normalG = 12; }); say(r.m.wingR == 0 && r.m.wingL > 0 && r.ev.size() >= 3, "12 g while rolling left: right wing fails", r); }
    { Rig r; r.run(3); r.run(1, [&](double) { r.m.normalG = -5.7; }); say(!r.fail(), "-5.7 g: nothing", r); }
    { Rig r; r.run(3); r.run(1, [&](double) { r.m.normalG = -6.8; }); say(r.has("wing fails"), "-6.8 g: a wing fails", r); }
    { Rig r; r.immortal = true; r.run(3); r.run(1, [&](double) { r.m.normalG = 12; }); r.land(9); say(r.has("invulnerable") && r.ev.empty() && r.m.wingL == 1 && !r.x.exploded, "invulnerable: logged, nothing breaks", r); }
    { Rig r; r.run(3); r.m.out.ias = 990 / 3.6; r.run(20); say(!r.fail(), "990 km/h: nothing", r); }
    { Rig r; r.run(3); r.m.out.ias = 1060 / 3.6; r.run(10); say(r.has("overspeed") && r.m.wingL < .8 && r.m.wingL >= .5 && !r.has("breaks up"), "1,060 km/h for 10 s: growing damage", r); }
    { Rig r; r.run(3); r.m.out.ias = 1110 / 3.6; r.run(1); say(r.has("breaks up") && r.m.wingL == 0 && r.m.fin == 0, "1,110 km/h: breaks up", r); }
    { Rig r; r.land(1.5); say(!r.fail(), "landing at 1.5 m/s: fine", r); }
    { Rig r; r.land(3.3); say(!r.fail(), "landing at 3.3 m/s: fine", r); }
    { Rig r; r.land(4.2); say(r.x.skidBent && !r.x.skidGone && !r.x.exploded, "4.2 m/s: skid damaged", r); }
    { Rig r; r.land(6); say(r.x.skidGone && r.x.exploded, "6 m/s, full tanks: collapses and explodes", r); }
    { Rig r; r.m.setPropellant(20); r.land(6); say(r.x.skidGone && !r.x.exploded, "6 m/s, 20 kg left: collapses, no explosion", r); }
    { Rig r; r.m.setPropellant(20); r.land(9); say(r.has("airframe breaks") && !r.x.exploded, "9 m/s, 20 kg left: breaks, no explosion", r); }
    { Rig r; r.land(9); say(r.x.exploded, "9 m/s, full tanks: explodes", r); }
    { Rig r; r.m.skid = 0; r.m.in.gearDown = false; r.land(2); say(!r.x.exploded && !r.fail(), "skid up at 2 m/s: slides", r); }
    { Rig r; r.m.skid = 0; r.m.in.gearDown = false; r.land(4.5); say((r.has("hull") || r.has("skid damaged")) && !r.x.exploded, "skid up at 4.5 m/s: hull damaged", r); }
    { Rig r; r.land(4.5, -14); say(r.has("hull damaged"), "nose down 14 degrees at 4.5 m/s: hull damaged", r); }
    { Rig r; r.run(3); r.g.height = .85; r.touch = true; r.run(3); r.touch = false; r.g.height = 3.6; r.g.v.y = -1; r.run(.9, [&](double s) { r.g.v.y = -8.2 * s; if (r.g.height < .85) r.g.v.y = 0; }); say(!r.fail(), "drop from a 3.6 m object: nothing", r); }
    // throttle: s seconds for the whole travel
    auto move = [](Rig& r, double from, double to, double s) { r.lever = from; r.run(3); r.run(s, [&](double q) { r.lever = from + (to - from) * clamp(q / s, 0, 1); }); r.lever = to; r.run(2); };
    for (double s : {4.0, 1.2, 0.8}) { Rig r; move(r, 0, 1, s); char q[80]; snprintf(q, 80, "idle to full in %.1f s: safe", s); say(r.log.empty(), q, r); }
    { Rig r; move(r, 1, 0, .7); say(r.log.empty(), "full to idle in 0.7 s: safe", r); }
    { Rig r; r.held = true; move(r, 0, 1, .1); say(r.log.empty(), "moved by keys, any speed: safe", r); }
    { Rig r; r.lever = .3; r.run(3); r.run(3, [&](double q) { r.lever = std::fmod(q, .5) < .007 ? 1 : .3; }); say(r.log.empty(), "axis noise, one frame: safe", r); }
    { Rig r; move(r, .3, .75, .05); say(r.log.empty(), "0.45 of the travel at once: safe", r); }
    { Rig r; r.m.engine.state = EngineState::Off; move(r, 0, 1, .1); say(r.log.empty(), "engine off: safe", r); }
    { Rig r; r.lever = 0; r.run(3); r.x.forgetLever(); r.lever = 1; r.run(2); say(r.log.empty(), "jump during a pause: safe", r); }
    int cut = 0, blew = 0, shut = 0, shutBlew = 0;
    for (int i = 1; i <= 2000; ++i) { Rig r; r.x.seed = i * 2654435761u | 1; move(r, 0, 1, .3); cut += r.has("cuts out"); blew += r.has("engine explodes"); Rig q; q.x.seed = i * 2654435761u | 1; move(q, 1, 0, .3); shut += q.has("cuts out"); shutBlew += q.has("explodes"); }
    printf("%s idle to full in 0.3 s, 2,000 times: cuts out %.1f%%, engine explodes %.1f%%\n%s full to idle in 0.3 s: cuts out %.1f%%, explodes %d times\n", cut > 1500 && blew > 140 && blew < 260 ? "ok  " : (++bad, "FAIL"), cut / 20., blew / 20., shut > 850 && shut < 1150 && !shutBlew ? "ok  " : (++bad, "FAIL"), shut / 20., shutBlew);
    { Rig r; auto n = [&](const char* q) { r.log.push_back(q); }; const bool fresh = [&] { Rig q; q.m.engine.state = EngineState::Off; q.run(1); return q.x.mayStart(q.m, n); }(); r.run(3); r.m.engine.state = EngineState::Off; r.run(60); const bool early = r.x.mayStart(r.m, n); r.run(61); const bool late = r.x.mayStart(r.m, n); say(fresh && !early && late, "relight: first start free, refused after 60 s, allowed after 121 s", r); }
    printf(bad ? "%d FAILED\n" : "ALL FAILURE TESTS PASSED\n", bad);
    return bad;
}
