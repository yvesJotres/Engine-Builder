#include "turbo_model.h"

#include <algorithm>
#include <cmath>

namespace engine_sim {

namespace {
constexpr double kPi = 3.14159265358979323846;
constexpr double kTau = 2.0 * kPi;

double clampd(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }
} // namespace

namespace turbo {

namespace {
// Exhaust turbine power, capped by the wastegate. Still an estimate (fixed 900 K, stoichiometric exhaust flow, the pipes'
// pressure at the inlet); port of Turbo._exhaust_turbine_power.
double exhaust_turbine_power(const IntakeModel &air, const IntakeSpec &spec, double m_flow, double target_pr,
                             double comp_eff) {
    const double gamma = intake::GAMMA;
    double P_turbine = 0.0;
    const double exh_mass_flow = m_flow * (1.0 + 1.0 / 14.7); // approx with fuel at stoich
    const double exh_T = 900.0;                                // K, estimated exhaust temp
    const double turbine_pr = air.exhaust_pa / intake::P0;
    if (turbine_pr > 1.0) {
        P_turbine = exh_mass_flow * CP_AIR * exh_T * (1.0 - std::pow(turbine_pr, -(gamma - 1.0) / gamma)) *
                    spec.turbine_efficiency;
    }
    // Wastegate: the surplus exhaust bypasses the turbine, which keeps only the power that holds the wastegate pressure
    if (spec.wastegate_type != "none" && target_pr > spec.wastegate_pressure_ratio) {
        const double wg_power = m_flow * CP_AIR * intake::T0 *
                                (std::pow(spec.wastegate_pressure_ratio, (gamma - 1.0) / gamma) - 1.0) / comp_eff;
        P_turbine = std::min(P_turbine, wg_power);
    }
    return P_turbine;
}
} // namespace

GeometryResult compressor_geometry(double omega, double m_total, const IntakeSpec &spec, double T01, double p01) {
    const double g = intake::GAMMA;
    double m = std::max(m_total, 0.0) / static_cast<double>(spec.compressor_count);
    const double d2 = spec.compressor_exducer_mm * 0.001;
    const double u2 = omega * d2 * 0.5;
    const double a2 = kPi * d2 * spec.compressor_exit_blade_height_mm * 0.001;
    const double tan_b = std::tan(spec.compressor_backsweep_deg * kPi / 180.0);
    const double m_max = spec.compressor_inducer_area_mm2 * 1e-6 * p01 * std::sqrt(g / (R_AIR * T01)) *
                         std::pow(2.0 / (g + 1.0), (g + 1.0) / (2.0 * (g - 1.0)));
    GeometryResult r;
    r.choked = m > m_max;
    if (r.choked) {
        m = m_max;
    }
    double cm = 0.0;
    for (int i = 0; i <= GEOMETRY_ITERATIONS; i++) {
        const double ct = std::max(spec.compressor_slip_factor * (u2 - cm * tan_b), 0.0);
        r.work = u2 * ct;
        r.pr = std::pow(1.0 + spec.compressor_efficiency * r.work / (CP_AIR * T01), g / (g - 1.0));
        if (i == GEOMETRY_ITERATIONS) {
            break;
        }
        const double t02 = T01 + r.work / CP_AIR;
        const double t2 = std::max(t02 - (cm * cm + ct * ct) / (2.0 * CP_AIR), 1.0); // floor only keeps the arithmetic finite
        const double rho2 = p01 * r.pr * std::pow(t2 / t02, g / (g - 1.0)) / (R_AIR * t2);
        cm = m / (rho2 * a2);
    }
    r.flow = m * static_cast<double>(spec.compressor_count);
    return r;
}

void update_geometry(IntakeModel &air, double dt, const IntakeSpec &spec, double m_dot_engine) {
    air.flow_avg += (m_dot_engine - air.flow_avg) * (1.0 - std::exp(-dt / FLOW_AVG_TIME));
    const double m_flow = air.flow_avg;
    const double omega = air.compressor_speed_rpm * kTau / 60.0;
    const GeometryResult c = compressor_geometry(omega, m_flow, spec, intake::T0, intake::P0);
    const double p_comp = c.flow * c.work;
    const double p_turbine = exhaust_turbine_power(air, spec, m_flow, c.pr, spec.compressor_efficiency);
    if (spec.compressor_inertia_kgm2 > 0.0) {
        const double omega2 =
            std::max(omega * omega + 2.0 * (p_turbine - p_comp) * dt / spec.compressor_inertia_kgm2, 0.0);
        air.compressor_speed_rpm = std::sqrt(omega2) * 60.0 / kTau;
    }
    // the throttle sits after the compressor: it changes the flow the compressor sees, not the pressure ratio at a given flow and speed
    air.compressor_pr = c.pr;
    air.compressor_eff = spec.compressor_efficiency;
    if (c.choked) {
        air.choke_count += 1;
    }
}

void update_map(IntakeModel &air, double dt, const IntakeSpec &spec, double m_dot_engine, double throttle,
                bool engine_running) {
    if (!air.compressor_map || air.compressor_map->speed_lines.empty()) {
        return;
    }
    const CompressorMap &map = *air.compressor_map;

    // Inlet conditions (pre-compressor)
    const double T_in = intake::T0;
    const double P_in = intake::P0;

    // Corrected flow from engine demand
    air.flow_avg += (m_dot_engine - air.flow_avg) * (1.0 - std::exp(-dt / FLOW_AVG_TIME));
    const double m_flow = air.flow_avg;
    const double corr_flow = map.correct_flow(m_flow, T_in, P_in);

    // Current corrected speed
    const double corr_speed = map.correct_speed(air.compressor_speed_rpm, T_in);

    // Map lookup
    MapLookup map_res = map.lookup(corr_speed, corr_flow);
    double target_pr = map_res.pr;
    // the map starts at its lowest speed line; a wheel slower than that makes proportionally less pressure, none at rest
    target_pr = 1.0 + (target_pr - 1.0) * clampd(corr_speed / map.speed_lines[0].speed_rpm, 0.0, 1.0);
    const double comp_eff = map_res.eff;

    // Compressor power required [W]
    const double gamma = intake::GAMMA;
    const double Cp = CP_AIR;
    const double T_out_ideal = T_in * std::pow(target_pr, (gamma - 1.0) / gamma);
    const double T_out_actual = T_in + (T_out_ideal - T_in) / comp_eff;
    const double P_comp = m_flow * Cp * (T_out_actual - T_in);

    // Turbine / motor power available
    double P_turbine = 0.0;
    if (spec.electric_compressor) {
        // Electric motor limited by battery & power rating
        const double batt_frac = air.compressor_charge;
        P_turbine = spec.compressor_power_w * batt_frac;
        const double charging = engine_running ? std::max(spec.compressor_charge_w, 0.0) : 0.0;
        const double battery_wh = std::max(spec.compressor_battery_wh, 0.1);
        air.compressor_charge =
            clampd(air.compressor_charge + (charging - P_turbine) * dt / (battery_wh * 3600.0), 0.0, 1.0);
    } else {
        P_turbine = exhaust_turbine_power(air, spec, m_flow, target_pr, comp_eff);
    }

    // Shaft acceleration
    const double P_net = P_turbine - P_comp;
    // Motor torque model: constant torque up to base speed, then constant power
    if (spec.compressor_inertia_kgm2 > 0.0) {
        if (air.compressor_speed_rpm > 0.0) {
            // Power = torque * omega, so torque = P / omega
            const double omega = air.compressor_speed_rpm * kTau / 60.0;
            const double torque = P_net / std::max(omega, 1.0);
            const double accel = torque / spec.compressor_inertia_kgm2;
            air.compressor_speed_rpm += accel * dt * 60.0 / kTau;
        } else if (P_net > 0.0) {
            // At zero speed: use stall torque = rated_power / base_omega
            const double base_omega = BASE_SPEED_RPM * kTau / 60.0;
            double stall_torque = spec.compressor_power_w / base_omega;
            if (!spec.electric_compressor) {
                // a turbo has no motor: its own spare exhaust power starts it from rest
                stall_torque = P_net / START_OMEGA;
            }
            const double accel = stall_torque / spec.compressor_inertia_kgm2;
            air.compressor_speed_rpm += accel * dt * 60.0 / kTau;
        }
    }
    air.compressor_speed_rpm = std::max(0.0, air.compressor_speed_rpm);

    // Apply throttle modulation to PR (throttle downstream of compressor)
    air.compressor_pr = 1.0 + (target_pr - 1.0) * throttle;
    air.compressor_eff = comp_eff;

    // Surge/choke detection
    if (map.is_surge(corr_flow, target_pr)) {
        air.surge_count += 1;
        air.compressor_pr *= 0.95; // pressure collapse
    }
    if (map.is_choke(corr_flow, target_pr)) {
        air.choke_count += 1;
        // Flow limited, PR naturally limited by choke
    }
}

} // namespace turbo

} // namespace engine_sim
