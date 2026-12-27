#include "exhaust_gas.h"
#include "simd4.h"

#include <algorithm>
#include <cmath>

namespace engine_sim {

namespace {

constexpr double PI_D = 3.14159265358979323846;
constexpr int CYLINDERS = 16;
constexpr int FLOW_BUFFER_SAMPLES = 88200; // 2 s at 44.1 kHz

inline double maxd(double a, double b) { return a > b ? a : b; }
inline double mind(double a, double b) { return a < b ? a : b; }
inline double clampd(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }
inline double lerpd(double a, double b, double t) { return a + (b - a) * t; }

inline double segment_length(const ExhaustPoint &a, const ExhaustPoint &b) {
    double dx = double(a.x) - double(b.x);
    double dy = double(a.y) - double(b.y);
    double dz = double(a.z) - double(b.z);
    return std::sqrt(dx * dx + dy * dy + dz * dz);
}

} // namespace

double ExhaustPipe::length_m(double scene_per_m) const {
    double total = 0.0;
    for (size_t i = 0; i + 1 < pts.size(); i++) {
        total += segment_length(pts[i], pts[i + 1]);
    }
    return total / scene_per_m;
}

// Mean cross-section, weighted by length (a cone averages r1^2 + r1*r2 + r2^2).
double ExhaustPipe::area_m2(double scene_per_m) const {
    double sum = 0.0;
    double len_sum = 0.0;
    for (size_t i = 0; i + 1 < pts.size(); i++) {
        double seg = segment_length(pts[i], pts[i + 1]);
        double r1 = double(radii[i]) / scene_per_m;
        double r2 = double(radii[i + 1]) / scene_per_m;
        sum += seg * (r1 * r1 + r1 * r2 + r2 * r2) / 3.0;
        len_sum += seg;
    }
    return PI_D * sum / maxd(len_sum, 1e-9);
}

// The outside air's; ambient_sound_speed() is that of exhaust gas at the same temperature.
double ExhaustGas::ambient_air_speed() {
    return std::sqrt(1.4 * R * T0);
}

double ExhaustGas::ambient_sound_speed() {
    return std::sqrt(GAMMA * R * T0);
}

void ExhaustGas::build(const ExhaustLayoutData &layout) {
    _flow.clear(); // GDScript resizes then clears this in build; the buffer is allocated on the first advance
    _scene_per_m = layout.scene_per_m;
    _npipes = int(layout.pipes.size());
    _pipe0.assign(_npipes, 0);
    _pipe_n.assign(_npipes, 0);
    _parent.assign(_npipes, -1);
    _feeders.assign(_npipes, std::vector<int>());
    _cyl_pipe.assign(CYLINDERS, -1);

    std::vector<int> counts;
    std::vector<double> areas;
    std::vector<double> channels;
    std::vector<double> dxs;
    for (int i = 0; i < _npipes; i++) {
        const ExhaustPipe &pipe = layout.pipes[i];
        // Cell size is a resolution target. Keep the physical length and
        // let the smallest cell determine the CFL step.
        double length = maxd(pipe.length_m(_scene_per_m), 0.001);
        int count = std::max(1, int(length / CELL_M)); // never shorter than the target, so no pipe slows the others' time step
        double dx = length / double(count);
        counts.push_back(count);
        dxs.push_back(dx);
        channels.push_back(pipe.channel_m);
        _feeders[i] = pipe.feeders;
        for (int f : pipe.feeders) {
            if (f >= 0 && f < _npipes) _parent[f] = i;
        }
        if (pipe.cyl >= 0 && pipe.cyl < CYLINDERS) {
            _cyl_pipe[pipe.cyl] = i;
        }
        for (int c = 0; c < count; c++) {
            areas.push_back(_area_at(pipe, (double(c) + 0.5) * dx));
        }
    }

    int total = 0;
    for (int i = 0; i < _npipes; i++) {
        _pipe0[i] = total + GHOSTS;
        _pipe_n[i] = counts[i];
        total += counts[i] + 2 * GHOSTS;
    }
    _n = (total + 3) / 4 * 4;

    const int room = _n + 8; // the loops take four cells at a time and look one or two ahead
    for (std::vector<float> *v : { &_rho, &_ru, &_re, &_rf, &_rq, &_wall_c, &_wall_j, &_area, &_dx, &_channel, &_heat, &_heat_u, &_wall_k, &_r, &_u, &_p, &_c,
                 &_lr, &_lu, &_lp, &_rr, &_rv, &_rp, &_fm, &_fu, &_fe, &_fs, &_fq, &_open, &_inv_v, &_inv_dx, &_cone, &_skin, &_turn, &_rough, &_laminar,
                 &_edge[0], &_edge[1], &_edge[2], &_bend[0], &_bend[1], &_bend[2] }) v->assign(room, 0.0f);
    _tw.assign(room, T0);
    const double rho0 = P0 / (R * T0);
    for (int i = 0; i < room; i++) {
        _area[i] = 1.0f;
        _dx[i] = float(CELL_M);
        _inv_dx[i] = float(1.0 / CELL_M);
        _wall_c[i] = 1.0f;
        _rho[i] = _r[i] = float(rho0);
        _re[i] = float(P0 / (GAMMA - 1.0));
        _p[i] = float(P0);
        _c[i] = float(ambient_sound_speed());
    }
    int at = 0;
    for (int i = 0; i < _npipes; i++) {
        for (int c = 0; c < counts[i]; c++, at++) {
            const int k = _pipe0[i] + c;
            _area[k] = float(areas[at]);
            _dx[k] = float(dxs[i]);
            _channel[k] = float(channels[i]);
            _wall_c[k] = float(WALL_DENSITY * WALL_CP * WALL_THICKNESS_M * 2.0 * std::sqrt(PI_D * areas[at]) * dxs[i]);
            _skin[k] = channels[i] > 0.0 ? 0.0f : float(FRICTION_F / (4.0 * std::sqrt(areas[at] / PI_D)));
        }
        // a bend takes K dynamic heads where it turns: K / (2 dx) in the cell, the form wall friction has
        const ExhaustPipe &pipe = layout.pipes[i];
        double walked = 0.0;
        for (size_t p = 0; p < pipe.bend_k.size() && channels[i] <= 0.0; p++) {
            if (p > 0) walked += segment_length(pipe.pts[p - 1], pipe.pts[p]) / _scene_per_m;
            const int c = std::min(counts[i] - 1, int(walked / dxs[i]));
            _turn[_pipe0[i] + c] += float(double(pipe.bend_k[p]) / (2.0 * dxs[i]));
        }
    }
    burned_j = 0.0;
    vented_kg = 0.0;
    _unlit = false;
    _wall_t = 0.0;
    for (std::vector<float> *v : { &_mdot, &_power, &_mdot_was, &_power_was }) v->assign(CYLINDERS, 0.0f);
    _audio_left = 0.0;
    _q_prev = 0.0;
    _tail_q = 0.0;
    _rad_q.assign(_npipes, 0.0);
    _packs.clear();
    for (int i = 0; i < _npipes; i++) {
        const double core = std::sqrt(double(_area[_pipe0[i]]) / PI_D);
        if (layout.pipes[i].pack_m <= core + 0.003) continue;
        Packing pack;
        pack.first = _pipe0[i];
        pack.cells = _pipe_n[i];
        pack.dx = dxs[i];
        pack.core_r = core;
        pack.ring = (layout.pipes[i].pack_m - core) / RINGS;
        for (std::vector<double> *v : { &pack.p, &pack.in, &pack.along }) v->assign(size_t(pack.cells + 1) * RINGS, 0.0);
        _packs.push_back(pack);
    }
    _joint_shift.assign(_npipes, 0.0);
    _build_faces(layout);
}

int ExhaustGas::_port_cell(int cylinder_index) const {
    if (cylinder_index < 0 || cylinder_index >= int(_cyl_pipe.size())) return -1;
    int pipe = _cyl_pipe[cylinder_index];
    if (pipe < 0) return -1;
    return _pipe0[pipe];
}

double ExhaustGas::port_pressure(int cylinder_index) const {
    int cell = _port_cell(cylinder_index);
    if (cell < 0) return P0;
    return _pressure(cell);
}

// The wave arriving at the valve, as the pressure there while the valve passes nothing: its mean over the engine's next step. That stretch of
// wave is already in the pipe, within the distance sound covers in the step. The value at the valve alone is a step old by the time
// the cylinder has answered it, and that lag feeds the header's ringing (2 kHz on the ZX-25R).
double ExhaustGas::port_incident(int cylinder_index) const {
    const int first = _port_cell(cylinder_index);
    if (first < 0) return P0;
    const int last = first + _pipe_n[_cyl_pipe[cylinder_index]] - 1;
    double sum = 0.0, time = 0.0;
    for (int cell = first; cell <= last; cell++) {
        const double p = _pressure(cell), rho = maxd(double(_rho[cell]), 1.0e-6), u = _velocity(cell), c = std::sqrt(GAMMA * p / rho);
        const double spent = mind(double(_dx[cell]) / maxd(c - u, 0.1 * c), maxd(_engine_dt - time, 1.0e-9));
        sum += (p - rho * c * u) * spent;
        time += spent;
        if (time >= _engine_dt) break;
    }
    return sum / time;
}

// Pressure the pipe answers each kg/s of its own gas with, c/A.
double ExhaustGas::port_impedance(int cylinder_index) const {
    int cell = _port_cell(cylinder_index);
    if (cell < 0) return 0.0;
    return std::sqrt(GAMMA * _pressure(cell) / maxd(double(_rho[cell]), 1.0e-6)) / double(_area[cell]);
}

double ExhaustGas::port_temperature(int cylinder_index) const {
    int cell = _port_cell(cylinder_index);
    if (cell < 0) return T0;
    return _pressure(cell) / (maxd(double(_rho[cell]), 1e-6) * R);
}

void ExhaustGas::apply_valve(int cylinder_index, double mdot, double power) {
    if (cylinder_index < 0 || cylinder_index >= int(_mdot.size())) return;
    _mdot[cylinder_index] = float(mdot);
    _power[cylinder_index] = float(power);
}

void ExhaustGas::mark_unlit(int cylinder_index, double charge_kg, double q_per_kg) {
    int cell = _port_cell(cylinder_index);
    if (cell < 0 || charge_kg <= 0.0) return;
    double volume = maxd(double(_area[cell]) * double(_dx[cell]), 1e-8);
    _rf[cell] += float(charge_kg / volume);
    _rq[cell] += float(charge_kg * q_per_kg / volume);
    _unlit = true;
}

double ExhaustGas::unlit_kg() const {
    double total = 0.0;
    for (int i = 0; i < _n; i++) total += double(_rf[i]) * double(_area[i]) * double(_dx[i]);
    return total;
}

void ExhaustGas::add_energy(int cylinder_index, double joules) {
    int cell = _port_cell(cylinder_index);
    if (cell < 0 || joules == 0.0) return;
    double volume = double(_area[cell]) * double(_dx[cell]);
    _re[cell] += float(joules / maxd(volume, 1e-8));
    _clamp_cell(cell);
}

double ExhaustGas::station_pressure(int pipe_index) const {
    if (pipe_index < 0 || pipe_index >= _npipes) return P0;
    return _pressure(_pipe0[pipe_index]);
}

double ExhaustGas::tail_volume_flow() const {
    return _tail_q;
}

// Returns every sample written since the last call. The buffer is a growing vector, not a ring, so a wrap cannot drop samples.
std::vector<float> ExhaustGas::take_flow() {
    std::vector<float> out;
    out.swap(_flow);
    return out;
}

void ExhaustGas::advance(double dt) {
    if (_n <= 0 || dt <= 0.0) return;
    _engine_dt = dt;
    _wall_heat(dt);
    double done = 0.0;
    int guard = 0;
    while (dt - done > 1.0e-8 && guard < 8000) {
        guard++;
        // equal steps: a short one left at the end of every engine step was heard as a note at the engine's step rate
        const double left = dt - done, h = left / std::ceil(left / maxd(CFL / _primitives(), 1.0e-6));
        _step(h, (done + 0.5 * h) / dt - 0.5);
        const double q1 = _tail_q;
        if (record_audio) {
            // samples fall at 44.1 kHz; each one is the tail flow interpolated across this step
            double sample = 1.0 / AUDIO_RATE;
            double t = _audio_left;
            while (t < h) {
                _flow.push_back(float(lerpd(_q_prev, q1, t / h)));
                t += sample;
            }
            _audio_left = t - h;
        }
        _q_prev = q1;
        done += h;
    }
    _mdot_was = _mdot;
    _power_was = _power;
}

double ExhaustGas::_area_at(const ExhaustPipe &pipe, double dist_m) const {
    double dist = dist_m * _scene_per_m;
    double walked = 0.0;
    size_t n = pipe.pts.size();
    if (n < 2) return maxd(pipe.area_m2(_scene_per_m), 1.0e-6);
    for (size_t i = 0; i + 1 < n; i++) {
        double seg = segment_length(pipe.pts[i], pipe.pts[i + 1]);
        if (walked + seg >= dist || i == n - 2) {
            double t = clampd((dist - walked) / maxd(seg, 1e-6), 0.0, 1.0);
            double radius = lerpd(double(pipe.radii[i]), double(pipe.radii[i + 1]), t) / _scene_per_m;
            return maxd(PI_D * radius * radius, 1.0e-6);
        }
        walked += seg;
    }
    return maxd(pipe.area_m2(_scene_per_m), 1.0e-6);
}

void ExhaustGas::_build_faces(const ExhaustLayoutData &layout) {
    _face_a.assign(_n, 0.0);
    _mouth_a.assign(_npipes, 0.0);
    _wide_down.assign(_n, 0.0f);
    _wide_up.assign(_n, 0.0f);
    _steep.clear();
    for (int i = 0; i < _npipes; i++) {
        const ExhaustPipe &pipe = layout.pipes[i];
        double dx = _dx[_pipe0[i]];
        _mouth_a[i] = _area_at(pipe, 0.0);
        for (int k = 0; k < _pipe_n[i]; k++) {
            int cell = _pipe0[i] + k;
            _face_a[cell] = _area_at(pipe, double(k + 1) * dx);
            if (k + 1 < _pipe_n[i]) {
                if (_area[cell] != _area[cell + 1]) _steep.push_back(cell);
                // past 45 degrees included the gas crosses as a jet of the smaller bore, not of the cone's width halfway
                const double half = std::atan(std::fabs(std::sqrt(double(_area[cell + 1]) / PI_D) - std::sqrt(double(_area[cell]) / PI_D)) / dx);
                if (half >= PI_D / 8.0) _face_a[cell] = mind(_area[cell], _area[cell + 1]);
                _open[cell] = float(_face_a[cell]);
            }
        }
        // Where the bore widens too fast the gas separates and loses 0.5 rho K (u1 - u2)^2, u1 and u2 being the speeds before and after the whole
        // widening. K is Crane TP-410, gradual enlargement: 2.6 sin(half angle), and 1 from 45 degrees included. Each face takes its share, on the
        // speed of the gas that arrives, so the loss does not depend on the cell size and never feeds a wave. Once for each way through.
        for (int way : { 1, -1 }) {
            const int from0 = way > 0 ? _pipe0[i] : _pipe0[i] + _pipe_n[i] - 1;
            double narrow = _area[from0];
            for (int k = 0; k + 1 < _pipe_n[i]; k++) {
                const int from = from0 + way * k, to = from + way;
                const double a = _area[from], b = _area[to];
                if (b <= a) {
                    narrow = b;
                    continue;
                }
                const double half = std::atan((std::sqrt(b / PI_D) - std::sqrt(a / PI_D)) / dx);
                const double crane = half >= PI_D / 8.0 ? 1.0 : 2.6 * std::sin(half);
                const double before = 1.0 - narrow / a, after = 1.0 - narrow / b;
                (way > 0 ? _wide_down[from] : _wide_up[to]) = float(crane * (a / narrow) * (a / narrow) * (after * after - before * before));
            }
        }
        for (int cell = _pipe0[i]; cell < _pipe0[i] + _pipe_n[i]; cell++) {
            _inv_dx[cell] = float(1.0 / dx);
            _inv_v[cell] = float(1.0 / (double(_area[cell]) * dx));
            _cone[cell] = float((_face_a[cell] - (cell == _pipe0[i] ? _mouth_a[i] : _face_a[cell - 1])) / (double(_area[cell]) * dx));
        }
    }
}

// Density, velocity, pressure and speed of sound of every cell. Returns the most cells a wave crosses per second.
double ExhaustGas::_primitives() {
    F4 most(float(ambient_sound_speed() / CELL_M));
    for (int i = 0; i < _n; i += 4) {
        const F4 r = max4(F4::load(&_rho[i]), 1.0e-6f), m = F4::load(&_ru[i]), u = m / r;
        const F4 p = max4(F4(float(GAMMA - 1.0)) * (F4::load(&_re[i]) - F4(0.5f) * m * u), 200.0f);
        const F4 c = sqrt4(F4(float(GAMMA)) * p / r);
        r.store(&_r[i]);
        u.store(&_u[i]);
        p.store(&_p[i]);
        c.store(&_c[i]);
        most = max4(most, pick(F4::load(&_inv_v[i]), 0.0f, (abs4(u) + c) * F4::load(&_inv_dx[i]), 0.0f));
    }
    float each[4];
    most.store(each);
    return maxd(maxd(each[0], each[1]), maxd(each[2], each[3]));
}

// The gas that reaches both faces of every cell during the step: the piecewise parabolic method (Colella & Woodward 1984, with
// the extremum rule of Colella & Sekora 2008). A parabola is laid through each cell, and each of the three wave families brings the part of it that
// crosses the face. Plain cell means damp a travelling wave in proportion to the cell size: with 6 cm cells nothing above 1 kHz reached the outlet.
void ExhaustGas::_faces(double dt) {
    std::vector<float> *value[3] = { &_r, &_u, &_p };
    const float least[3] = { 0.02f, -1.0e30f, 200.0f };
    for (int q = 0; q < 3; q++) {
        float *a = value[q]->data(), *edge = _edge[q].data(), *bend = _bend[q].data();
        for (int pipe = 0; pipe < _npipes; pipe++) { // the spare cells continue the parabola of the last three real ones
            const int f = _pipe0[pipe], n = _pipe_n[pipe], l = f + n - 1;
            const float f1 = a[n > 1 ? f + 1 : f], f2 = n > 2 ? a[f + 2] : 2.0f * f1 - a[f], l1 = a[n > 1 ? l - 1 : l], l2 = n > 2 ? a[l - 2] : 2.0f * l1 - a[l];
            a[f - 1] = std::max(3.0f * (a[f] - f1) + f2, least[q]);
            a[f - 2] = std::max(6.0f * a[f] - 8.0f * f1 + 3.0f * f2, least[q]);
            a[l + 1] = std::max(3.0f * (a[l] - l1) + l2, least[q]);
            a[l + 2] = std::max(6.0f * a[l] - 8.0f * l1 + 3.0f * l2, least[q]);
        }
        for (int i = 1; i < _n; i += 4) {
            const F4 back = F4::load(a + i - 1), here = F4::load(a + i), next = F4::load(a + i + 1), far = F4::load(a + i + 2);
            // measured from this cell, so single precision loses nothing on a small wave
            (here + (F4(7.0f) * (next - here) - (back - here) - (far - here)) * F4(1.0f / 12.0f)).store(edge + i);
            ((back - here) + (next - here)).store(bend + i);
        }
    }
    const F4 step = float(dt), half = 0.5f, zero = 0.0f, one = 1.0f, two = 2.0f, two3 = 2.0f / 3.0f;
    for (int i = 2; i < _n; i += 4) {
        F4 rise[3], curve[3], down[3], up[3]; // across the cell; the parabola's curvature; from the mean to each face
        for (int q = 0; q < 3; q++) {
            const F4 a = F4::load(value[q]->data() + i);
            F4 dl = a - F4::load(&_edge[q][i - 1]), dr = F4::load(&_edge[q][i]) - a;
            const F4 bent = F4(6.0f) * (dr - dl), inv = one / pick(abs4(bent), 1.0e-20f, bent, 1.0f);
            const F4 b0 = F4::load(&_bend[q][i]) * inv, b1 = F4::load(&_bend[q][i - 1]) * inv, b2 = F4::load(&_bend[q][i + 1]) * inv;
            const F4 keep = max4(min4(F4(1.25f) * min4(b0, min4(b1, b2)), one), zero); // a true peak keeps its height, a ripple is flattened
            const F4 same = dl * dr, dl2 = dl + dl, dr2 = dr + dr;
            const F4 ml = pick(abs4(dl), abs4(dr2), dr2, dl), mr = pick(abs4(dr), abs4(dl2), dl2, dr);
            dl = pick(same, zero, ml, dl * keep);
            dr = pick(same, zero, mr, dr * keep);
            down[q] = dl;
            up[q] = dr;
            rise[q] = dl + dr;
            curve[q] = F4(3.0f) * (dl - dr);
        }
        const F4 r = F4::load(&_r[i]), u = F4::load(&_u[i]), p = F4::load(&_p[i]), c = F4::load(&_c[i]);
        const F4 z = r * c, inv_c2 = one / (c * c), k = step * F4::load(&_inv_dx[i]);
        const F4 spread = F4(float(GAMMA)) * p * half * step * u * F4::load(&_cone[i]); // the pipe widens under the gas
        // mean, over the share s of the cell next to a face, of the change from the cell's own mean
        auto right = [&](int q, F4 s) { return up[q] - half * s * (rise[q] - (one - two3 * s) * curve[q]); };
        auto left = [&](int q, F4 s) { return zero - down[q] + half * s * (rise[q] + (one - two3 * s) * curve[q]); };
        auto share = [&](F4 speed) { return min4(max4(speed * k, zero), one); };
        F4 fast = share(u + c), slow = share(u), against = share(u - c);
        F4 plus = right(2, fast) + z * right(1, fast), minus = right(2, against) - z * right(1, against), heat = right(0, slow) - right(2, slow) * inv_c2;
        F4 dp = half * (plus + minus) - spread;
        max4(p + dp, 200.0f).store(&_rp[i]);
        (u + half * (plus - minus) / z).store(&_rv[i]);
        max4(r + heat + dp * inv_c2, 0.02f).store(&_rr[i]);
        fast = share(zero - u - c);
        slow = share(zero - u);
        against = share(c - u);
        plus = left(2, fast) + z * left(1, fast);
        minus = left(2, against) - z * left(1, against);
        heat = left(0, slow) - left(2, slow) * inv_c2;
        dp = half * (plus + minus) - spread;
        max4(p + dp, 200.0f).store(&_lp[i]);
        (u + half * (plus - minus) / z).store(&_lu[i]);
        max4(r + heat + dp * inv_c2, 0.02f).store(&_lr[i]);
    }
}

// Where pipes meet: the feeders' ends and the parent's mouth share one pressure (the constant-pressure junction of Benson,
// and Winterbone & Pearson, Design Techniques for Engine Manifolds). Each end's outgoing wave sets its flow against that
// pressure, p = p_i + rho c (u_i - v), and the volume flows balance. For small waves this gives the exact reflection
// (A1 - sum A) / (A1 + sum A). An end wider than the junction's throat also feels Bernoulli's pressure change to it, with
// the entry loss going in and the Borda-Carnot loss coming out, and stops where the throat reaches the speed of sound.
void ExhaustGas::_junction(int parent) {
    const double gm1 = GAMMA - 1.0;
    const std::vector<int> &feeders = _feeders[parent];
    const int count = int(feeders.size()) + 1;
    double sum_a = 0.0;
    for (int f : feeders) sum_a += _face_a[_pipe0[f] + _pipe_n[f] - 1];
    const double throat = mind(sum_a, _mouth_a[parent]);
    int cell[CYLINDERS + 1];
    double r[CYLINDERS + 1], u[CYLINDERS + 1], p[CYLINDERS + 1];
    double area[CYLINDERS + 1], ratio[CYLINDERS + 1], c[CYLINDERS + 1], stop[CYLINDERS + 1], vel[CYLINDERS + 1];
    double top = 0.0, bottom = 0.0, low = 1.0e300, high = -1.0e300;
    for (int b = 0; b < count; b++) {
        bool is_parent = b == count - 1;
        int i = is_parent ? _pipe0[parent] : _pipe0[feeders[b]] + _pipe_n[feeders[b]] - 1;
        cell[b] = i;
        r[b] = is_parent ? _lr[i] : _rr[i];
        u[b] = is_parent ? _lu[i] : _rv[i];
        p[b] = is_parent ? _lp[i] : _rp[i];
        area[b] = is_parent ? _mouth_a[parent] : _face_a[i];
        ratio[b] = (is_parent ? _mouth_a[parent] : sum_a) / throat;
        c[b] = std::sqrt(GAMMA * p[b] / r[b]);
        double z = r[b] * c[b];
        stop[b] = p[b] + z * (is_parent ? -u[b] : u[b]); // the junction pressure that would stop this end
        top += area[b] / z * stop[b];
        bottom += area[b] / z;
        low = mind(low, stop[b]);
        high = maxd(high, stop[b]);
    }
    // volume flow into the junction at a pressure; leaves each end's speed towards it in vel
    auto flow = [&](double pj) {
        double total = 0.0;
        for (int b = 0; b < count; b++) {
            double k = ratio[b];
            double v = (stop[b] - pj) / (r[b] * c[b]);
            if (k > 1.0) {
                if (v > 0.0) {
                    v = 2.0 * v / (1.0 + std::sqrt(1.0 + 2.0 * (k * k - 1.0 + 0.5 * k * (k - 1.0)) * v / c[b]));
                } else {
                    v = 2.0 * v / (1.0 + std::sqrt(maxd(1.0 + 4.0 * (k - 1.0) * v / c[b], 0.0)));
                    v = maxd(v, -0.5 * c[b] / (k - 1.0));
                }
            }
            v = clampd(v, -c[b] / k, c[b] / k);
            vel[b] = v;
            total += area[b] * v;
        }
        return total;
    };
    // The linear answer is exact when every bore matches the throat. Otherwise the losses move it by nearly the same amount as a step ago:
    // start there and close the balance with the secant, held inside the bracket.
    const double linear = top / bottom, tolerance = 1.0e-6 * throat * c[count - 1];
    double pj = clampd(linear + _joint_shift[parent], low, high), slope = bottom, was = 0.0, f_was = 0.0;
    for (int n = 0; n < 30; n++) {
        const double f = flow(pj);
        if (std::fabs(f) <= tolerance) break;
        if (f > 0.0) low = pj;
        else high = pj;
        if (n > 0 && f != f_was && (f - f_was) / (pj - was) < 0.0) slope = (f_was - f) / (pj - was);
        was = pj;
        f_was = f;
        pj += f / slope;
        if (pj <= low || pj >= high) pj = 0.5 * (low + high);
        if (pj == was) break;
    }
    _joint_shift[parent] = pj - linear;
    double in_m = 0.0, in_e = 0.0, in_s = 0.0, in_q = 0.0, out_q = 0.0;
    for (int b = 0; b < count; b++) {
        int i = cell[b];
        double v = vel[b];
        if (v > 0.0) {
            double m = r[b] * v * area[b];
            in_m += m;
            in_e += m * (GAMMA / gm1 * p[b] / r[b] + 0.5 * v * v);
            in_s += m * _rf[i] / _r[i];
            in_q += m * _rq[i] / _r[i];
        } else {
            out_q -= v * area[b];
        }
    }
    for (int b = 0; b < count; b++) {
        int i = cell[b];
        double v = vel[b];
        double m = 0.0, e = 0.0, s = 0.0, h = 0.0;
        if (out_q > 0.0) {
            if (v > 0.0) {
                m = r[b] * v;
                e = m * (GAMMA / gm1 * p[b] / r[b] + 0.5 * v * v);
                s = m * _rf[i] / _r[i];
                h = m * _rq[i] / _r[i];
            } else { // what flows in leaves again, mixed, by volume flow
                double share = v / out_q;
                m = in_m * share;
                e = in_e * share;
                s = in_s * share;
                h = in_q * share;
            }
        }
        double wall = maxd(stop[b] - r[b] * c[b] * v, 200.0) + std::fabs(m * v);
        const bool is_parent = b == count - 1;
        const int face = is_parent ? i - 1 : i;
        const double way = is_parent ? -area[b] : area[b];
        _fm[face] = float(way * m);
        _fu[face] = float(area[b] * wall);
        _fe[face] = float(way * e);
        _fs[face] = float(way * s);
        _fq[face] = float(way * h);
    }
}

// ramp: the middle of this step within the engine's step, -0.5 to 0.5.
void ExhaustGas::_step(double dt, double ramp) {
    const double gm1 = GAMMA - 1.0;
    _faces(dt);
    const F4 half = 0.5f, g = float(GAMMA), inv_g1 = float(1.0 / gm1);
    for (int i = 0; i < _n; i += 4) {
        const F4 rl = F4::load(&_rr[i]), ul = F4::load(&_rv[i]), pl = F4::load(&_rp[i]), rr = F4::load(&_lr[i + 1]), ur = F4::load(&_lu[i + 1]), pr = F4::load(&_lp[i + 1]);
        const F4 area = F4::load(&_open[i]) * half, ml = rl * ul, mr = rr * ur;
        const F4 el = pl * inv_g1 + half * ml * ul, er = pr * inv_g1 + half * mr * ur;
        const F4 s = max4(abs4(ul), abs4(ur)) + max4(F4::load(&_c[i]), F4::load(&_c[i + 1]));
        (area * (ml + mr - s * (rr - rl))).store(&_fm[i]);
        (area * (ml * ul + pl + mr * ur + pr - s * (mr - ml))).store(&_fu[i]);
        (area * ((el + pl) * ul + (er + pr) * ur - s * (er - el))).store(&_fe[i]);
    }
    if (_unlit) { // the unlit charge rides on the mass flux, upwind
        for (int i = 0; i < _n; i++) {
            const int up = _fm[i] >= 0.0f ? i : i + 1;
            _fs[i] = _fm[i] * _rf[up] / _r[up];
            _fq[i] = _fm[i] * _rq[up] / _r[up];
        }
    }

    _tail_q = 0.0;
    for (int pipe = 0; pipe < _npipes; pipe++) {
        const int first = _pipe0[pipe], last = first + _pipe_n[pipe] - 1;
        if (_feeders[pipe].empty()) { // the exhaust valve: a closed end when it is shut, the valve's own flow when it is open
            const double area = _mouth_a[pipe], r = _lr[first], u = _lu[first], p = _lp[first], snd = std::sqrt(GAMMA * p / r);
            double md = 0.0, pw = 0.0;
            for (int cyl = 0; cyl < CYLINDERS; cyl++) {
                if (_cyl_pipe[cyl] != pipe || _mdot[cyl] == 0.0f) continue;
                // The engine gives the mean over its step. A ramp through that mean from the step before keeps the mass and leaves no staircase
                // at the engine's step rate; it never turns the flow round.
                const double turn = clampd((double(_mdot[cyl]) - double(_mdot_was[cyl])) / double(_mdot[cyl]), -2.0, 2.0) * ramp;
                md += double(_mdot[cyl]) * (1.0 + turn) / area;
                pw += double(_power[cyl]) * (1.0 + turn) / area;
            }
            double v = md / r;
            if (md >= 0.0) { // the gas arrives with the cylinder's enthalpy and fills the volume that enthalpy takes up at the pipe's pressure
                v = pw * gm1 / (GAMMA * p);
            } else { // backflow takes the pipe's own gas
                pw = md * (GAMMA / gm1 * p / r + 0.5 * u * u);
            }
            const double back = mind(md, 0.0) * area / _r[first];
            _fm[first - 1] = float(area * md);
            _fu[first - 1] = float(area * (maxd(p + r * snd * (v - u), 200.0) + md * v));
            _fe[first - 1] = float(area * pw);
            _fs[first - 1] = float(back * _rf[first]);
            _fq[first - 1] = float(back * _rq[first]);
        } else {
            _junction(pipe);
        }
        if (_parent[pipe] < 0) {
            // Open end. The air outside loads it like an unflanged pipe (Levine & Schwinger 1948): a mass of air 0.6133 radii long, and beside it a
            // resistance that carries the radiated sound, set by their low-frequency power (k a)^2 / 4. Long waves reflect, short ones leave.
            const double area = _face_a[last], r = _rr[last], u = _rv[last], p = _rp[last], snd = std::sqrt(GAMMA * p / r), z = r * snd;
            const double rho_air = P0 / (R * T0);
            const double mass = END_CORRECTION * rho_air / std::sqrt(PI_D * area);
            const double resist = 4.0 * END_CORRECTION * END_CORRECTION * rho_air * ambient_air_speed() / area;
            const double load = (area * (u + (p - P0) / z) - _rad_q[pipe]) / (area / z + dt / mass + 1.0 / resist);
            _rad_q[pipe] += load * dt / mass;
            const double outside = P0 + load;
            const double v = clampd(u + (p - outside) / z, -snd, snd);
            _tail_q += v * area; // a twin system has two open ends
            if (v >= 0.0) {
                const double m = r * v, unlit = v * area;
                _fm[last] = float(area * m);
                _fu[last] = float(area * (outside + m * v));
                _fe[last] = float(area * m * (GAMMA / gm1 * outside / r + 0.5 * v * v));
                _fs[last] = float(unlit * _rf[last]);
                _fq[last] = float(unlit * _rq[last]);
                vented_kg += double(_fs[last]) * dt;
            } else { // air drawn in from rest loses its speed head at the mouth
                const double m = rho_air * v;
                _fm[last] = float(area * m);
                _fu[last] = float(area * (outside + 0.5 * m * v));
                _fe[last] = float(area * m * GAMMA / gm1 * P0 / rho_air);
                _fs[last] = _fq[last] = 0.0f;
            }
        }
    }
    // a steep cone separates (_build_faces)
    for (int l : _steep) {
        const bool on = _u[l] >= 0.0f;
        const int from = on ? l : l + 1, down = on ? l + 1 : l;
        const double lost = 0.5 * double(_r[from]) * (on ? _wide_down[l] : _wide_up[l]) * _u[from] * std::fabs(_u[from]);
        _ru[down] -= float(lost * dt * _inv_dx[down]);
    }

    const F4 step = float(dt), low = float(R / gm1 * 200.0), high = float(R / gm1 * 3500.0), top = 800.0f, bottom = -800.0f, one = 1.0f;
    for (int i = GHOSTS; i < _n; i += 4) {
        const F4 k = step * F4::load(&_inv_v[i]);
        const F4 rho = min4(max4(F4::load(&_rho[i]) + k * (F4::load(&_fm[i - 1]) - F4::load(&_fm[i])), 0.02f), 40.0f);
        // the wall of a cone pushes on the gas with the pressure times the area it gains, at mid-step like the flow through the faces: the pressure
        // from the start of the step fed the wave, and a chamber sang on its own
        const F4 wall = half * (F4::load(&_lp[i]) + F4::load(&_rp[i]));
        const F4 m = F4::load(&_ru[i]) + k * (F4::load(&_fu[i - 1]) - F4::load(&_fu[i])) + step * wall * F4::load(&_cone[i]);
        // on the gas's own speed and temperature now: heat held over a whole engine step lagged the wave and made an open pipe drone
        const F4 q = step * (F4::load(&_heat[i]) + F4::load(&_heat_u[i]) * abs4(F4::load(&_u[i]))) * (F4::load(&_wall_k[i]) - F4::load(&_p[i]) / (F4::load(&_r[i]) * F4(float(R))));
        (F4::load(&_wall_j[i]) - q * F4::load(&_area[i]) * F4::load(&_dx[i])).store(&_wall_j[i]);
        const F4 e = F4::load(&_re[i]) + k * (F4::load(&_fe[i - 1]) - F4::load(&_fe[i])) + q;
        const F4 inv = one / rho;
        F4 u = min4(max4(m * inv, bottom), top);
        // Darcy-Weisbach on the bore, dp/dx = f rho u^2 / (2 D), and laminar flow in the catalyst's channels; the lost speed stays as heat
        u = u / (one + step * (F4::load(&_rough[i]) * abs4(u) + F4::load(&_laminar[i]) * inv));
        const F4 ke = half * u * u;
        rho.store(&_rho[i]);
        (rho * u).store(&_ru[i]);
        (rho * (min4(max4(e * inv - ke, low), high) + ke)).store(&_re[i]);
    }
    if (!_packs.empty()) _packing(dt);
    if (_unlit) _burn(dt);
}

// Sound that passes the holes of a silencer's core rubs against the fibre and stays there as heat. Each ring of packing holds gas that is
// kept at the fibre's temperature (it squeezes isothermally) and is dragged by the fibre in proportion to its speed. The drag follows the gas's viscosity, so it falls from the hot core to the cooler case.
void ExhaustGas::_packing(double dt) {
    for (Packing &pack : _packs) {
        const double half = 0.5 * pack.ring, stiff = P0 / PACK_POROSITY;
        const auto resistivity = [](double temp) { // Pa s/m2, with Sutherland's viscosity
            const double tr = temp / 293.15;
            return PACK_RESISTIVITY * tr * std::sqrt(tr) * (293.15 + 110.4) / (temp + 110.4);
        };
        double drag[RINGS], mass[RINGS], rho[RINGS]; // of the gas between a ring's middle and the next one in; the first lies against the core
        double lightest = 1.0e9;
        for (int k = 0; k < RINGS; k++) {
            const double temp = k > 0 ? 0.5 * (pack.temp[k] + pack.temp[k - 1]) : pack.temp[0];
            drag[k] = resistivity(temp);
            rho[k] = P0 / (R * temp);
            mass[k] = rho[k] / PACK_POROSITY;
            lightest = mind(lightest, mass[k]);
        }
        // the fastest motion here sets the step: a wave across the rings, or the plug of gas in the holes bouncing between core and packing
        const double plug = (CORE_WALL_M + 0.85 * CORE_HOLE_M) / CORE_OPEN;
        double spring = 0.0;
        for (int i = pack.first; i < pack.first + pack.cells; i++) {
            spring = maxd(spring, 2.0 * GAMMA * _pressure(i) / (pack.core_r * (mass[0] * half + double(_rho[i]) * plug)));
        }
        const double fastest = std::sqrt(4.0 * stiff / lightest * (1.0 / (pack.dx * pack.dx) + 1.0 / (pack.ring * pack.ring)) + spring);
        const int parts = std::max(1, int(std::ceil(2.0 * dt * fastest))); // stable alone at a quarter of this; coupled to the core's own step, half of it still rang at 4.8 kHz
        const double h = dt / parts;
        double push[RINGS], hold[RINGS], push_along[RINGS], hold_along[RINGS];
        for (int k = 0; k < RINGS; k++) {
            push[k] = h / (mass[k] + h * drag[k]);
            hold[k] = mass[k] / (mass[k] + h * drag[k]);
            const double d = resistivity(pack.temp[k]), m = P0 / (R * pack.temp[k] * PACK_POROSITY);
            push_along[k] = h / (m + h * d);
            hold_along[k] = m / (m + h * d);
        }
        for (int part = 0; part < parts; part++) {
            for (int c = 0; c < pack.cells; c++) {
                const int cell = pack.first + c;
                double *p = &pack.p[size_t(c) * RINGS], *in = &pack.in[size_t(c) * RINGS], *along = &pack.along[size_t(c) * RINGS];
                // through the holes: the gas in and just around them moves as a plug (end correction 0.85 diameters), then half a ring of fibre
                const double inert = mass[0] * half + double(_rho[cell]) * plug;
                in[0] = (in[0] * inert + h * (p[0] - (_pressure(cell) - P0))) / (inert + h * drag[0] * half);
                for (int k = 1; k < RINGS; k++) in[k] = in[k] * hold[k] + push[k] * (p[k] - p[k - 1]) / pack.ring;
                if (c > 0) {
                    for (int k = 0; k < RINGS; k++) along[k] = along[k] * hold_along[k] + push_along[k] * (p[k - RINGS] - p[k]) / pack.dx;
                }
            }
            for (int c = 0; c < pack.cells; c++) {
                double *p = &pack.p[size_t(c) * RINGS];
                const double *in = &pack.in[size_t(c) * RINGS], *along = &pack.along[size_t(c) * RINGS];
                for (int k = 0; k < RINGS; k++) {
                    const double a = pack.core_r + k * pack.ring, b = a + pack.ring;
                    const double gain = 2.0 * ((k + 1 < RINGS ? in[k + 1] * b : 0.0) - in[k] * a) / (b * b - a * a) + (along[k] - (c + 1 < pack.cells ? along[k + RINGS] : 0.0)) / pack.dx;
                    p[k] += h * stiff * gain;
                }
                const int cell = pack.first + c;
                const double k = 2.0 * PI_D * pack.core_r * pack.dx * in[0] * h * double(_inv_v[cell]); // share of the cell's volume that came through the holes
                const double m = k * (k > 0.0 ? rho[0] : double(_rho[cell]));
                _re[cell] += float(k * GAMMA / (GAMMA - 1.0) * _pressure(cell));
                if (k < 0.0) _ru[cell] += float(m * _velocity(cell));
                _rho[cell] += float(m);
            }
        }
    }
}

// Deflagration: a flammable, hot enough cell burns its charge at the flame speed, the heat going straight into the gas energy (see exhaust_gas.gd).
void ExhaustGas::_burn(double dt) {
    bool any = false;
    for (int i = GHOSTS; i < _n; i++) {
        const double k = dt * _inv_v[i];
        _rf[i] = std::max(float(_rf[i] + k * (_fs[i - 1] - _fs[i])), 0.0f);
        _rq[i] = std::max(float(_rq[i] + k * (_fq[i - 1] - _fq[i])), 0.0f);
        if (_rf[i] > 0.0f && _rf[i] < 1.0e-9f) _rf[i] = _rq[i] = 0.0f;
        if (_rf[i] == 0.0f) continue;
        any = true;
        if (double(_rf[i]) / _rho[i] >= FLAMMABLE_CHARGE_FRACTION && _pressure(i) / (double(_rho[i]) * R) >= IGNITION_K) {
            const double share = mind(dt * flame_speed * _inv_dx[i], 1.0), heat = _rq[i] * share;
            _re[i] += float(heat);
            _rf[i] -= float(_rf[i] * share);
            _rq[i] -= float(heat);
            burned_j += heat / _inv_v[i];
        }
    }
    _unlit = any;
}

// Mirrors ExhaustGas._wall_heat: forced convection between gas and wall. The wall itself moves far more slowly, so its own balance runs every 5 ms.
void ExhaustGas::_wall_heat(double dt) {
    const float cv = float(R / (GAMMA - 1.0)), cp = float(GAMMA * R / (GAMMA - 1.0));
    for (int i = 0; i < _n; i += 4) {
        const F4 rho = max4(F4::load(&_rho[i]), 1.0e-6f), u = F4::load(&_ru[i]) / rho, area = F4::load(&_area[i]), dx = F4::load(&_dx[i]);
        const F4 t_gas = max4((F4::load(&_re[i]) / rho - F4(0.5f) * u * u) / F4(cv), 200.0f);
        const F4 dia = F4(2.0f) * sqrt4(area * F4(float(1.0 / PI_D))), tr = t_gas * F4(1.0f / 273.15f);
        const F4 mu = F4(1.716e-5f * (273.15f + 110.4f)) * tr * sqrt4(tr) / (t_gas + F4(110.4f)); // Sutherland
        // Reynolds number to the power 0.8, from square roots: 1/2 + 1/4 + 1/32 + 1/64
        const F4 r2 = sqrt4(rho * abs4(u) * dia / mu), r4 = sqrt4(r2), r32 = sqrt4(sqrt4(sqrt4(r4))), stirred = F4(float(0.023 * PRANDTL_POW)) * r2 * r4 * r32 * sqrt4(r32), nu = max4(stirred, 3.66f);
        const F4 hc = nu * mu * F4(float(cp / PRANDTL)) / dia;
        // a bend loses more below Re 3e5: 11.5 / Re^0.19 (Idelchik, diagram 6-1), here with Re^(3/16), within 3 %; held at its value for 4e4 below that
        const F4 r8 = sqrt4(r4), more = min4(max4(F4(11.2f) / max4(r8 * sqrt4(r8), 1.0e-3f), 1.0f), 1.54f);
        (F4::load(&_skin[i]) + F4::load(&_turn[i]) * more).store(&_rough[i]);
        // turbulent exchange goes with |u|^0.8: its tangent, so that inside the engine step it follows the gas
        const F4 per_k = hc * F4(float(PI_D)) * dia * dx * F4::load(&_inv_v[i]), laminar = F4(3.66f) - stirred;
        pick(laminar, 0.0f, per_k, F4(0.2f) * per_k).store(&_heat[i]);
        pick(laminar, 0.0f, 0.0f, F4(0.8f) * per_k / max4(abs4(u), 1.0e-3f)).store(&_heat_u[i]);
        for (int k = i; k < i + 4; k++) _wall_k[k] = float(_tw[k]);
        // laminar flow in square channels: f Re = 56.9 (Shah & London), dp/dx = 28.45 mu v / d^2
        const F4 ch = F4::load(&_channel[i]);
        pick(ch, 0.0f, F4(float(28.45 / CHANNEL_OPEN)) * mu / max4(ch * ch, 1.0e-12f), 0.0f).store(&_laminar[i]);
    }
    _wall_t += dt;
    if (_wall_t < 0.005) return;
    for (int pipe = 0; pipe < _npipes; pipe++) {
        const Packing *packed = nullptr;
        for (const Packing &pack : _packs) {
            if (pack.first == _pipe0[pipe]) packed = &pack;
        }
        for (int i = _pipe0[pipe]; i < _pipe0[pipe] + _pipe_n[pipe]; i++) {
            const double surface = 2.0 * std::sqrt(PI_D * double(_area[i])) * double(_dx[i]);
            const double tw = _tw[i] + _wall_j[i] / _wall_c[i], tw2 = tw * tw;
            const double lost = (packed ? _through_packing(*packed, tw) * double(_dx[i])
                    : (OUTER_H * (tw - T0) + WALL_EMISSIVITY * STEFAN_BOLTZMANN * (tw2 * tw2 - T0 * T0 * T0 * T0)) * surface) * _wall_t;
            _tw[i] = maxd(tw - lost / _wall_c[i], T0);
            _wall_j[i] = 0.0f;
        }
    }
    // steady conduction leaves the temperature falling with the logarithm of the radius
    for (Packing &pack : _packs) {
        const double tw = _tw[pack.first + pack.cells / 2], outer = pack.core_r + RINGS * pack.ring;
        double tc = T0;
        _through_packing(pack, tw, &tc);
        for (int k = 0; k < RINGS; k++) {
            pack.temp[k] = tc + (tw - tc) * std::log(outer / (pack.core_r + (k + 0.5) * pack.ring)) / std::log(outer / pack.core_r);
        }
    }
    _wall_t = 0.0;
}

// Heat a metre of packed core at tw loses, W/m: through the fibre to the case, and from the case to the outside air. Also gives the case's temperature.
// shortcut: the fibre holds no heat of its own, add it if the warm-up of a cold silencer matters.
double ExhaustGas::_through_packing(const Packing &pack, double tw, double *case_k) const {
    const double outer = pack.core_r + RINGS * pack.ring, turn = 2.0 * PI_D / std::log(outer / pack.core_r);
    double low = T0, high = maxd(tw, T0), flow = 0.0;
    for (int n = 0; n < 16; n++) { // what arrives falls and what leaves grows with the case's temperature
        const double tc = 0.5 * (low + high), tc2 = tc * tc;
        flow = (PACK_K + PACK_K_PER_K * (0.5 * (tw + tc) - PACK_K_AT)) * turn * (tw - tc);
        const double out = (OUTER_H * (tc - T0) + WALL_EMISSIVITY * STEFAN_BOLTZMANN * (tc2 * tc2 - T0 * T0 * T0 * T0)) * 2.0 * PI_D * outer;
        (flow > out ? low : high) = tc;
    }
    if (case_k) *case_k = 0.5 * (low + high);
    return flow;
}

void ExhaustGas::set_wall_temperature(double kelvin) {
    for (int pipe = 0; pipe < _npipes; pipe++) std::fill_n(_tw.begin() + _pipe0[pipe], _pipe_n[pipe], kelvin);
}

double ExhaustGas::max_wall_temperature() const {
    double top = T0;
    for (int i = 0; i < _n; i++) top = maxd(top, double(_tw[i]));
    return top;
}

void ExhaustGas::_clamp_cell(int cell) {
    const double gm1 = GAMMA - 1.0;
    double rho = clampd(double(_rho[cell]), 0.02, 40.0);
    double u = clampd(double(_ru[cell]) / rho, -800.0, 800.0);
    double ke = 0.5 * u * u;
    double internal = clampd(double(_re[cell]) / rho - ke, R / gm1 * 200.0, R / gm1 * 3500.0);
    _rho[cell] = float(rho);
    _ru[cell] = float(rho * u);
    _re[cell] = float(rho * (internal + ke));
}

double ExhaustGas::_pressure(int cell) const {
    double u = _velocity(cell);
    double internal = double(_re[cell]) / maxd(double(_rho[cell]), 1e-6) - 0.5 * u * u;
    return maxd((GAMMA - 1.0) * double(_rho[cell]) * internal, 200.0);
}

double ExhaustGas::_velocity(int cell) const {
    return double(_ru[cell]) / maxd(double(_rho[cell]), 1e-6);
}

} // namespace engine_sim
