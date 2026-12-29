// Is the drag of the clean aircraft the one of Messerschmitt's drag chart of 13 April 1944?        chart.exe [all]
// The aircraft is balanced with the stick at every point that was read from the chart; its drag along the airflow must be the drag of the chart, within 2.5 %.
// The chart: "Me 163 B, Cw over Ca", wing area 17.6 m2, one curve for each Mach number; source https://robdebie.nl/me163/flugleistungen.htm. The lowest curve, Mach 0.59, holds for everything slower.
// Passes with the flight model of 0.3.36 and must fail with the one of 0.3.35 and before.
#include "me163_core.h"
#include <cstdio>
#include <vector>
using namespace me163;
struct Curve { double mach; std::vector<std::pair<double, double>> p; };
static const std::vector<Curve> chart = {
    {0.59, {{0, .0149}, {.05, .0149}, {.08, .0151}, {.10, .0152}, {.12, .0154}, {.14, .0156}, {.16, .0159}, {.18, .0162}, {.20, .0166}, {.22, .0171}, {.24, .0176}, {.26, .0182}, {.28, .0189}, {.30, .0196}, {.32, .0203}, {.34, .0213}, {.36, .0223}, {.38, .0235}}},
    {0.75, {{0, .0153}, {.04, .0154}, {.06, .0157}, {.08, .0160}, {.10, .0165}, {.12, .01705}, {.14, .0177}, {.16, .0187}, {.18, .0197}, {.20, .0212}, {.22, .0228}, {.24, .0249}, {.26, .0272}, {.285, .0306}}},
    {0.78, {{0, .0176}, {.02, .0180}, {.04, .0186}, {.06, .0193}, {.08, .0201}, {.10, .0211}, {.12, .0223}, {.14, .0237}, {.16, .0254}, {.18, .0273}, {.215, .0313}, {.2326, .0338}}},
    {0.80, {{0, .0226}, {.02, .0231}, {.04, .0238}, {.06, .0246}, {.08, .0256}, {.10, .0268}, {.12, .0282}, {.1423, .0301}, {.209, .0380}, {.234, .0423}}},
    {0.82, {{0, .0295}, {.02, .0301}, {.041, .0309}, {.062, .0319}, {.0825, .0331}, {.1026, .0345}, {.1229, .0361}, {.1444, .0381}}},
    {0.83, {{0, .0340}, {.021, .0349}, {.0416, .0357}, {.0622, .0369}, {.082, .03815}, {.103, .0398}, {.117, .0411}}}};
static const double chartArea = 17.6;
struct Air { double rho, sound, p; };
static Air air(double h) { const double T = 288.15 - .0065 * h, p = 101325 * std::pow(T / 288.15, 5.25588); return {p / (287.053 * T), std::sqrt(1.4 * 287.053 * T), p}; }
struct Polar { double lift, drag, moment, stall; };          // areas in m2
static Polar fly(double V, double alpha, double elevon, const Air& a) {
    Model m; m.engine.state = EngineState::Off; m.dolly = false; m.skid = 0; m.in.gearDown = false; m.elevonL = m.elevonR = elevon;
    Environment e; e.rho = a.rho; e.sound = a.sound; e.pressure = a.p; e.agl = 1000; m.step(0, {V * std::cos(alpha), -V * std::sin(alpha), 0}, {}, e, {-0.020, 0, 0});
    const Vec3 f = m.out.force; return {(f.x * std::sin(alpha) + f.y * std::cos(alpha)) / m.out.q, (f.y * std::sin(alpha) - f.x * std::cos(alpha)) / m.out.q, m.out.moment.z, m.out.stall};
}
template <class F> static double zero(double lo, double hi, F f) { const bool up = f(hi) > 0; for (int i = 0; i < 48; ++i) { const double x = .5 * (lo + hi); ((f(x) > 0) == up ? hi : lo) = x; } return .5 * (lo + hi); }
static Polar balanced(double V, double lift, const Air& a) {
    double el = 0; const auto at = [&](double al) { el = zero(-14 * RAD, 18 * RAD, [&](double x) { return fly(V, al, x, a).moment; }); return fly(V, al, el, a); };
    return at(zero(-8 * RAD, 14 * RAD, [&](double al) { return at(al).lift - lift; }));
}
int main(int c, char**) {
    double worst = 0; int n = 0, off = 0;
    for (const auto& k : chart) for (double h : {0., 6000., 11000.}) {
        const Air a = air(h); double most = 0, sum = 0; for (const auto& [ca, cw] : k.p) {
            const Polar p = balanced(k.mach * a.sound, ca * chartArea, a); const double e = p.drag / (cw * chartArea) - 1; most = std::fabs(e) > std::fabs(most) ? e : most; sum += e; ++n; off += std::fabs(e) > .025;
            if (c > 1 && h == 6000.) printf("    Mach %.2f  lift %.4f  drag %.5f  chart %.5f  %+.1f %%\n", k.mach, ca, p.drag / chartArea, cw, 100 * e); }
        if (h == 6000. || std::fabs(most) > .025) printf("Mach %.2f at %5.0f m: %2zu points, on average %+5.1f %%, worst %+5.1f %%\n", k.mach, h, k.p.size(), 100 * sum / k.p.size(), 100 * most);
        worst = std::max(worst, std::fabs(most)); }
    // slower than the lowest curve: the same drag
    for (double m : {.2, .3, .45}) { const Air a = air(3000); for (const auto& [ca, cw] : chart[0].p) { const double e = balanced(m * a.sound, ca * chartArea, a).drag / (cw * chartArea) - 1; ++n; off += std::fabs(e) > .025; worst = std::max(worst, std::fabs(e)); } }
    double best = 0, at = 0; for (double A = 2; A < 13; A += .1) { const Air a = air(3000); const double r = A / balanced(90, A, a).drag; if (r > best) best = r, at = A; }
    printf("best glide 1 to %.1f, at %.0f km/h indicated with 2,074 kg\n%d comparisons, worst %.1f %%, %d further off than 2.5 %%\n%s\n", best, 3.6 * std::sqrt(2 * 2074 * 9.80665 / (1.225 * at)), n, 100 * worst, off, off ? "NOT THE CHART OF 1944" : "DRAG IS THE CHART OF 1944");
    return off > 0;
}
