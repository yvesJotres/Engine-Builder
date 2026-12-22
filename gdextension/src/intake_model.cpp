#include "intake_model.h"
#include "turbo_model.h"

#include <algorithm>
#include <cmath>
#include <utility>

namespace engine_sim {

namespace {
constexpr double kPi = 3.14159265358979323846;

double clampd(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }

// Pressure ratio of a geared centrifugal blower: port of EngineAir.blower_pressure_ratio (see there for the physics).
double blower_pressure_ratio(const IntakeSpec &spec, double rpm) {
    const double k = (intake::GAMMA - 1.0) / intake::GAMMA;
    const double top = std::max(spec.max_boost_ratio, 1.0);
    const double speed = std::max(rpm, 0.0) * spec.supercharger_drive_ratio / spec.supercharger_rated_rpm;
    return std::min(std::pow(1.0 + (std::pow(top, k) - 1.0) * speed * speed, 1.0 / k), top);
}
} // namespace

void IntakeModel::setup(const IntakeSpec &spec, std::shared_ptr<const CompressorMap> map) {
    if (!spec.compressor_map_id.empty()) {
        compressor_map = std::move(map);
    }
    if (!spec.compressor_map_id.empty() || spec.uses_geometry()) {
        compressor_speed_rpm = 0.0;
        compressor_pr = 1.0;
        compressor_eff = 0.7;
        surge_count = 0;
        choke_count = 0;
    }
}

// The airbox supply head (t_ca171b48): boost, intercooler, ram air. Sets supply_pa, charge_temp_k and the compressor
// state; writes area_scale/volume_scale. Shared by the shared-manifold step and the coupled ITB step.
void IntakeModel::supply_head(double dt, double throttle, double drawn_kg_s, const IntakeSpec *spec, double rpm,
                              bool engine_running, double bike_speed_ms, double &area_scale, double &volume_scale) {
    // The mass leaving the manifold must equal what entered the cylinder runners.
    const double drawn_scaled = drawn_kg_s;
    double target_boost = 1.0;
    volume_scale = 1.0;
    area_scale = 1.0;

    if (spec != nullptr) {
        compressor_load = 0.0;

        if (!spec->compressor_map_id.empty()) {
            // Map-based compressor model
            turbo::update_map(*this, dt, *spec, drawn_scaled, throttle, engine_running);
            target_boost = compressor_pr;
        } else if (spec->uses_geometry()) {
            // Compressor from the preset's own geometry, on the shaft energy balance
            turbo::update_geometry(*this, dt, *spec, drawn_scaled);
            target_boost = compressor_pr;
        } else {
            // Only a motor-driven compressor has a battery. Its pressure ratio is the configured one: it needs no shaft inertia,
            // the drive holds the pressure independent of engine speed, and the battery pays for the compression work. A turbo or a
            // crank-driven blower draws nothing from a battery, so nothing here may limit it (the charge used to gate every
            // map-less engine's boost: the H2R's blower lost all of it within two seconds).
            double available = 1.0;
            if (spec->electric_compressor) {
                available = clampd(compressor_charge / 0.1, 0.0, 1.0);
                // Stopped, the motor is off. Running, it holds the configured pressure ratio until the battery runs low,
                // and then it can only hold what charge is left.
                target_boost = engine_running
                    ? 1.0 + std::max(spec->max_boost_ratio - 1.0, 0.0) * available
                    : 1.0;
            }
            compressor_load = engine_running ? clampd(throttle, 0.0, 1.0) * available : 0.0;
            if (spec->electric_compressor) {
                // at full load the drive takes its rated electrical power; at part load it takes less
                const double draw = compressor_load * std::max(spec->compressor_power_w, 0.0);
                const double charging = engine_running ? std::max(spec->compressor_charge_w, 0.0) : 0.0;
                compressor_charge = clampd(
                    compressor_charge + (charging - draw) * dt / (std::max(spec->compressor_battery_wh, 0.1) * 3600.0),
                    0.0, 1.0);
            }
        }

        if (spec->compressor_map_id.empty() && spec->geared_blower()) {
            // geared to the crank: no spool lag, and the throttle sits after it
            boost_ratio = blower_pressure_ratio(*spec, rpm);
        } else if (spec->compressor_map_id.empty() && !spec->electric_compressor && !spec->uses_geometry()) {
            // A turbo or blower without a compressor map has no spool model: it is at its configured boost whenever the engine runs
            // and the throttle is open, and follows the throttle with the configured time constant. (There was an engine-speed ramp
            // here, from 1,500 to 5,000 rpm, but it was overwritten for every engine and its two speeds were not sourced: removed.)
            const double running = engine_running ? 1.0 : 0.0;
            target_boost += std::max(spec->max_boost_ratio - 1.0, 0.0) * running * clampd(throttle, 0.0, 1.0);
            boost_ratio += (target_boost - boost_ratio) *
                           (1.0 - std::exp(-dt / std::max(spec->boost_spool_time, 0.01)));
        } else {
            boost_ratio = target_boost;
        }

        volume_scale = std::max(spec->manifold_volume_scale, 0.01);
        area_scale = std::max(spec->intake_area_scale, 0.01);
    } else {
        boost_ratio = 1.0;
    }

    // Ram-air: dynamic pressure recovery at speed. 0.5 * rho * v^2 * recovery_factor
    if (spec != nullptr && bike_speed_ms > 0.0) {
        const double dynamic_pressure = 0.5 * 1.2 * bike_speed_ms * bike_speed_ms; // rho * v^2 / 2
        ram_air_boost = 1.0 + (dynamic_pressure * intake::RAM_AIR_RECOVERY / intake::P0);
    } else {
        ram_air_boost = 1.0;
    }

    // The compressor heats the air: the outlet temperature follows from the pressure ratio and the compressor's efficiency. Without an
    // efficiency the isentropic rise is used, which is the least heating any compressor can give (a lower bound). A cooler then takes
    // its effectiveness of the way back to ambient and costs a share of the boost pressure.
    double effective_boost = boost_ratio;
    charge_temp_k = intake::T0;
    if (spec != nullptr && boost_ratio > 1.0) {
        const double eta = (spec->compressor_efficiency > 0.0 && spec->compressor_efficiency <= 1.0) ? spec->compressor_efficiency : 1.0;
        charge_temp_k = intake::T0 * (1.0 + (std::pow(boost_ratio, (intake::GAMMA - 1.0) / intake::GAMMA) - 1.0) / eta);
        if (spec->intercooler_effectiveness > 0.0) {
            charge_temp_k -= std::min(spec->intercooler_effectiveness, 1.0) * (charge_temp_k - intake::T0);
            effective_boost = 1.0 + (boost_ratio - 1.0) * (1.0 - std::min(std::max(spec->intercooler_pressure_drop, 0.0), 1.0));
        }
    }
    supply_pa = intake::P0 * effective_boost * ram_air_boost;
}

// Moves the manifold for dt seconds: throttle and bypass inflow, drawn_kg_s out to the cylinders.
void IntakeModel::manifold_update(double dt, double throttle, double drawn_kg_s, const IntakeSpec *spec, double rpm,
                                  bool engine_running, double bike_speed_ms) {
    double area_scale = 1.0, volume_scale = 1.0;
    supply_head(dt, throttle, drawn_kg_s, spec, rpm, engine_running, bike_speed_ms, area_scale, volume_scale);
    const double drawn_scaled = drawn_kg_s;
    if (!each.empty() && spec != nullptr) {
        step_throttle_bodies(dt, throttle, supply_pa, area_scale, *spec);
        each.clear();
        return;
    }
    double inlet_area = intake::THROTTLE_AREA;
    if (spec != nullptr) {
        const double r = std::max(spec->throttle_bore_mm, 1.0) * 0.0005;
        inlet_area = kPi * std::pow(r, 2.0) * std::max(spec->throttle_count, 1);
    }
    const double plate_area = inlet_area * area_scale * (1.0 - std::cos(clampd(throttle, 0.0, 1.0) * kPi / 2.0));
    plate_inflow = orifice(plate_area, supply_pa);
    bypass_inflow = orifice(bypass_area, supply_pa);
    const double inflow = plate_inflow + bypass_inflow;
    pressure = clampd(pressure + intake::R_AIR * charge_temp_k / (intake::MANIFOLD_VOLUME * volume_scale) *
                                     (inflow - drawn_scaled) * dt,
                      intake::MIN_PRESSURE, supply_pa);
}

void IntakeModel::individual_update(double dt, double throttle, const std::vector<double> &drawn_each, const IntakeSpec *spec, double rpm,
                                    bool engine_running, double bike_speed_ms) {
    double total = 0.0;
    for (double q : drawn_each) {
        total += q;
    }
    each = drawn_each;
    node_drawn = drawn_each;
    total_drawn_kg_s = total;
    manifold_update(dt, throttle, total, spec, rpm, engine_running, bike_speed_ms);
}

void IntakeModel::supply_update(double dt, double throttle, double drawn_kg_s, const IntakeSpec *spec, double rpm,
                                bool engine_running, double bike_speed_ms) {
    double area_scale = 1.0, volume_scale = 1.0;
    supply_head(dt, throttle, drawn_kg_s, spec, rpm, engine_running, bike_speed_ms, area_scale, volume_scale);
    const double r = std::max(spec->throttle_bore_mm, 1.0) * 0.0005;
    const double inlet_area = kPi * std::pow(r, 2.0) * std::max(spec->throttle_count, 1);
    node_plate_area = inlet_area * area_scale * (1.0 - std::cos(clampd(throttle, 0.0, 1.0) * kPi / 2.0));
    node_bypass_each = std::max(bypass_area, 0.0) / double(std::max(spec->cylinders, 1));
}

void IntakeModel::individual_book(const std::vector<double> &plate_masses, const std::vector<double> &bypass_masses,
                                  const std::vector<double> &drawn, const std::vector<double> &node_pressures, double dt, const IntakeSpec *spec) {
    const size_t n = size_t(std::max(spec->cylinders, 1));
    const double inv_dt = dt > 1e-9 ? 1.0 / dt : 0.0;
    double plate_kg = 0.0, bypass_kg = 0.0, sum = 0.0;
    for (size_t ci = 0; ci < n; ci++) {
        plate_kg += ci < plate_masses.size() ? plate_masses[ci] : 0.0;
        bypass_kg += ci < bypass_masses.size() ? bypass_masses[ci] : 0.0;
        sum += ci < drawn.size() ? drawn[ci] : 0.0;
    }
    plate_inflow = plate_kg * inv_dt; // kg/s: the kernel accumulators are kg over the step
    bypass_inflow = bypass_kg * inv_dt;
    total_drawn_kg_s = sum; // drawn is already kg/s
    node_drawn = drawn; // per-cylinder draw, for the conservation gate instrument (t_ca171b48)
    node_pressure = node_pressures; // the node now lives in the kernel; publish it for diagnostics
    if (!node_pressures.empty()) {
        double pmean = 0.0;
        for (double p : node_pressures) {
            pmean += p;
        }
        pressure = pmean / double(node_pressures.size()); // mean body pressure: the ECU MAP, fuel and sound read this
    }
}

namespace {
constexpr double FLOW_PROBE_PA = 50.0; // Pa, the step of the finite difference that linearises the orifice flow
}

void IntakeModel::step_throttle_bodies(double dt, double throttle, double supply, double area_scale, const IntakeSpec &spec) {
    const size_t n = each.size();
    const double bore_r = std::max(spec.throttle_bore_mm, 1.0) * 0.0005;
    const double body_area = kPi * bore_r * bore_r;
    const double plate_area = body_area * area_scale * (1.0 - std::cos(clampd(throttle, 0.0, 1.0) * kPi / 2.0));
    const double bypass_each = bypass_area / double(n);
    const double c = intake::R_AIR * charge_temp_k / (body_area * std::max(spec.throttle_body_length_mm, 1.0) * 0.001);
    if (node_pressure.size() != n) {
        node_pressure.assign(n, pressure);
    }
    double plate_sum = 0.0, bypass_sum = 0.0, mean = 0.0;
    for (size_t i = 0; i < n; i++) {
        const double p = node_pressure[i];
        const double fp0 = flow_between(plate_area, supply, p);
        const double fb0 = flow_between(bypass_each, supply, p);
        const double fp1 = flow_between(plate_area, supply, p + FLOW_PROBE_PA);
        const double fb1 = flow_between(bypass_each, supply, p + FLOW_PROBE_PA);
        const double slope = (fp1 + fb1 - fp0 - fb0) / FLOW_PROBE_PA;
        const double pn = std::max(p + dt * c * (fp0 + fb0 - each[i]) / (1.0 - dt * c * slope), intake::MIN_PRESSURE);
        const double d = pn - p;
        plate_sum += fp0 + (fp1 - fp0) / FLOW_PROBE_PA * d;
        bypass_sum += fb0 + (fb1 - fb0) / FLOW_PROBE_PA * d;
        node_pressure[i] = pn;
        mean += pn;
    }
    pressure = mean / double(n);
    plate_inflow = plate_sum;
    bypass_inflow = bypass_sum;
}

double IntakeModel::flow_between(double area, double upstream, double downstream) const {
    return downstream <= upstream ? orifice_between(area, upstream, downstream) : -orifice_between(area, downstream, upstream);
}

double IntakeModel::orifice_between(double area, double up, double down) const {
    const double pr = down / up;
    if (pr >= 1.0 || area <= 0.0) {
        return 0.0;
    }
    const double g = intake::GAMMA;
    const double k = intake::CD * area * up / std::sqrt(intake::R_AIR * charge_temp_k);
    const double critical = std::pow(2.0 / (g + 1.0), g / (g - 1.0));
    if (pr <= critical) {
        return k * std::sqrt(g * std::pow(2.0 / (g + 1.0), (g + 1.0) / (g - 1.0)));
    }
    return k * std::sqrt(2.0 * g / (g - 1.0) * (std::pow(pr, 2.0 / g) - std::pow(pr, (g + 1.0) / g)));
}

// Compressible mass flow through an orifice from atmosphere into the manifold, kg/s.
double IntakeModel::orifice(double area, double upstream_pressure) const {
    const double pr = pressure / upstream_pressure;
    if (pr >= 1.0 || area <= 0.0) {
        return 0.0;
    }
    const double g = intake::GAMMA;
    const double k = intake::CD * area * upstream_pressure / std::sqrt(intake::R_AIR * charge_temp_k);
    const double critical = std::pow(2.0 / (g + 1.0), g / (g - 1.0));
    if (pr <= critical) {
        return k * std::sqrt(g * std::pow(2.0 / (g + 1.0), (g + 1.0) / (g - 1.0)));
    }
    return k * std::sqrt(2.0 * g / (g - 1.0) * (std::pow(pr, 2.0 / g) - std::pow(pr, (g + 1.0) / g)));
}

} // namespace engine_sim
