#include "cylinder_kernel.h"

#include <algorithm>
#include <cmath>
#include <cstdint>

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

// A line-for-line port of scripts/engine/cylinder.gd. Keep the two in step: when the GDScript changes, change this too, and
// run tests/unit/engine/cylinder_native_test.gd, which compares the two over a long run.
namespace {

constexpr double PI_ = 3.14159265358979323846;
constexpr double TAU_ = 2.0 * PI_;
constexpr double G = 1.4;
constexpr double R = 287.0;
constexpr double CV = R / (G - 1.0);
constexpr double CV_BURNT = 960.0; // kept for the reference: the mixture now uses the temperature-dependent table below

// Gas properties, a line-for-line mirror of scripts/sim/gas_properties.gd: air and burnt-gas cp as a function of
// temperature, u as the integral of cv (trapezoid on the piecewise-linear table), and the inverse of that integral. The
// two implementations must agree to 1e-9 for tests/unit/engine/cylinder_native_test.gd, so the tables, the interpolation
// and the Newton loop are identical.
// declared further down the file, used by the gas-property helpers below
inline double maxf(double a, double b);
inline double minf(double a, double b);

constexpr double GP_R = 287.05;
constexpr double GP_T_MIN = 300.0;
constexpr double GP_T_MAX = 3000.0;
constexpr double GP_STEP = 100.0;
constexpr int GP_N = 29;
static const double GP_CP_AIR[GP_N] = { 1005.0, 1014.0, 1030.0, 1051.0, 1075.0, 1099.0, 1121.0, 1142.0, 1161.0, 1179.0,
	1195.0, 1207.0, 1219.0, 1231.0, 1242.0, 1252.0, 1261.0, 1270.0, 1278.0, 1285.0, 1291.0, 1297.0, 1301.0, 1305.0, 1309.0,
	1313.0, 1317.0, 1321.0, 1328.0 };
static const double GP_CP_BURNT[GP_N] = { 1105.0, 1118.0, 1135.0, 1152.0, 1168.0, 1182.0, 1195.0, 1207.0, 1217.0, 1227.0,
	1236.0, 1244.0, 1251.0, 1258.0, 1264.0, 1270.0, 1276.0, 1282.0, 1287.0, 1292.0, 1297.0, 1302.0, 1307.0, 1312.0, 1317.0,
	1322.0, 1327.0, 1332.0, 1338.0 };

static double gp_u_air[GP_N];
static double gp_u_burnt[GP_N];
static bool gp_tables_ready = false;

static void gp_init() {
	if (gp_tables_ready) {
		return;
	}
	gp_u_air[0] = 0.0;
	gp_u_burnt[0] = 0.0;
	for (int i = 1; i < GP_N; i++) {
		gp_u_air[i] = gp_u_air[i - 1] + 0.5 * (GP_CP_AIR[i - 1] + GP_CP_AIR[i] - 2.0 * GP_R) * GP_STEP;
		gp_u_burnt[i] = gp_u_burnt[i - 1] + 0.5 * (GP_CP_BURNT[i - 1] + GP_CP_BURNT[i] - 2.0 * GP_R) * GP_STEP;
	}
	gp_tables_ready = true;
}

static void gp_pos(double temp, int &index, double &frac) {
	const double t = std::min(std::max(temp, GP_T_MIN), GP_T_MAX);
	const double f = (t - GP_T_MIN) / GP_STEP;
	index = std::min((int)f, GP_N - 2);
	frac = f - (double)index;
}

static double gp_cp(double burnt, double temp) {
	int i;
	double f;
	gp_pos(temp, i, f);
	const double air = GP_CP_AIR[i] + (GP_CP_AIR[i + 1] - GP_CP_AIR[i]) * f;
	const double bur = GP_CP_BURNT[i] + (GP_CP_BURNT[i + 1] - GP_CP_BURNT[i]) * f;
	burnt = std::min(std::max(burnt, 0.0), 1.0);
	return air + (bur - air) * burnt;
}

static double gp_cv(double burnt, double temp) {
	return gp_cp(burnt, temp) - GP_R;
}

static double gp_u(double burnt, double temp) {
	gp_init();
	int i;
	double f;
	gp_pos(temp, i, f);
	const double ua = gp_u_air[i] + (gp_u_air[i + 1] - gp_u_air[i]) * f;
	const double ub = gp_u_burnt[i] + (gp_u_burnt[i + 1] - gp_u_burnt[i]) * f;
	burnt = std::min(std::max(burnt, 0.0), 1.0);
	const double tab = ua + (ub - ua) * burnt;
	if (temp < GP_T_MIN) {
		return tab + gp_cv(burnt, GP_T_MIN) * (temp - GP_T_MIN);
	}
	if (temp > GP_T_MAX) {
		return tab + gp_cv(burnt, GP_T_MAX) * (temp - GP_T_MAX);
	}
	return tab;
}

static double gp_h(double burnt, double temp) {
	return gp_u(burnt, temp) + GP_R * temp;
}

static double gp_temp_from_u(double burnt, double energy) {
	double t = std::min(std::max(GP_T_MIN + maxf(energy, 0.0) / 800.0, 200.0), 4000.0);
	for (int i = 0; i < 5; i++) {
		t = std::min(std::max(t - (gp_u(burnt, t) - energy) / maxf(gp_cv(burnt, t), 1.0), 200.0), 4000.0);
	}
	return t;
}
constexpr double P0 = 101325.0;
constexpr double CD_VALVE = 0.7; // reference coefficient, valve_cd is scaled against it
// Flow of a pair of poppet valves, port included, over their seat area: see VALVE_FLOW in cylinder.gd for the source.
constexpr double VALVE_FLOW[] = { 0.0, 0.0852, 0.1728, 0.2630, 0.35, 0.42, 0.48, 0.525, 0.5625, 0.5775 };
constexpr int VALVE_FLOW_LAST = 9;
constexpr double VALVE_FLOW_STEP = 1.0 / 33.7;
constexpr double COMBUSTION_EFFICIENCY = 0.95;
// gas/fuel ratio where partial burning starts, warm engine (Shayler et al., SAE 2000-01-1208). Mirrors cylinder.gd.
constexpr double MISFIRE_LAMBDA = 1.35; // too lean to light: fuel is not injected at all
constexpr double GAS_FUEL_MISFIRE = 24.0;
constexpr double BURN_DEG_BASE = 45.0;
constexpr double BURN_DEG_PER_RPM = 0.002;
constexpr double WIEBE_A = 6.908;
constexpr double WIEBE_M = 2.0;
constexpr double WIEBE_END = 0.9985; // share burnt when the flame has crossed the whole charge
// Woschni (1967, SAE 670931) gas-side heat transfer, SI form as in Heywood (see woschni_h)
constexpr double WOSCHNI_H = 3.26;
constexpr double WOSCHNI_C1 = 2.28;
constexpr double WOSCHNI_C1_GAS = 6.18;
constexpr double WOSCHNI_C2 = 0.00324;
constexpr double WALL_TEMP = 420.0;
constexpr double INTAKE_PORT_AREA = 2.0 * PI_ * 0.0125 * 0.0125;
constexpr double EXHAUST_PORT_AREA = 2.0 * PI_ * 0.0105 * 0.0105;
constexpr double RUNNER_AREA = 6.6e-4;
constexpr double RUNNER_LOSS = 1.5;
constexpr double MAX_FLOW_DT = 2.5e-4;
constexpr double OVERLAP_RETURN_BELOW = 0.9;
constexpr double PORT_THERMAL_TAU = 3.0; // s of exhaust-flow exposure for the wall to follow its gas, as cylinder.gd
constexpr double AUTO_IGNITE_K = 900.0; // K, GAS temp at which a flammable unlit charge lights, ESTIMATE (t_a3336eab G4).
// Mirrors cylinder.gd: ignition-delay ~ exhaust residence time at ~1 bar (NASA CR-175064, Lefebvre et al. 1986);
// kept identical to ExhaustGas.IGNITION_K. A GAS temperature, not the port wall — the EVO gate reads the
// charge/blowdown mix temperature, not port_heat (the legacy wall gate watched a cooled wall that never fired).
constexpr double BACKFIRE_BURN = 0.5;
constexpr double FLAMMABLE_CHARGE_FRACTION = 0.5; // ExhaustGas.FLAMMABLE_CHARGE_FRACTION
constexpr double RICH_MISFIRE_LAMBDA = 0.65; // below this the charge is too rich to burn fully: the rest leaves unburnt
constexpr int EXHAUST_FLOW_BINS = 90;
constexpr double FILM_DEPOSIT = 0.3; // share of the sprayed fuel that lands on the port wall, estimate
constexpr double FILM_EVAP_CYCLES = 3.0; // cycles for the port-wall film to evaporate, estimate
constexpr double CHECK_LIFT_M = 0.00127;
constexpr double LARGE_RUNNER_STEP_DEG = 1.0;
constexpr int PROFILE_HALF_SINE = 0;
constexpr int PROFILE_CUSTOM = 2;

inline double deg_to_rad(double d) { return d * (PI_ / 180.0); }
inline double clampf(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }
inline double maxf(double a, double b) { return a > b ? a : b; }
inline double minf(double a, double b) { return a < b ? a : b; }
inline int maxi(int a, int b) { return a > b ? a : b; }
inline double flow_coefficient(double lift, double d) {
	double x = clampf(lift / maxf(d, 1e-6) / VALVE_FLOW_STEP, 0.0, double(VALVE_FLOW_LAST));
	int i = x < VALVE_FLOW_LAST - 1 ? int(x) : VALVE_FLOW_LAST - 1;
	return VALVE_FLOW[i] + (VALVE_FLOW[i + 1] - VALVE_FLOW[i]) * (x - i);
}
inline int mini(int a, int b) { return a < b ? a : b; }
inline int ceili(double v) { return (int)std::ceil(v); }
inline int floori(double v) { return (int)std::floor(v); }

// Godot's Math::fposmod
inline double fposmod(double x, double y) {
	double value = std::fmod(x, y);
	if ((value < 0 && y > 0) || (value > 0 && y < 0)) {
		value += y;
	}
	value += 0.0;
	return value;
}

inline int posmod(int a, int b) {
	int value = a % b;
	if ((value < 0 && b > 0) || (value > 0 && b < 0)) {
		value += b;
	}
	return value;
}

struct Cfg {
	double bore, piston_area, stroke, swept, clearance, recip_kg, rod_ratio;
	double intake_open, intake_close, exhaust_open, exhaust_close, intake_lift, exhaust_lift;
	double intake_valve_d, exhaust_valve_d, runner_length, wall_heat_scale, valve_cd, runner_area, wall_temp;
	double port_throat_area, port_loss_k;
	double intake_seat_d, exhaust_seat_d;
	double node_volume = 0.0; // ITB node gas volume, m3; 0 = shared manifold (no node)
	int pipe_cells = 0; // 1D intake runner cells; 0 = lumped runner and port
	double ccv_gain = 0.6; // cycle-to-cycle burn-duration dispersion gain (t_ad4aa02f); 0 disables
	int intake_profile, exhaust_profile;
	double intake_open_ramp, intake_close_ramp, exhaust_open_ramp, exhaust_close_ramp, intake_dur050, exhaust_dur050;
	const double *icurve;
	int icurve_pairs;
	const double *ecurve;
	int ecurve_pairs;
	double flow_step_deg;
	double tank_afr, tank_lhv;
};

struct Cyl {
	double phi, mass, temp, pressure, burn_energy_left, burn_energy, port_p, runner_q, exhaust_temp, peak_temp,
			last_peak_temp, last_lambda;
	bool fired;
	double fuel_unburnt_kg, port_heat, backfire_j, residual_kg, overlap_out, burnt, wall_loss_j, u, enthalpy_in_j,
			enthalpy_out_j, exhaust_mdot, exhaust_power, cycle_work, cycle_deg, cycle_peak_p, cycle_max_dp, cycle_p, ca10,
			ca50, ca90, last_imep, last_peak_pressure, last_dp_dtheta, last_ca10, last_ca50, last_ca90, last_burn_10_90,
			last_fresh_kg, last_ivc_temp, last_residual_fraction, tank_mass, film_kg;
	double ivc_p, ivc_v, ivc_t; // intake-closing state, the Woschni reference
	double residual_temp = 300.0; // K, the burnt gas left at exhaust closing: it is hot, not fresh charge
	double unlit_kg = 0.0, unlit_j = 0.0; // unlit charge passed into the exhaust (see Cylinder.unlit_charge_kg)
	// ITB node (t_ca171b48): node_p persists; supply/areas are inputs each advance; plate/bypass mass accumulate out.
	double node_p = 101325.0, node_supply = 101325.0, node_plate_area = 0.0, node_bypass_area = 0.0;
	double node_plate_mass = 0.0, node_bypass_mass = 0.0;
	// Cycle-to-cycle combustion variability (t_ad4aa02f). Twin of cylinder.gd _ccv_state / _ccv_factor / _ccv_sigma.
	uint32_t ccv_state = 2596069104u; // 0x9E3779B9, non-zero xorshift32 seed
	double ccv_factor = 1.0;
	double burn_scale = 1.0; // twin of cylinder.gd _burn_scale
	double new_air = 0.0; // twin of cylinder.gd _new_air
	double left_air = 0.0, left_fuel = 0.0; // twins of cylinder.gd _left_air, _left_fuel
	double back_kg = 0.0; // twin of cylinder.gd _back_kg / _back_temp
	double back_temp = 300.0;
	double ccv_sigma = 0.0; // capped dispersion used this cycle (mean-work stretch input), slot 152
};

double curve_lift(const double *curve, int pairs, double deg) {
	if (pairs < 2) {
		return 0.0;
	}
	for (int i = 0; i < pairs - 1; i++) {
		double d1 = curve[2 * i];
		double d2 = curve[2 * (i + 1)];
		if (deg >= d1 && deg <= d2) {
			double span = d2 - d1;
			if (span <= 0.0) {
				return curve[2 * i + 1] * 0.001;
			}
			double t = (deg - d1) / span;
			double a = curve[2 * i + 1];
			double b = curve[2 * (i + 1) + 1];
			return (a + (b - a) * t) * 0.001;
		}
	}
	return 0.0;
}

// EngineSpec.seat_ramps
// The GDScript returns a Vector2, which holds 32-bit floats, so the ramp lengths are rounded to float there. Do the same here
// or the lifts differ in the 7th digit and the two paths drift apart.
inline void seat_ramps(double seat_deg, double duration_050, double open_ramp, double close_ramp, double &rx, double &ry) {
	if (open_ramp > 0.0 || close_ramp > 0.0) {
		double opening = open_ramp > 0.0 ? open_ramp : close_ramp;
		double closing = close_ramp > 0.0 ? close_ramp : open_ramp;
		double cap = seat_deg * 0.45;
		rx = (double)(float)minf(opening, cap);
		ry = (double)(float)minf(closing, cap);
		return;
	}
	double at_050 = duration_050 > 0.0 ? duration_050 : seat_deg / 1.14;
	at_050 = clampf(at_050, seat_deg * 0.5, seat_deg);
	double ramp = (double)(float)((seat_deg - at_050) * 0.5);
	rx = ramp;
	ry = ramp;
}

double lobe_lift(double phi_deg, double open_deg, double close_deg, double peak_m, int profile, const double *curve,
		int curve_pairs, double open_ramp, double close_ramp, double duration_050) {
	double p = fposmod(phi_deg, 720.0);
	if (profile == PROFILE_CUSTOM) {
		return curve_lift(curve, curve_pairs, p);
	}
	if (p < open_deg || p > close_deg || close_deg <= open_deg || peak_m <= 0.0) {
		return 0.0;
	}
	double seat = close_deg - open_deg;
	if (profile == PROFILE_HALF_SINE) {
		return peak_m * std::sin(PI_ * (p - open_deg) / seat);
	}
	double rx, ry;
	seat_ramps(seat, duration_050, open_ramp, close_ramp, rx, ry);
	double check_open = open_deg + rx;
	double check_close = close_deg - ry;
	double check_m = minf(CHECK_LIFT_M, peak_m * 0.5);
	double half = maxf((check_close - check_open) * 0.5, 0.5);
	double centre = (check_open + check_close) * 0.5;
	double cos_arg = clampf(2.0 * check_m / peak_m - 1.0, -1.0, 1.0);
	double omega = std::acos(cos_arg) / half;
	double velocity = peak_m * 0.5 * omega * std::sin(omega * half);
	double acceleration = -peak_m * 0.5 * omega * omega * std::cos(omega * half);
	auto ramp = [&](double t, double duration) {
		double v = velocity * duration;
		double acc = acceleration * duration * duration;
		double a = 10.0 * check_m - 4.0 * v + 0.5 * acc;
		double b = -15.0 * check_m + 7.0 * v - acc;
		double c = 6.0 * check_m - 3.0 * v + 0.5 * acc;
		return t * t * t * (a + t * (b + t * c));
	};
	if (rx > 0.05 && p < check_open) return ramp((p - open_deg) / rx, rx);
	if (ry > 0.05 && p > check_close) return ramp((close_deg - p) / ry, ry);
	return peak_m * 0.5 * (std::cos(omega * (p - centre)) + 1.0);
}

inline double intake_lift_at(const Cfg &c, double phase) {
	return lobe_lift(phase, c.intake_open, c.intake_close, c.intake_lift, c.intake_profile, c.icurve, c.icurve_pairs,
			c.intake_open_ramp, c.intake_close_ramp, c.intake_dur050);
}

inline double exhaust_lift_at(const Cfg &c, double phase) {
	return lobe_lift(phase, c.exhaust_open, c.exhaust_close, c.exhaust_lift, c.exhaust_profile, c.ecurve, c.ecurve_pairs,
			c.exhaust_open_ramp, c.exhaust_close_ramp, c.exhaust_dur050);
}

inline double exhaust_valve_area(const Cfg &c, double phase) {
	double lift_m = exhaust_lift_at(c, phase);
	return minf(2.0 * PI_ * c.exhaust_valve_d * lift_m, 0.5 * PI_ * c.exhaust_valve_d * c.exhaust_valve_d);
}

inline double intake_area(const Cfg &c, double phase) {
	double lift_m = intake_lift_at(c, phase);
	return minf(2.0 * PI_ * c.intake_valve_d * lift_m, 0.5 * PI_ * c.intake_valve_d * c.intake_valve_d);
}

double subsonic(double area, double p_up, double t_up, double p_down) {
	double pr = p_down / p_up;
	double k = CD_VALVE * area * p_up / std::sqrt(R * t_up);
	double crit = std::pow(2.0 / (G + 1.0), G / (G - 1.0));
	if (pr <= crit) {
		return k * std::sqrt(G * std::pow(2.0 / (G + 1.0), (G + 1.0) / (G - 1.0)));
	}
	return k * std::sqrt(2.0 * G / (G - 1.0) * (std::pow(pr, 2.0 / G) - std::pow(pr, (G + 1.0) / G)));
}

inline double mass_flow(double area, double p1, double t1, double p2, double t2) {
	if (area <= 0.0) {
		return 0.0;
	}
	if (p1 >= p2) {
		return subsonic(area, p1, t1, p2);
	}
	return -subsonic(area, p2, t2, p1);
}

// ITB throttle-body node orifice (t_ca171b48): mirrors EngineAir._orifice_between / IntakeModel::orifice_between
// (CD 0.8, charge temperature t), signed by pressure difference. Couples the node to the runner implicitly.
constexpr double NODE_CD = 0.8;
constexpr double NODE_FLOW_PROBE_PA = 50.0; // Pa, finite-difference slope of the orifice law about the node pressure
inline double node_orifice(double area, double up, double down, double t) {
	double pr = down / up;
	if (pr >= 1.0 || area <= 0.0) {
		return 0.0;
	}
	double kk = NODE_CD * area * up / std::sqrt(R * t);
	double crit = std::pow(2.0 / (G + 1.0), G / (G - 1.0));
	if (pr <= crit) {
		return kk * std::sqrt(G * std::pow(2.0 / (G + 1.0), (G + 1.0) / (G - 1.0)));
	}
	return kk * std::sqrt(2.0 * G / (G - 1.0) * (std::pow(pr, 2.0 / G) - std::pow(pr, (G + 1.0) / G)));
}
inline double node_flow(double area, double upstream, double downstream, double t) {
	return downstream <= upstream ? node_orifice(area, upstream, downstream, t) : -node_orifice(area, downstream, upstream, t);
}

// The intake runner as a one-dimensional air column, mirrors scripts/intake/intake_runner_gas.gd (see there for the model and sources).
// The cells live in the state array.
constexpr double PIPE_GAMMA = 1.4;
constexpr double PIPE_R = 287.0;
constexpr double PIPE_CFL = 0.8;
constexpr double PIPE_MU = 1.8e-5;
constexpr double PIPE_MIN_RE = 2000.0;

// van Leer's limiter: the harmonic mean of the two one-sided differences, zero at an extremum.
inline double limited(double a, double b) {
	return a * b > 0.0 ? 2.0 * a * b / (a + b) : 0.0;
}

struct Pipe {
	double *rho, *ru, *re;
	int n;
	double dx, area, diam;
	double inflow = 0.0; // kg/s through the bellmouth, toward the valve
	double bellmouth_kg = 0.0; // kg in through the bellmouth during this advance

	double pressure(int i) const {
		double r = maxf(rho[i], 1.0e-6);
		double u = ru[i] / r;
		return maxf((PIPE_GAMMA - 1.0) * (re[i] - 0.5 * r * u * u), 200.0);
	}

	void reset(double p, double t) {
		for (int i = 0; i < n; i++) {
			rho[i] = p / (PIPE_R * t);
			ru[i] = 0.0;
			re[i] = p / (PIPE_GAMMA - 1.0);
		}
	}

	// twin of intake_runner_gas.gd _bellmouth_flux: see there
	void bellmouth_flux(double p_res, double t_res, double &fm, double &fu, double &fe) const {
		double rho0 = maxf(rho[0], 1.0e-6);
		double u0 = ru[0] / rho0;
		double p0 = pressure(0);
		double c0 = std::sqrt(PIPE_GAMMA * p0 / rho0);
		double z = rho0 * c0;
		double kk = (PIPE_GAMMA - 1.0) / 2.0;
		double u_b = 0.0, p_b = 0.0, rho_b = 0.0;
		if (p_res - p0 + z * u0 > 0.0) {
			double a2 = PIPE_GAMMA * PIPE_R * t_res;
			double u_max = std::sqrt(a2 / (0.5 * (PIPE_GAMMA + 1.0)));
			for (int it = 0; it < 4; it++) {
				double x = 1.0 - kk * u_b * u_b / a2;
				double px = p_res * x * x * x * std::sqrt(x);
				u_b = clampf(u_b - (px - p0 - z * (u_b - u0)) / (-px * PIPE_GAMMA * u_b / (a2 * x) - z), 0.0, u_max);
			}
			double t_ratio = 1.0 - kk * u_b * u_b / a2;
			p_b = p_res * t_ratio * t_ratio * t_ratio * std::sqrt(t_ratio);
			rho_b = p_b / (PIPE_R * t_res * t_ratio);
		} else {
			double c_b = c0 * std::pow(p_res / p0, (PIPE_GAMMA - 1.0) / (2.0 * PIPE_GAMMA));
			u_b = minf(u0 + (c_b - c0) / kk, 0.0);
			p_b = p_res;
			rho_b = PIPE_GAMMA * p_b / (c_b * c_b);
		}
		double e_b = p_b / (PIPE_GAMMA - 1.0) + 0.5 * rho_b * u_b * u_b;
		fm = rho_b * u_b;
		fu = rho_b * u_b * u_b + p_b;
		fe = u_b * (e_b + p_b);
	}

	// speed, pressure and sound speed of every cell, worked out once per step
	double u[PIPE_MAX_CELLS], p[PIPE_MAX_CELLS], a[PIPE_MAX_CELLS];

	double cfl_dt() {
		double fastest = 1.0;
		for (int i = 0; i < n; i++) {
			double r = maxf(rho[i], 1.0e-6);
			u[i] = ru[i] / r;
			p[i] = maxf((PIPE_GAMMA - 1.0) * (re[i] - 0.5 * r * u[i] * u[i]), 200.0);
			a[i] = std::sqrt(PIPE_GAMMA * p[i] / r);
			fastest = maxf(fastest, std::fabs(u[i]) + a[i]);
		}
		return PIPE_CFL * dx / fastest;
	}

	double taken_in_kg = 0.0, taken_in_kg_k = 0.0, rise = 0.0; // see intake_runner_gas.gd

	// Twin of IntakeRunnerGas._valve_mass: the mass passed in dt, solved for the pressures it leaves on both sides.
	template <typename Valve>
	double valve_mass(const Valve &valve, double p_port, double t_port, double t_back, double v_cyl, double dt) const {
		double hi = valve(p_port, t_port, rise) * dt;
		if (hi == 0.0) return 0.0;
		const double t_gas = hi > 0.0 || t_back <= 0.0 ? t_port : t_back;
		const double k_pipe = PIPE_GAMMA * PIPE_R * t_gas / (area * dx);
		const double k_cyl = PIPE_GAMMA * PIPE_R * t_gas / v_cyl;
		const double tolerance = 0.01 * std::fabs(hi);
		double lo = 0.0;
		double f_lo = hi;
		double f_hi = valve(maxf(p_port - k_pipe * hi, 200.0), t_port, rise + k_cyl * hi) * dt - hi;
		double x = hi;
		for (int i = 0; i < 8; i++) {
			if (std::fabs(f_hi) <= tolerance) break;
			x = hi - f_hi * (hi - lo) / (f_hi - f_lo);
			double f = valve(maxf(p_port - k_pipe * x, 200.0), t_port, rise + k_cyl * x) * dt - x;
			if ((f > 0.0) == (f_hi > 0.0)) {
				f_lo *= 0.5;
			} else {
				lo = hi;
				f_lo = f_hi;
			}
			hi = x;
			f_hi = f;
		}
		return x;
	}

	// valve(p_port, t_port, rise) is the mass flow out of the last cell into the cylinder, kg/s. Call cfl_dt() first: it fills u, p and a.
	template <typename Valve>
	double step(double dt, double p_res, double t_res, const Valve &valve, double t_back, double v_cyl) {
		double fm[PIPE_MAX_CELLS + 1], fu[PIPE_MAX_CELLS + 1], fe[PIPE_MAX_CELLS + 1];
		// MUSCL-Hancock: limited slopes, both faces half a step ahead, Rusanov between the two sides (see intake_runner_gas.gd)
		double lo_rho[PIPE_MAX_CELLS], lo_u[PIPE_MAX_CELLS], lo_p[PIPE_MAX_CELLS];
		double hi_rho[PIPE_MAX_CELLS], hi_u[PIPE_MAX_CELLS], hi_p[PIPE_MAX_CELLS];
		const double half = 0.5 * dt / dx;
		for (int i = 0; i < n; i++) {
			double r = maxf(rho[i], 1.0e-6), v = u[i], q = p[i];
			double d_rho = 0.0, d_u = 0.0, d_p = 0.0; // the two end cells stay flat
			if (i > 0 && i < n - 1) {
				d_rho = limited(r - maxf(rho[i - 1], 1.0e-6), maxf(rho[i + 1], 1.0e-6) - r);
				d_u = limited(v - u[i - 1], u[i + 1] - v);
				d_p = limited(q - p[i - 1], p[i + 1] - q);
			}
			double rho_h = r - half * (v * d_rho + r * d_u);
			double u_h = v - half * (v * d_u + d_p / r);
			double p_h = q - half * (v * d_p + PIPE_GAMMA * q * d_u);
			lo_rho[i] = maxf(rho_h - 0.5 * d_rho, 0.02);
			lo_u[i] = u_h - 0.5 * d_u;
			lo_p[i] = maxf(p_h - 0.5 * d_p, 200.0);
			hi_rho[i] = maxf(rho_h + 0.5 * d_rho, 0.02);
			hi_u[i] = u_h + 0.5 * d_u;
			hi_p[i] = maxf(p_h + 0.5 * d_p, 200.0);
		}
		for (int f = 1; f < n; f++) {
			int l = f - 1;
			double rho_l = hi_rho[l], rho_r = lo_rho[f];
			double u_l = hi_u[l], u_r = lo_u[f];
			double p_l = hi_p[l], p_r = lo_p[f];
			double e_l = p_l / (PIPE_GAMMA - 1.0) + 0.5 * rho_l * u_l * u_l;
			double e_r = p_r / (PIPE_GAMMA - 1.0) + 0.5 * rho_r * u_r * u_r;
			double s = maxf(std::fabs(u_l) + std::sqrt(PIPE_GAMMA * p_l / rho_l), std::fabs(u_r) + std::sqrt(PIPE_GAMMA * p_r / rho_r));
			fm[f] = 0.5 * (rho_l * u_l + rho_r * u_r) - 0.5 * s * (rho_r - rho_l);
			fu[f] = 0.5 * (rho_l * u_l * u_l + p_l + rho_r * u_r * u_r + p_r) - 0.5 * s * (rho_r * u_r - rho_l * u_l);
			fe[f] = 0.5 * (u_l * (e_l + p_l) + u_r * (e_r + p_r)) - 0.5 * s * (e_r - e_l);
		}
		bellmouth_flux(p_res, t_res, fm[0], fu[0], fe[0]);
		fm[n] = 0.0;
		fu[n] = p[n - 1];
		fe[n] = 0.0;
		double k = dt / dx;
		for (int i = 0; i < n; i++) {
			rho[i] += k * (fm[i] - fm[i + 1]);
			ru[i] += k * (fu[i] - fu[i + 1]);
			re[i] += k * (fe[i] - fe[i + 1]);
		}
		inflow = fm[0] * area;
		bellmouth_kg += inflow * dt;
		int last = n - 1;
		double cell_vol = area * dx;
		double p_port = pressure(last);
		double t_port = p_port / (maxf(rho[last], 1.0e-6) * PIPE_R);
		// the valve draws from the stagnation state, see intake_runner_gas.gd
		double ram = 1.0 + (PIPE_GAMMA - 1.0) * 0.5 * std::pow(maxf(ru[last] / maxf(rho[last], 1.0e-6), 0.0), 2.0) / (PIPE_GAMMA * PIPE_R * t_port);
		double dm = valve_mass(valve, p_port * std::pow(ram, PIPE_GAMMA / (PIPE_GAMMA - 1.0)), t_port * ram, t_back, v_cyl, dt);
		dm = clampf(dm, -0.5 * rho[last] * cell_vol, 0.5 * rho[last] * cell_vol);
		double rho_c = maxf(rho[last], 1.0e-6);
		double u_c = ru[last] / rho_c;
		double h_c = (re[last] + p_port) / rho_c;
		if (dm >= 0.0) {
			rho[last] -= dm / cell_vol;
			ru[last] -= dm * u_c / cell_vol;
			re[last] -= dm * h_c / cell_vol;
		} else {
			rho[last] -= dm / cell_vol;
			re[last] -= dm * (PIPE_GAMMA * PIPE_R / (PIPE_GAMMA - 1.0)) * (t_back > 0.0 ? t_back : t_port) / cell_vol;
		}
		rise += PIPE_GAMMA * PIPE_R * (dm >= 0.0 || t_back <= 0.0 ? t_port : t_back) * dm / v_cyl;
		if (dm > 0.0) {
			taken_in_kg += dm;
			taken_in_kg_k += dm * t_port;
		}
		for (int i = 0; i < n; i++) {
			double r = maxf(rho[i], 1.0e-6);
			double u = ru[i] / r;
			double re_num = maxf(r * std::fabs(u) * diam / PIPE_MU, PIPE_MIN_RE);
			double fd = 0.3164 / std::sqrt(std::sqrt(re_num)); // Blasius, Re^-1/4
			ru[i] = r * u / (1.0 + fd / (2.0 * diam) * std::fabs(u) * dt);
		}
		for (int i = 0; i < n; i++) {
			rho[i] = maxf(rho[i], 0.02);
		}
		return dm;
	}

	// feed(h, inflow_kg_s) is the reservoir pressure after a step of h seconds that drew inflow_kg_s from it
	template <typename Valve, typename Feed>
	double advance(double dt, double p_res, double t_res, const Valve &valve, double t_back, const Feed &feed, double v_cyl) {
		double taken = 0.0;
		double left = dt;
		taken_in_kg = 0.0;
		taken_in_kg_k = 0.0;
		rise = 0.0;
		int guard = 0;
		while (left > 1.0e-12 && guard < 4000) {
			guard++;
			double h = minf(cfl_dt(), left);
			taken += step(h, p_res, t_res, valve, t_back, v_cyl);
			p_res = feed(h, inflow);
			left -= h;
		}
		return taken;
	}
};

// Woschni (1967) gas-side heat transfer coefficient, W/(m²·K), mirrors woschni_h in scripts/engine/cylinder.gd.
// Gas speed w = C1 Sp + C2 (Vd Tr)/(pr Vr) (p - p0); p0 is the motored pressure, isentropic from intake closing.
inline double woschni_h(const Cfg &c, const Cyl &y, double w_rad, double v, bool burning, bool gas_exchange) {
	const double sp = c.stroke * w_rad / PI_; // mean piston speed, m/s
	double gas_speed = (gas_exchange ? WOSCHNI_C1_GAS : WOSCHNI_C1) * sp;
	if (burning && !gas_exchange && y.ivc_v > 0.0) {
		const double p0 = y.ivc_p * std::pow(y.ivc_v / v, G);
		gas_speed += WOSCHNI_C2 * c.swept * y.ivc_t / (y.ivc_p * y.ivc_v) * (y.pressure - p0);
	}
	return WOSCHNI_H * std::pow(c.bore, -0.2) * std::pow(y.pressure / 1000.0, 0.8) * std::pow(y.temp, -0.55) * std::pow(maxf(gas_speed, 1.0), 0.8);
}

inline double volume_at(const Cfg &c, double phi_deg) {
	double angle = deg_to_rad(phi_deg);
	double crank_radius = c.stroke * 0.5;
	double rod_length = c.rod_ratio * crank_radius;
	double crank_offset = crank_radius * std::sin(angle);
	double displacement = crank_radius * (1.0 - std::cos(angle)) + rod_length -
			std::sqrt(rod_length * rod_length - crank_offset * crank_offset);
	return c.clearance + c.piston_area * displacement;
}

// Twin of Cylinder.piped_flow: the valve's flow solved together with the pressure it raises in the pipe, p = p_ex + z m.
double piped_flow(double area, double p, double t, double p_ex, double t_ex, double z) {
	double hi = mass_flow(area, p, t, p_ex, t_ex);
	if (z <= 0.0 || hi == 0.0) return hi;
	double k = hi > 0.0 ? z * t / maxf(t_ex, 200.0) : z;
	double lo = 0.0;
	double f_lo = hi;
	double f_hi = mass_flow(area, p, t, maxf(p_ex + k * hi, 200.0), t_ex) - hi;
	double tolerance = 1.0e-9 * std::fabs(hi);
	for (int i = 0; i < 24; i++) {
		if (std::fabs(f_hi) <= tolerance) return hi;
		double m = hi - f_hi * (hi - lo) / (f_hi - f_lo);
		double f = mass_flow(area, p, t, maxf(p_ex + k * m, 200.0), t_ex) - m;
		if ((f > 0.0) == (f_hi > 0.0)) {
			f_lo *= 0.5;
		} else {
			lo = hi;
			f_lo = f_hi;
		}
		hi = m;
		f_hi = f;
	}
	return hi;
}

int flow_steps(const Cfg &c, const Cyl &y, double dphi, double dt, double pm, double tm, double p_ex, double t_ex) {
	double max_deg = c.runner_area > RUNNER_AREA ? minf(c.flow_step_deg, LARGE_RUNNER_STEP_DEG) : c.flow_step_deg;
	// Boundedness (t_70e61aba), twin of cylinder.gd: one advance never resolves more flow subdivisions than
	// the exhaust bank has cells per 720 deg cycle. Cap = EXHAUST_FLOW_BINS (bank geometry). The crank-angle
	// term was uncapped in dphi -> absurd crank speed made the substep count and frame cost unbounded. Normal
	// dphi and the frame-clock dt term sit far below the cap. minf before ceili keeps the int cast defined for
	// any finite input; non-finite / zero max_deg takes the cap explicitly (ceili(INF/NaN) is UB).
	int angle_steps = EXHAUST_FLOW_BINS;
	if (std::isfinite(dphi) && max_deg > 0.0) angle_steps = ceili(minf(std::fabs(dphi) / max_deg, (double)EXHAUST_FLOW_BINS));
	int dt_steps = 0;
	if (std::isfinite(dt)) dt_steps = ceili(minf(dt / MAX_FLOW_DT, (double)EXHAUST_FLOW_BINS));
	int steps = maxi(1, maxi(angle_steps, dt_steps));
	if (dt <= 0.0 || y.mass < 1e-7) return steps;
	double mid = y.phi + dphi * 0.5;
	double end = y.phi + dphi;
	double cd = c.valve_cd / CD_VALVE;
	double ex_area = maxf(exhaust_valve_area(c, y.phi), maxf(exhaust_valve_area(c, mid), exhaust_valve_area(c, end))) * cd;
	double in_area = maxf(intake_area(c, y.phi), maxf(intake_area(c, mid), intake_area(c, end))) * cd;
	int finer = steps;
	// Extra splits clamped in float BEFORE ceili, twin-identical with cylinder.gd: the final
	// mini(finer, maxi(steps, 24)) already bounds the result, so clamping the argument to that same
	// ceiling changes no reachable value and keeps the int cast defined for absurd-but-finite state.
	const double lim = (double)maxi(steps, 24);
	double mdot = std::fabs(mass_flow(ex_area, maxf(y.pressure, p_ex), maxf(y.temp, 250.0), minf(y.pressure, p_ex), t_ex));
	mdot = maxf(mdot, std::fabs(mass_flow(in_area, maxf(y.port_p, pm), maxf(tm, 250.0), minf(y.pressure, pm), y.temp)));
	double cap = 0.1 * y.mass;
	if (mdot * dt > cap * (double)finer) {
		finer = maxi(finer, ceili(minf(mdot * dt / cap, lim)));
	}
	double opening = maxf(ex_area, in_area);
	if (opening > 0.0) {
		double vol = y.mass * R * maxf(y.temp, 250.0) / maxf(y.pressure, 1000.0);
		double wave = std::sqrt(G * R * maxf(y.temp, 250.0));
		double dt_ok = 0.2 * vol / (opening * wave);
		if (dt_ok > 0.0) {
			finer = maxi(finer, ceili(minf(dt / dt_ok, lim)));
		}
	}
	return mini(finer, maxi(steps, 24));
}

inline bool crossed(double a, double b, double at) {
	return std::floor((b - at) / 720.0) > std::floor((a - at) / 720.0);
}

inline bool in_window(double p, double start, double length) {
	double rel = std::fmod(p - start + 720.0, 720.0);
	return rel < length;
}

inline double burn_duration_deg(double rpm) { return BURN_DEG_BASE + BURN_DEG_PER_RPM * rpm; }

inline double wiebe(double rel, double burn_deg) {
	return 1.0 - std::exp(-WIEBE_A * std::pow(clampf(rel / burn_deg, 0.0, 1.0), WIEBE_M + 1.0));
}

// Metghalchi-Keck laminar flame speed, twin of cylinder.gd flame_speed_m_s. Used by the burn length and the
// cycle-to-cycle dispersion below (t_ad4aa02f).
constexpr double FLAME_T0 = 298.0;
constexpr double FLAME_P0 = 101325.0;
constexpr double FLAME_PHI_M = 1.13;
constexpr double FLAME_S0 = 0.2632;
constexpr double FLAME_B2 = -0.8472;
constexpr double FLAME_DILUENT = 2.1;
constexpr double FLAME_DILUENT_MAX = 0.475; // just under 1 / FLAME_DILUENT, where the fitted speed reaches zero
inline double flame_speed_m_s(double t_k, double p_pa, double phi, double diluent) {
	const double su0 = FLAME_S0 + FLAME_B2 * std::pow(phi - FLAME_PHI_M, 2.0);
	const double alpha = 2.18 - 0.8 * (phi - 1.0);
	const double beta = -0.16 + 0.22 * (phi - 1.0);
	const double dil = 1.0 - FLAME_DILUENT * clampf(diluent, 0.0, FLAME_DILUENT_MAX);
	return su0 * std::pow(maxf(t_k, 200.0) / FLAME_T0, alpha) * std::pow(maxf(p_pa, 1.0) / FLAME_P0, beta) * dil;
}

// How much longer a charge burns than a wide-open one (SAE 780232), twin of cylinder.gd burn_scale.
constexpr double BURN_REF_T = 350.0;
constexpr double BURN_REF_P = 115000.0;
constexpr double BURN_REF_RESIDUAL = 0.04;
inline double burn_scale(double t_k, double p_pa, double phi, double residual) {
	const double speed = flame_speed_m_s(t_k, p_pa, phi, residual);
	if (residual > FLAME_DILUENT_MAX || speed <= 0.0) {
		return INFINITY; // the flame speed has fallen to zero: nothing burns
	}
	const double flame = flame_speed_m_s(BURN_REF_T, BURN_REF_P, phi, BURN_REF_RESIDUAL) / speed;
	const double viscosity = std::pow(maxf(t_k, 200.0) / BURN_REF_T, 1.7) * BURN_REF_P / maxf(p_pa, 1.0);
	return std::pow(flame, 2.0 / 3.0) * std::pow(viscosity, 1.0 / 3.0);
}

// Cycle-to-cycle combustion variability (t_ad4aa02f), twin of cylinder.gd _ccv_next_u / _ccv_draw. xorshift32 wraps
// mod 2^32 exactly as the GD & 0xFFFFFFFF mask; the state rides in the array as an exact double so the twins stay
// bit-synchronised. sigma = gain * x_residual * (S_L_ref / S_L); bounded Irwin-Hall(4) draw keeps the factor in range.
constexpr double CCV_SL_REF = 0.40;
constexpr double CCV_FACTOR_MIN = 0.5;
constexpr double CCV_FACTOR_MAX = 1.5;
// Validity bound on the linearized scatter, twin of cylinder.gd CCV_SIGMA_MAX (round 2, t_ad4aa02f):
// |xi| <= sqrt(12), so sigma <= 0.15 keeps the [0.5, 1.5] clamp essentially inactive (complete-burn
// scatter) and the second-order mean-work stretch accurate. Measured: cap 0.30 lifts idle pulse COV
// only to 2.05% but drifts idle rpm +35 and drops engine CORE; COV ~ 3% needs sigma ~ 0.5 (bang-bang,
// Wiebe-invalid). Shipped 0.15 = mean-work-neutral validity bound; see doc 24 round-2 wall.
constexpr double CCV_SIGMA_MAX = 0.15;
// Mean-work stretch guard, twin of cylinder.gd _ccv_mean_stretch. eps = 0.5*kappa*sigma^2, kappa = -b*W''/W',
// clamped [0, cap]. MEASURED: surrogate W'' < 0 (concave) across the envelope => guard evaluates 0 (inactive);
// mean-work neutrality at the shipped cap is from the small validity-bounded scatter, not active compensation.
constexpr double CCV_GAMMA = 1.3;
constexpr double CCV_STRETCH_MAX = 0.25;
static const double CCV_GL_T[6] = { 0.9815606342467192, 0.9041172563704749, 0.7699026741943047, 0.5873179542866175, 0.3678314989981802, 0.1252334085114689 };
static const double CCV_GL_W[6] = { 0.0471753363865118, 0.1069393259953184, 0.1600783285433462, 0.2031674267230659, 0.2334925365383548, 0.2491470458134028 };
// Work-potential surrogate W(b) and its ANALYTIC derivatives W'(b), W''(b) under the Wiebe PDF, twin of
// cylinder.gd _ccv_work_derivs (same nodes, weights, operation order). Analytic derivatives, not finite
// differences: the central second difference cancels ~1e-5 out of ~0.5 terms and amplifies the
// editor-vs-extension libm ULP difference into the burn (zx25r parity horizon 103 -> 29 frames).
// Returns (w0, w1, w2); V', V'' are slider-crank derivatives per DEGREE.
inline void ccv_work_derivs(const Cfg &c, double b, double spark, double &w0, double &w1, double &w2) {
	const double v_bdc = c.clearance + c.swept;
	const double crank_radius = c.stroke * 0.5;
	const double rod_length = c.rod_ratio * crank_radius;
	const double k = PI_ / 180.0;
	const double g = CCV_GAMMA - 1.0;
	w0 = 0.0;
	w1 = 0.0;
	w2 = 0.0;
	for (int i = 0; i < 6; i++) {
		const double wgt = CCV_GL_W[i] * 0.5;
		for (int sg = 0; sg < 2; sg++) {
			const double sgn = sg == 0 ? -1.0 : 1.0;
			const double x = 0.5 * (1.0 + sgn * CCV_GL_T[i]);
			const double q = WIEBE_A * (WIEBE_M + 1.0) * std::pow(x, WIEBE_M) * std::exp(-WIEBE_A * std::pow(x, WIEBE_M + 1.0));
			const double ang = deg_to_rad(spark + b * x);
			const double sn = std::sin(ang);
			const double cs = std::cos(ang);
			const double s2 = rod_length * rod_length - crank_radius * crank_radius * sn * sn;
			const double s = std::sqrt(s2);
			const double r = volume_at(c, spark + b * x) / v_bdc;
			const double rg = std::pow(r, g);
			const double v1 = c.piston_area * (crank_radius * sn + crank_radius * crank_radius * sn * cs / s) * k;
			const double v2 = c.piston_area * (crank_radius * cs + crank_radius * crank_radius * (cs * cs - sn * sn) / s + std::pow(crank_radius, 4.0) * sn * sn * cs * cs / (s2 * s)) * k * k;
			const double dr = v1 / v_bdc;
			w0 += wgt * q * (1.0 - rg);
			w1 += wgt * q * (-g * rg / r * dr) * x;
			w2 += wgt * q * (-g * ((g - 1.0) * rg / (r * r) * dr * dr + rg / r * (v2 / v_bdc))) * x * x;
		}
	}
}
inline double ccv_mean_stretch(const Cfg &c, double sigma, double b, double spark) {
	if (sigma <= 0.0) {
		return 0.0;
	}
	double w0, w1, w2;
	ccv_work_derivs(c, b, spark, w0, w1, w2);
	// Regularized denominator, twin of cylinder.gd: continuous where the work slope crosses zero.
	const double w1_safe = minf(w1, -1e-8 * maxf(w0, 1e-6));
	const double kappa = -b * w2 / w1_safe;
	return clampf(0.5 * kappa * sigma * sigma, 0.0, CCV_STRETCH_MAX);
}
inline uint32_t ccv_next_u32(uint32_t &s) {
	s ^= s << 13;
	s ^= s >> 17;
	s ^= s << 5;
	return s;
}
inline void ccv_draw(const Cfg &c, Cyl &y) {
	if (c.ccv_gain <= 0.0) {
		y.ccv_factor = 1.0;
		y.ccv_sigma = 0.0;
		return;
	}
	const double x_res = clampf(y.last_residual_fraction, 0.0, 0.6);
	const double phi_eq = clampf(1.0 / maxf(y.last_lambda, 0.2), 0.4, 1.6);
	const double sl = flame_speed_m_s(y.temp, y.pressure, phi_eq, x_res);
	const double sigma = minf(c.ccv_gain * x_res * (CCV_SL_REF / maxf(sl, 0.05)), CCV_SIGMA_MAX);
	y.ccv_sigma = sigma;
	const double u0 = double(ccv_next_u32(y.ccv_state)) / 4294967296.0;
	const double u1 = double(ccv_next_u32(y.ccv_state)) / 4294967296.0;
	const double u2 = double(ccv_next_u32(y.ccv_state)) / 4294967296.0;
	const double u3 = double(ccv_next_u32(y.ccv_state)) / 4294967296.0;
	const double xi = (u0 + u1 + u2 + u3 - 2.0) / 0.5773502691896258;
	y.ccv_factor = clampf(1.0 + sigma * xi, CCV_FACTOR_MIN, CCV_FACTOR_MAX);
}

void close_cycle(const Cfg &c, Cyl &y) {
	if (y.cycle_deg >= 400.0 && c.swept > 0.0) {
		y.last_imep = y.cycle_work / c.swept;
		y.last_peak_pressure = y.cycle_peak_p;
		y.last_dp_dtheta = y.cycle_max_dp;
		y.last_ca10 = y.ca10 >= 0.0 ? fposmod(y.ca10, 720.0) : -1.0;
		y.last_ca50 = y.ca50 >= 0.0 ? fposmod(y.ca50, 720.0) : -1.0;
		y.last_ca90 = y.ca90 >= 0.0 ? fposmod(y.ca90, 720.0) : -1.0;
		y.last_burn_10_90 = (y.ca10 >= 0.0 && y.ca90 >= y.ca10) ? y.ca90 - y.ca10 : 0.0;
	}
	y.cycle_work = 0.0;
	y.cycle_deg = 0.0;
	y.cycle_peak_p = 0.0;
	y.cycle_max_dp = 0.0;
	y.ca10 = -1.0;
	y.ca50 = -1.0;
	y.ca90 = -1.0;
}

// The share of the charge's fuel the flame never reached, as the exhaust valve opens. Twin of cylinder.gd _quench.
double quench(const Cfg &c, Cyl &y) {
	if (y.burn_energy <= 0.0) {
		return 1.0; // nothing was lit
	}
	if (y.burnt >= WIEBE_END) {
		return 0.0; // the flame got through the whole charge
	}
	y.fuel_unburnt_kg += y.burn_energy_left / (c.tank_lhv * COMBUSTION_EFFICIENCY);
	y.burn_energy_left = 0.0;
	return 1.0 - y.burnt;
}

// Splits the gas trapped at intake closing into air and burnt gas. Air and fuel a misfire left behind join this charge.
// Twin of cylinder.gd _trap.
void trap(Cyl &y, double pm, double &left_air_kg, double &left_fuel_kg) {
	double came_back = 0.0;
	if (pm < P0 * OVERLAP_RETURN_BELOW) {
		came_back = minf(maxf(y.overlap_out - y.back_kg, 0.0), maxf(y.mass - y.residual_kg, 0.0));
	}
	y.overlap_out = 0.0;
	const double old = minf(y.residual_kg + came_back, y.mass);
	left_air_kg = old * y.left_air;
	left_fuel_kg = old * y.left_fuel;
	y.last_fresh_kg = y.mass - old + left_air_kg;
	y.last_ivc_temp = y.temp;
	y.last_residual_fraction = (old - left_air_kg - left_fuel_kg) / maxf(y.mass, 1.0e-12);
}

void fuel_charge(const Cfg &c, Cyl &y, double lambda, bool spark, bool limiter_cut, double left_air_kg, double left_fuel_kg) {
	y.last_lambda = 1.0;
	double fresh = y.last_fresh_kg;
	bool lit = (bool)spark;
	// A fuel cut (deceleration / limiter) stops the INJECTOR, not the port-wall film. Film evaporation is driven
	// by the port conditions (the Aquino x-tau model), not by the injector pulse, so the film keeps boiling into
	// the charge through the cut. With the throttle shut there is little fresh air, so that fuel runs far too rich
	// to light and leaves unlit — the hydrocarbon charge that pops in the hot exhaust on an overrun. Freezing the
	// film on the cut (the old early-return) left the port dry and made a closed-throttle lift-off silent.
	double sprayed = 0.0;
	if (!limiter_cut && lambda < MISFIRE_LAMBDA) {
		double wanted = (fresh - left_air_kg) / (c.tank_afr * lambda); // the ECU meters the air that came in, not what a misfire left
		sprayed = minf(wanted, y.tank_mass);
		y.tank_mass -= sprayed;
	}
	double evap = y.film_kg / FILM_EVAP_CYCLES;
	y.film_kg += FILM_DEPOSIT * sprayed - evap;
	double supplied = (1.0 - FILM_DEPOSIT) * sprayed + evap;
	const double fuel = supplied + left_fuel_kg;
	if (fuel <= 0.0) {
		return; // cut with a dry port: nothing to burn or carry, charge stays as it was
	}
	y.mass += supplied;
	y.u += supplied * gp_u(y.burnt, y.temp);
	if (!lit) {
		y.fuel_unburnt_kg = fuel;
		return;
	}
	y.last_lambda = fresh / (c.tank_afr * fuel);
	double burnable = minf(fuel, fresh / c.tank_afr);
	if (!limiter_cut) {
		y.burn_scale = burn_scale(y.temp, y.pressure, clampf(1.0 / maxf(y.last_lambda, 0.2), 0.4, 1.6), y.last_residual_fraction);
		if (!std::isfinite(y.burn_scale)) { // too diluted or too lean for a flame to travel: a misfire
			y.fuel_unburnt_kg = fuel;
			y.burn_scale = 1.0; // a fuel-cut cycle keeps the last length, and must not find an endless one
			return;
		}
	}
	// Too rich to light: the air cannot burn all the fuel in the charge, and the rest leaves unburnt (a wet manifold on a
	// closed-throttle overrun does exactly this, and it is what lights the pipe on the way down).
	if (y.last_lambda < RICH_MISFIRE_LAMBDA) {
		y.fuel_unburnt_kg = fuel - burnable;
	}
	y.burn_energy = burnable * c.tank_lhv * COMBUSTION_EFFICIENCY;
	y.burn_energy_left = y.burn_energy;
	// A fuel-cut cycle burning a trace of film is not a firing event: exhaust_temp is held through the cut (EVO update).
	// Registering the trace burn as fired snaps exhaust_temp to cool pumped gas and steps the exhaust note into a transient.
	y.fired = !limiter_cut;
	if (y.fired) {
		ccv_draw(c, y); // per-cycle burn-duration dispersion (t_ad4aa02f); twin of cylinder.gd _fuel_charge
	}
}

void load(const double *s, Cyl &y) {
	y.phi = s[CylinderKernel::S_PHI];
	y.mass = s[CylinderKernel::S_MASS];
	y.temp = s[CylinderKernel::S_TEMP];
	y.pressure = s[CylinderKernel::S_PRESSURE];
	y.burn_energy_left = s[CylinderKernel::S_BURN_ENERGY_LEFT];
	y.burn_energy = s[CylinderKernel::S_BURN_ENERGY];
	y.port_p = s[CylinderKernel::S_PORT_P];
	y.runner_q = s[CylinderKernel::S_RUNNER_Q];
	y.exhaust_temp = s[CylinderKernel::S_EXHAUST_TEMP];
	y.peak_temp = s[CylinderKernel::S_PEAK_TEMP];
	y.last_peak_temp = s[CylinderKernel::S_LAST_PEAK_TEMP];
	y.last_lambda = s[CylinderKernel::S_LAST_LAMBDA];
	y.fired = s[CylinderKernel::S_FIRED] != 0.0;
	y.fuel_unburnt_kg = s[CylinderKernel::S_FUEL_UNBURNT_KG];
	y.port_heat = s[CylinderKernel::S_PORT_HEAT];
	y.backfire_j = s[CylinderKernel::S_BACKFIRE_J];
	y.residual_kg = s[CylinderKernel::S_RESIDUAL_KG];
	y.film_kg = s[CylinderKernel::S_FILM_KG];
	y.overlap_out = s[CylinderKernel::S_OVERLAP_OUT];
	y.burnt = s[CylinderKernel::S_BURNT];
	y.wall_loss_j = s[CylinderKernel::S_WALL_LOSS_J];
	y.u = s[CylinderKernel::S_U];
	y.enthalpy_in_j = s[CylinderKernel::S_ENTHALPY_IN_J];
	y.enthalpy_out_j = s[CylinderKernel::S_ENTHALPY_OUT_J];
	y.exhaust_mdot = s[CylinderKernel::S_EXHAUST_MDOT];
	y.exhaust_power = s[CylinderKernel::S_EXHAUST_POWER];
	y.cycle_work = s[CylinderKernel::S_CYCLE_WORK];
	y.cycle_deg = s[CylinderKernel::S_CYCLE_DEG];
	y.cycle_peak_p = s[CylinderKernel::S_CYCLE_PEAK_P];
	y.cycle_max_dp = s[CylinderKernel::S_CYCLE_MAX_DP];
	y.cycle_p = s[CylinderKernel::S_CYCLE_P];
	y.ca10 = s[CylinderKernel::S_CA10];
	y.ca50 = s[CylinderKernel::S_CA50];
	y.ca90 = s[CylinderKernel::S_CA90];
	y.last_imep = s[CylinderKernel::S_LAST_IMEP];
	y.last_peak_pressure = s[CylinderKernel::S_LAST_PEAK_PRESSURE];
	y.last_dp_dtheta = s[CylinderKernel::S_LAST_DP_DTHETA];
	y.last_ca10 = s[CylinderKernel::S_LAST_CA10];
	y.last_ca50 = s[CylinderKernel::S_LAST_CA50];
	y.last_ca90 = s[CylinderKernel::S_LAST_CA90];
	y.last_burn_10_90 = s[CylinderKernel::S_LAST_BURN_10_90];
	y.last_fresh_kg = s[CylinderKernel::S_LAST_FRESH_KG];
	y.last_ivc_temp = s[CylinderKernel::S_LAST_IVC_TEMP];
	y.ivc_p = s[CylinderKernel::S_IVC_P];
	y.ivc_v = s[CylinderKernel::S_IVC_V];
	y.ivc_t = s[CylinderKernel::S_IVC_T];
	y.residual_temp = s[CylinderKernel::S_RESIDUAL_TEMP];
	y.unlit_kg = s[CylinderKernel::S_UNLIT_KG];
	y.unlit_j = s[CylinderKernel::S_UNLIT_J];
	y.last_residual_fraction = s[CylinderKernel::S_LAST_RESIDUAL_FRACTION];
	y.tank_mass = s[CylinderKernel::S_TANK_MASS];
	y.node_p = s[CylinderKernel::S_NODE_P];
	y.node_supply = s[CylinderKernel::S_NODE_SUPPLY];
	y.node_plate_area = s[CylinderKernel::S_NODE_PLATE_AREA];
	y.node_bypass_area = s[CylinderKernel::S_NODE_BYPASS_AREA];
	y.ccv_state = (uint32_t)s[CylinderKernel::S_CCV_STATE];
	y.ccv_factor = s[CylinderKernel::S_CCV_FACTOR];
	y.ccv_sigma = s[CylinderKernel::S_CCV_SIGMA];
	y.back_kg = s[CylinderKernel::S_BACK_KG];
	y.back_temp = s[CylinderKernel::S_BACK_TEMP];
	y.burn_scale = s[CylinderKernel::S_BURN_SCALE];
	y.new_air = s[CylinderKernel::S_NEW_AIR_KG];
	y.left_air = s[CylinderKernel::S_LEFT_AIR];
	y.left_fuel = s[CylinderKernel::S_LEFT_FUEL];
}

void store(double *s, const Cyl &y) {
	s[CylinderKernel::S_PHI] = y.phi;
	s[CylinderKernel::S_MASS] = y.mass;
	s[CylinderKernel::S_TEMP] = y.temp;
	s[CylinderKernel::S_PRESSURE] = y.pressure;
	s[CylinderKernel::S_BURN_ENERGY_LEFT] = y.burn_energy_left;
	s[CylinderKernel::S_BURN_ENERGY] = y.burn_energy;
	s[CylinderKernel::S_PORT_P] = y.port_p;
	s[CylinderKernel::S_RUNNER_Q] = y.runner_q;
	s[CylinderKernel::S_EXHAUST_TEMP] = y.exhaust_temp;
	s[CylinderKernel::S_PEAK_TEMP] = y.peak_temp;
	s[CylinderKernel::S_LAST_PEAK_TEMP] = y.last_peak_temp;
	s[CylinderKernel::S_LAST_LAMBDA] = y.last_lambda;
	s[CylinderKernel::S_FIRED] = y.fired ? 1.0 : 0.0;
	s[CylinderKernel::S_FUEL_UNBURNT_KG] = y.fuel_unburnt_kg;
	s[CylinderKernel::S_PORT_HEAT] = y.port_heat;
	s[CylinderKernel::S_BACKFIRE_J] = y.backfire_j;
	s[CylinderKernel::S_RESIDUAL_KG] = y.residual_kg;
	s[CylinderKernel::S_FILM_KG] = y.film_kg;
	s[CylinderKernel::S_OVERLAP_OUT] = y.overlap_out;
	s[CylinderKernel::S_BURNT] = y.burnt;
	s[CylinderKernel::S_WALL_LOSS_J] = y.wall_loss_j;
	s[CylinderKernel::S_U] = y.u;
	s[CylinderKernel::S_ENTHALPY_IN_J] = y.enthalpy_in_j;
	s[CylinderKernel::S_ENTHALPY_OUT_J] = y.enthalpy_out_j;
	s[CylinderKernel::S_EXHAUST_MDOT] = y.exhaust_mdot;
	s[CylinderKernel::S_EXHAUST_POWER] = y.exhaust_power;
	s[CylinderKernel::S_CYCLE_WORK] = y.cycle_work;
	s[CylinderKernel::S_CYCLE_DEG] = y.cycle_deg;
	s[CylinderKernel::S_CYCLE_PEAK_P] = y.cycle_peak_p;
	s[CylinderKernel::S_CYCLE_MAX_DP] = y.cycle_max_dp;
	s[CylinderKernel::S_CYCLE_P] = y.cycle_p;
	s[CylinderKernel::S_CA10] = y.ca10;
	s[CylinderKernel::S_CA50] = y.ca50;
	s[CylinderKernel::S_CA90] = y.ca90;
	s[CylinderKernel::S_LAST_IMEP] = y.last_imep;
	s[CylinderKernel::S_LAST_PEAK_PRESSURE] = y.last_peak_pressure;
	s[CylinderKernel::S_LAST_DP_DTHETA] = y.last_dp_dtheta;
	s[CylinderKernel::S_LAST_CA10] = y.last_ca10;
	s[CylinderKernel::S_LAST_CA50] = y.last_ca50;
	s[CylinderKernel::S_LAST_CA90] = y.last_ca90;
	s[CylinderKernel::S_LAST_BURN_10_90] = y.last_burn_10_90;
	s[CylinderKernel::S_LAST_FRESH_KG] = y.last_fresh_kg;
	s[CylinderKernel::S_LAST_IVC_TEMP] = y.last_ivc_temp;
	s[CylinderKernel::S_IVC_P] = y.ivc_p;
	s[CylinderKernel::S_IVC_V] = y.ivc_v;
	s[CylinderKernel::S_IVC_T] = y.ivc_t;
	s[CylinderKernel::S_RESIDUAL_TEMP] = y.residual_temp;
	s[CylinderKernel::S_UNLIT_KG] = y.unlit_kg;
	s[CylinderKernel::S_UNLIT_J] = y.unlit_j;
	s[CylinderKernel::S_LAST_RESIDUAL_FRACTION] = y.last_residual_fraction;
	s[CylinderKernel::S_TANK_MASS] = y.tank_mass;
	s[CylinderKernel::S_NODE_P] = y.node_p;
	s[CylinderKernel::S_NODE_PLATE_MASS] = y.node_plate_mass;
	s[CylinderKernel::S_NODE_BYPASS_MASS] = y.node_bypass_mass;
	s[CylinderKernel::S_CCV_STATE] = (double)y.ccv_state;
	s[CylinderKernel::S_CCV_FACTOR] = y.ccv_factor;
	s[CylinderKernel::S_CCV_SIGMA] = y.ccv_sigma;
	s[CylinderKernel::S_BACK_KG] = y.back_kg;
	s[CylinderKernel::S_BACK_TEMP] = y.back_temp;
	s[CylinderKernel::S_BURN_SCALE] = y.burn_scale;
	s[CylinderKernel::S_NEW_AIR_KG] = y.new_air;
	s[CylinderKernel::S_LEFT_AIR] = y.left_air;
	s[CylinderKernel::S_LEFT_FUEL] = y.left_fuel;
}

} // namespace

void CylinderKernel::_bind_methods() {
	ClassDB::bind_static_method("CylinderKernel",
			D_METHOD("advance", "state", "cfg", "icurve", "ecurve", "dphi", "dt", "pm", "tm", "ign_phi", "firing", "tank_afr",
					"tank_lhv", "lambda", "spark", "limiter_cut", "p_ex", "t_ex", "flow_step_deg"),
			&CylinderKernel::advance);
	ClassDB::bind_static_method("CylinderKernel", D_METHOD("state_size"), &CylinderKernel::state_size);
	ClassDB::bind_static_method("CylinderKernel", D_METHOD("config_size"), &CylinderKernel::config_size);
	ClassDB::bind_static_method("CylinderKernel", D_METHOD("supports_smooth_seat_ramps"), &CylinderKernel::supports_smooth_seat_ramps);
}

PackedFloat64Array CylinderKernel::advance(PackedFloat64Array state, const PackedFloat64Array &cfg,
		const PackedFloat64Array &icurve, const PackedFloat64Array &ecurve, double dphi, double dt, double pm, double tm,
		double ign_phi, bool firing, double tank_afr, double tank_lhv, double lambda, bool spark, bool limiter_cut,
		double p_ex, double t_ex, double flow_step_deg) {
	if (state.size() < S_SIZE || cfg.size() < C_RUNNER_AREA) {
		return state;
	}
	const double *k = cfg.ptr();
	Cfg c;
	c.bore = k[C_BORE];
	c.piston_area = k[C_PISTON_AREA];
	c.stroke = k[C_STROKE];
	c.swept = k[C_SWEPT];
	c.clearance = k[C_CLEARANCE];
	c.recip_kg = k[C_RECIP_KG];
	c.rod_ratio = k[C_ROD_RATIO];
	c.intake_open = k[C_INTAKE_OPEN];
	c.intake_close = k[C_INTAKE_CLOSE];
	c.exhaust_open = k[C_EXHAUST_OPEN];
	c.exhaust_close = k[C_EXHAUST_CLOSE];
	c.intake_lift = k[C_INTAKE_LIFT];
	c.exhaust_lift = k[C_EXHAUST_LIFT];
	c.intake_valve_d = k[C_INTAKE_VALVE_D];
	c.exhaust_valve_d = k[C_EXHAUST_VALVE_D];
	c.intake_seat_d = cfg.size() > C_INTAKE_SEAT_D ? k[C_INTAKE_SEAT_D] : c.intake_valve_d;
	c.exhaust_seat_d = cfg.size() > C_EXHAUST_SEAT_D ? k[C_EXHAUST_SEAT_D] : c.exhaust_valve_d;
	c.runner_length = k[C_RUNNER_LENGTH];
	c.runner_area = cfg.size() > C_RUNNER_AREA ? k[C_RUNNER_AREA] : RUNNER_AREA;
	c.wall_heat_scale = k[C_WALL_HEAT_SCALE];
	c.wall_temp = cfg.size() > C_WALL_TEMP ? k[C_WALL_TEMP] : WALL_TEMP;
	c.port_throat_area = cfg.size() > C_PORT_THROAT_AREA ? k[C_PORT_THROAT_AREA] : INTAKE_PORT_AREA;
	c.port_loss_k = cfg.size() > C_PORT_LOSS_K ? k[C_PORT_LOSS_K] : RUNNER_LOSS;
	c.node_volume = cfg.size() > C_NODE_VOLUME ? k[C_NODE_VOLUME] : 0.0;
	c.ccv_gain = cfg.size() > C_CCV_GAIN ? k[C_CCV_GAIN] : 0.0;
	c.pipe_cells = cfg.size() > C_PIPE_CELLS ? (int)clampf(k[C_PIPE_CELLS], 0.0, (double)PIPE_MAX_CELLS) : 0;
	c.valve_cd = k[C_VALVE_CD];
	c.intake_profile = (int)k[C_INTAKE_PROFILE];
	c.exhaust_profile = (int)k[C_EXHAUST_PROFILE];
	c.intake_open_ramp = k[C_INTAKE_OPEN_RAMP];
	c.intake_close_ramp = k[C_INTAKE_CLOSE_RAMP];
	c.exhaust_open_ramp = k[C_EXHAUST_OPEN_RAMP];
	c.exhaust_close_ramp = k[C_EXHAUST_CLOSE_RAMP];
	c.intake_dur050 = k[C_INTAKE_DURATION_050];
	c.exhaust_dur050 = k[C_EXHAUST_DURATION_050];
	c.icurve = icurve.ptr();
	c.icurve_pairs = (int)(icurve.size() / 2);
	c.ecurve = ecurve.ptr();
	c.ecurve_pairs = (int)(ecurve.size() / 2);
	c.flow_step_deg = flow_step_deg;
	c.tank_afr = tank_afr;
	c.tank_lhv = tank_lhv;

	double *s = state.ptrw();
	Cyl y;
	load(s, y);
	y.node_plate_mass = 0.0; // out-accumulators reset each advance (the lead books them against the intake)
	y.node_bypass_mass = 0.0;

	const double exhaust_z = s[S_EXHAUST_Z];
	const int steps = flow_steps(c, y, dphi, dt, pm, tm, p_ex, t_ex);
	const double sd = dphi / steps;
	const double sdt = dt / steps;
	double work = 0.0;
	double theta = 0.0;
	double drawn = 0.0;
	const double w = dt > 0.0 ? deg_to_rad(dphi) / dt : 0.0;
	const double crank_r = c.stroke * 0.5;
	const double burn_nom = burn_duration_deg(w * 60.0 / TAU_) * y.burn_scale;
	double burn_deg = burn_nom * y.ccv_factor;
	if (y.ccv_sigma > 0.0) {
		// Mean-work-neutral scatter, twin of cylinder.gd: stretch the mean burn by the second-order
		// compensation, then re-clamp the total factor so the boundedness contract holds.
		burn_deg = burn_nom * clampf(y.ccv_factor * (1.0 + ccv_mean_stretch(c, y.ccv_sigma, burn_nom, ign_phi)), CCV_FACTOR_MIN, CCV_FACTOR_MAX);
	}
	// The flame has from the spark to exhaust opening. What it has not reached by then leaves unburnt.
	const double flame_deg = minf(burn_deg, fposmod(c.exhaust_open - ign_phi, 720.0));
	double previous_volume = volume_at(c, y.phi);
	double ex_mass = 0.0;
	double ex_energy = 0.0;
	Pipe pipe;
	if (c.pipe_cells > 0) {
		pipe.n = c.pipe_cells;
		pipe.rho = s + S_PIPE;
		pipe.ru = s + S_PIPE + PIPE_MAX_CELLS;
		pipe.re = s + S_PIPE + 2 * PIPE_MAX_CELLS;
		pipe.dx = c.runner_length / c.pipe_cells;
		pipe.area = c.runner_area;
		pipe.diam = std::sqrt(4.0 * c.runner_area / PI_);
		if ((int)s[S_PIPE_CELLS] != c.pipe_cells) {
			pipe.reset(c.node_volume > 0.0 ? y.node_p : pm, tm);
			s[S_PIPE_CELLS] = c.pipe_cells;
		}
	}
	for (int i = 0; i < steps; i++) {
		double p0 = y.phi;
		double p1 = y.phi + sd;
		double next_volume = volume_at(c, p1);
		double dv = next_volume - previous_volume;
		if (crossed(p0, p1, c.intake_open)) {
			close_cycle(c, y);
			y.last_peak_temp = y.peak_temp;
			y.peak_temp = y.temp;
			y.burnt = 0.0;
		}

		double v_run = y.runner_q / (c.runner_area * 1.2);
		double drag = 0.5 * c.port_loss_k * 1.2 * v_run * std::fabs(v_run);
		double intake_lift_now = intake_lift_at(c, p0);
		const double a_in = 0.5 * PI_ * c.intake_seat_d * c.intake_seat_d * c.valve_cd * flow_coefficient(intake_lift_now, c.intake_seat_d) / (CD_VALVE * CD_VALVE);
		double m_in = 0.0;
		double runner_in = 0.0; // kg the 1D runner took in at its open end this step
		if (c.pipe_cells > 0) {
			const double before = pipe.bellmouth_kg;
			const double p_cyl = y.pressure, t_cyl = y.temp;
			auto valve = [&](double pp, double tt, double rise) { return mass_flow(a_in, pp, tt, p_cyl + rise, t_cyl); };
			// an individual throttle: the runner draws from the body's own volume, which the plate and bypass fill
			auto feed = [&](double h, double m_runner) {
				if (c.node_volume <= 0.0) {
					return pm;
				}
				double pn = y.node_p;
				double fp0 = node_flow(y.node_plate_area, y.node_supply, pn, tm);
				double fb0 = node_flow(y.node_bypass_area, y.node_supply, pn, tm);
				double sp = (node_flow(y.node_plate_area, y.node_supply, pn + NODE_FLOW_PROBE_PA, tm) - fp0) / NODE_FLOW_PROBE_PA;
				double sb = (node_flow(y.node_bypass_area, y.node_supply, pn + NODE_FLOW_PROBE_PA, tm) - fb0) / NODE_FLOW_PROBE_PA;
				double cn = R * tm / c.node_volume * h;
				y.node_p = (pn + cn * (fp0 + fb0 - (sp + sb) * pn - m_runner)) / (1.0 - cn * (sp + sb));
				y.node_plate_mass += (fp0 + sp * (y.node_p - pn)) * h;
				y.node_bypass_mass += (fb0 + sb * (y.node_p - pn)) * h;
				return y.node_p;
			};
			m_in = pipe.advance(sdt, c.node_volume > 0.0 ? y.node_p : pm, tm, valve, t_cyl, feed, previous_volume);
			runner_in = pipe.bellmouth_kg - before;
		} else {
			m_in = mass_flow(a_in, y.port_p, y.back_kg > 0.0 ? y.back_temp : tm, y.pressure, y.temp) * sdt;
		}
		double exhaust_lift_now = exhaust_lift_at(c, p0);
		// Hot gas takes more of the port than intake air does, as in cylinder.gd: m_port is m_in in kg of intake air.
		double m_port = m_in + minf(maxf(m_in, 0.0), y.back_kg) * (y.back_temp / tm - 1.0);
		if (m_in < 0.0 && exhaust_lift_now > 0.0) {
			m_port = m_in * y.temp / tm;
			y.overlap_out -= m_in;
			y.back_temp = (y.back_temp * y.back_kg - y.temp * m_in) / (y.back_kg - m_in);
			y.back_kg -= m_in;
		}
		if (c.pipe_cells > 0) {
			y.port_p = pipe.pressure(pipe.n - 1);
			y.runner_q = pipe.inflow;
		} else {
			// Solve runner inertia and port pressure together, as in cylinder.gd.
			double air_a = c.runner_area / c.runner_length * sdt;
			double port_c = R * tm / (c.runner_area * c.runner_length); // runner gas volume A*L, as in cylinder.gd
			double k = port_c * air_a * sdt;
			// The runner+port solve is linear in the upstream boundary pressure pb: q' = Q0 + Qp*pb. For a shared
			// manifold pb is the passed pm (bit-identical to before). For an ITB node pb is the node's NEW pressure,
			// solved implicitly with the node filling-emptying equation so the node conserves mass at any throttle
			// (t_ca171b48): denominator 1 - Cn*S_in + Cn*Qp > 1 (S_in<=0, Qp>0), unconditionally stable, no floor.
			// The inflow linearization is f(pn_new) = fp0 + S_in*(pn_new - pn), so the numerator carries -S_in*pn
			// (t_a23d6af3): without it the fixed point demands fp = Q + |S_in|*pn, a spurious source that choked
			// WOT to ~0.75 supply while the booked plate mass no longer matched the runner draw.
			double pb = pm;
			if (c.node_volume > 0.0) {
				double m_in_rate = sdt > 0.0 ? m_port / sdt : 0.0;
				double Q0 = (y.runner_q - air_a * (y.port_p + drag) + k * m_in_rate) / (1.0 + k);
				double Qp = air_a / (1.0 + k);
				double pn = y.node_p;
				double fp0 = node_flow(y.node_plate_area, y.node_supply, pn, tm);
				double fb0 = node_flow(y.node_bypass_area, y.node_supply, pn, tm);
				double fp1 = node_flow(y.node_plate_area, y.node_supply, pn + NODE_FLOW_PROBE_PA, tm);
				double fb1 = node_flow(y.node_bypass_area, y.node_supply, pn + NODE_FLOW_PROBE_PA, tm);
				double sp = (fp1 - fp0) / NODE_FLOW_PROBE_PA;
				double sb = (fb1 - fb0) / NODE_FLOW_PROBE_PA;
				double S_in = sp + sb;
				double Cn = R * tm / c.node_volume * sdt;
				double pn_new = (pn + Cn * (fp0 + fb0 - S_in * pn - Q0)) / (1.0 - Cn * S_in + Cn * Qp);
				double d = pn_new - pn;
				y.node_plate_mass += (fp0 + sp * d) * sdt;
				y.node_bypass_mass += (fb0 + sb * d) * sdt;
				y.node_p = pn_new;
				pb = pn_new;
			}
			double dp = (port_c * sdt * y.runner_q + k * (pb - y.port_p - drag) - port_c * m_port) / (1.0 + k);
			y.runner_q += air_a * (pb - y.port_p - drag - dp);
			y.port_p = clampf(y.port_p + dp, 1000.0, 3.0 * P0);
		}
		double m_out = piped_flow(0.5 * PI_ * c.exhaust_seat_d * c.exhaust_seat_d * c.valve_cd * flow_coefficient(exhaust_lift_now, c.exhaust_seat_d) / (CD_VALVE * CD_VALVE),
							   y.pressure, y.temp, p_ex, t_ex, exhaust_z) *
				sdt;
		if (sdt > 0.0 && std::isfinite(p0) && std::isfinite(p1)) {
			// Boundedness (t_70e61aba), twin of cylinder.gd: a >= 720 deg window writes every bin the same flow,
			// so a single fill is the EXACT final state of the walk (>= BINS+1 consecutive indices cover every
			// residue mod BINS). Span checked in double before any int cast; cap = bank cell count. Absurd
			// accumulated phase reduced mod 720 first (reducing p by 720 shifts floor(p*BINS/720) by exactly
			// BINS -> posmod-identical). Index computed as p*BINS/720 in the ORIGINAL order -> bit-identical
			// to the pre-cap walk in range.
			double pp0 = p0, pp1 = p1;
			if (std::fabs(pp0) > 7.0e18 || std::fabs(pp1) > 7.0e18) {
				pp0 = std::fmod(pp0, 720.0); if (pp0 < 0.0) pp0 += 720.0;
				pp1 = pp0 + (p1 - p0);
			}
			const double fb = pp0 * EXHAUST_FLOW_BINS / 720.0, lb = pp1 * EXHAUST_FLOW_BINS / 720.0;
			// stored as a 32-bit float, as the GDScript PackedFloat32Array does
			const double v = (double)(float)(m_out / sdt);
			if (lb - fb >= (double)EXHAUST_FLOW_BINS) {
				for (int b = 0; b < EXHAUST_FLOW_BINS; b++) s[S_BINS + b] = v;
			} else {
				const int64_t first_bin = (int64_t)std::floor(fb);
				const int64_t last_bin = (int64_t)std::floor(lb);
				for (int64_t bi = first_bin; bi <= last_bin; bi++) {
					s[S_BINS + (int)((bi % EXHAUST_FLOW_BINS + EXHAUST_FLOW_BINS) % EXHAUST_FLOW_BINS)] = v;
				}
			}
		}

		if (crossed(p0, p1, c.exhaust_open)) {
			y.new_air = 0.0; // here, not at intake opening: without overlap the exhaust closes first, on the old charge
			const double unburnt = quench(c, y);
			y.left_air = y.last_fresh_kg * unburnt / maxf(y.mass, 1.0e-12);
			y.left_fuel = y.fuel_unburnt_kg / maxf(y.mass, 1.0e-12);
			const double share = unburnt > 0.0 ? unburnt : 1.0; // of the charge that leaves as it came in
			const double air_out = y.last_fresh_kg * share;
			if (y.fuel_unburnt_kg > 0.0) {
				// only what the charge's air can burn pops; the rest passes as hydrocarbons
				const double burnable = std::min(y.fuel_unburnt_kg, air_out / c.tank_afr);
				// Gas-state ignition (t_a3336eab G4), twin of cylinder.gd: the unlit charge lights where it meets the
				// previous cycle's hot blowdown in the port, not off the port wall. Ignition site = the flammability-
				// boundary pocket (charge fraction 0.5, ExhaustGas.FLAMMABLE_CHARGE_FRACTION / NFPA 69), whose mass-
				// weighted GAS temp is 0.5*(charge EVO temp + held blowdown exhaust_temp). Mirrors ExhaustGas.IGNITION_K.
				const double t_mix = 0.5 * (y.temp + y.exhaust_temp);
				if (t_mix >= AUTO_IGNITE_K && burnable > 0.0 && share >= FLAMMABLE_CHARGE_FRACTION) {
				    y.backfire_j += burnable * c.tank_lhv * BACKFIRE_BURN;
				}
				y.unlit_kg += y.fuel_unburnt_kg + air_out;
				y.unlit_j += burnable * c.tank_lhv * COMBUSTION_EFFICIENCY;
				y.fuel_unburnt_kg = 0.0;
			}
		}
		if (y.fired && crossed(p0, p1, c.exhaust_open)) {
			y.exhaust_temp = y.temp;
		}
		if (crossed(p0, p1, c.exhaust_close)) {
			y.residual_kg = y.mass - y.new_air;
			// The gas left at exhaust closing is burnt products, not air, and it is hot. Carry its temperature, or the
			// residual is later counted as cold fresh charge and the first cycles of a start read far too lean to light.
			y.residual_temp = y.temp;
			y.overlap_out = y.back_kg; // what came back before now is inside residual_kg already
		}

		if (crossed(p0, p1, c.intake_close)) {
			y.ivc_p = y.pressure;
			y.ivc_v = next_volume;
			y.ivc_t = y.temp;
			y.fired = false;
			y.burn_energy = 0.0;
			y.burn_energy_left = 0.0;
			y.fuel_unburnt_kg = 0.0;
			double left_air_kg = 0.0, left_fuel_kg = 0.0;
			trap(y, pm, left_air_kg, left_fuel_kg);
			if (firing) {
				fuel_charge(c, y, lambda, spark, limiter_cut, left_air_kg, left_fuel_kg);
			}
		}

		double dq = 0.0;
		if (spark && y.burn_energy_left > 0.0 && in_window(p0, ign_phi, flame_deg)) {
			double rel = std::fmod(p0 - ign_phi + 720.0, 720.0);
			dq = minf(y.burn_energy_left, y.burn_energy * (wiebe(rel + sd, burn_deg) - wiebe(rel, burn_deg)));
			y.burn_energy_left -= dq;
			y.burnt = 1.0 - y.burn_energy_left / y.burn_energy;
		} else if (!spark && y.burn_energy_left > 0.0 && in_window(p0, ign_phi, flame_deg)) {
			// the spark was cut after this charge got its fuel: the fuel never burns, and it leaves unlit into the exhaust, where it pops
			y.fuel_unburnt_kg += y.burn_energy_left / (c.tank_lhv * COMBUSTION_EFFICIENCY);
			y.burn_energy_left = 0.0;
		}

		double liner = (next_volume - c.clearance) / c.piston_area;
		double wall_area = 2.0 * c.piston_area + PI_ * c.bore * maxf(liner, 0.0);
		const bool gas_exchange = in_window(p0, c.intake_open, c.intake_close - c.intake_open) || in_window(p0, c.exhaust_open, c.exhaust_close - c.exhaust_open);
		const double h_wall = woschni_h(c, y, w, next_volume, y.burnt > 0.0, gas_exchange);
		double q_loss = h_wall * wall_area * (y.temp - c.wall_temp) * sdt * c.wall_heat_scale;
		y.wall_loss_j += q_loss;

		double h_in = gp_h(y.burnt, m_in >= 0.0 ? tm : y.temp) * m_in;
		if (c.pipe_cells > 0) {
			// the runner carries its own temperature: take what left the pipe at what it left with (cylinder.gd)
			const double in_kg = pipe.taken_in_kg;
			const double t_in = in_kg > 0.0 ? pipe.taken_in_kg_k / in_kg : tm;
			h_in = gp_h(y.burnt, t_in) * in_kg + gp_h(y.burnt, y.temp) * (m_in - in_kg);
			y.back_kg -= clampf(m_in, 0.0, y.back_kg);
		} else if (m_in > 0.0 && y.back_kg > 0.0) { // last out, first back in
			const double returned = minf(m_in, y.back_kg);
			y.new_air -= returned; // burnt gas coming back, not air
			h_in += (gp_h(y.burnt, y.back_temp) - gp_h(y.burnt, tm)) * returned;
			y.back_kg -= returned;
		}
		y.enthalpy_in_j += h_in;
		double h_ex = gp_h(y.burnt, m_out >= 0.0 ? y.temp : t_ex) * m_out;
		y.enthalpy_out_j += h_ex;
		ex_mass += m_out;
		ex_energy += h_ex;
		double old_pressure = y.pressure;
		double source_energy = y.u + dq + h_in - h_ex - q_loss;
		// The endpoint temperature is the root of the first law itself: m·u(T) - source + ½·(p_old + m·R·T/V)·dV = 0,
		// exact for any u(T) with the same trapezoidal p·dV the torque output uses. Mirrors cylinder.gd.
		const double new_mass = maxf(y.mass + m_in - m_out, 1e-12);
		const double half_dv_r = 0.5 * R * dv / next_volume;
		double t_new = y.temp;
		for (int i = 0; i < 4; i++) {
			const double f = new_mass * gp_u(y.burnt, t_new) - source_energy + 0.5 * old_pressure * dv + new_mass * half_dv_r * t_new;
			const double slope = new_mass * gp_cv(y.burnt, t_new) + new_mass * half_dv_r;
			t_new = clampf(t_new - f / maxf(slope, 1e-6), 200.0, 4000.0);
		}
		// what leaves takes the cylinder's own mix with it (perfect mixing)
		y.new_air = clampf(y.new_air + maxf(m_in, 0.0) - y.new_air / maxf(y.mass, 1.0e-12) * (maxf(m_out, 0.0) + maxf(-m_in, 0.0)), 0.0, new_mass);
		y.mass = new_mass;
		y.temp = t_new;
		y.u = y.mass * gp_u(y.burnt, y.temp);
		y.peak_temp = maxf(y.peak_temp, y.temp);
		// The wall is heated only while exhaust gas flows past it, so it follows THAT gas (the blowdown pulse), and a pop does
		// not spend the heat: the metal stays hot, as cylinder.gd.
		if (exhaust_lift_now > 0.0) {
			y.port_heat += (y.temp - y.port_heat) * minf(sdt / PORT_THERMAL_TAU, 1.0);
		}
		y.pressure = clampf(y.mass * R * y.temp / next_volume, 1000.0, 1.0e7);
		if (sd > 0.0 && y.cycle_deg > 0.0) {
			y.cycle_max_dp = maxf(y.cycle_max_dp, (y.pressure - y.cycle_p) / sd);
		}
		y.cycle_p = y.pressure;
		y.cycle_peak_p = maxf(y.cycle_peak_p, y.pressure);
		double boundary_work = 0.5 * (old_pressure + y.pressure) * dv;
		y.cycle_work += boundary_work;
		y.cycle_deg += sd;
		if (y.ca10 < 0.0 && y.burnt >= 0.1) {
			y.ca10 = p1;
		}
		if (y.ca50 < 0.0 && y.burnt >= 0.5) {
			y.ca50 = p1;
		}
		if (y.ca90 < 0.0 && y.burnt >= 0.9) {
			y.ca90 = p1;
		}

		double dtheta = sd * PI_ / 180.0;
		work += boundary_work - P0 * dv;
		double phi_r = deg_to_rad(p0);
		double accel_term = std::cos(phi_r) + std::cos(2.0 * phi_r) / c.rod_ratio;
		work += -c.recip_kg * crank_r * crank_r * w * w * accel_term * std::sin(phi_r) * dtheta;
		theta += dtheta;
		drawn += c.pipe_cells > 0 ? runner_in : y.runner_q * sdt;
		y.phi = p1;
		previous_volume = next_volume;
	}
	y.exhaust_mdot = dt > 0.0 ? ex_mass / dt : 0.0;
	y.exhaust_power = dt > 0.0 ? ex_energy / dt : 0.0;
	store(s, y);
	s[S_OUT_TORQUE] = theta > 0.0 ? work / theta : 0.0;
	s[S_OUT_DRAWN] = drawn;
	return state;
}
