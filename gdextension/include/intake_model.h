#ifndef INTAKE_MODEL_H
#define INTAKE_MODEL_H

// Port of scripts/intake/engine_air.gd (manifold, orifices, ram air, legacy boost spool, compressor call).
// Plain C++ structs, nothing registered. The spec is passed in as IntakeSpec, a subset of EngineSpec with the
// same field names and default values; the lead must copy the values across from the real spec.

#include "compressor_map.h"

#include <memory>
#include <string>
#include <vector>

namespace engine_sim {

namespace intake {
constexpr double P0 = 101325.0;   // atmosphere, Pa
constexpr double T0 = 300.0;      // intake air temperature, K
constexpr double R_AIR = 287.0;   // J/(kg K)
constexpr double GAMMA = 1.4;
constexpr double CD = 0.8;        // discharge coefficient for plate and bypass orifices
constexpr double THROTTLE_AREA = 3.14159265358979323846 * 0.015 * 0.015;   // from a 30 mm bore
constexpr double BYPASS_AREA = 3.14159265358979323846 * 0.00087 * 0.00087; // idle bypass radius 0.87 mm
constexpr double MANIFOLD_VOLUME = 5e-4; // m^3, manifold plus airbox
constexpr double MIN_PRESSURE = 5000.0;  // Pa, floor so the vacuum stays finite
constexpr double RAM_AIR_RECOVERY = 0.15;
} // namespace intake

struct IntakeSpec {
    bool electric_compressor = false;
    bool mechanical_blower = false; // crank-driven: the geometry compressor does not model it yet
    std::string compressor_map_id; // empty = no map
    double max_boost_ratio = 1.0;
    double compressor_battery_wh = 40.0;
    double compressor_power_w = 2000.0;
    double compressor_charge_w = 1000.0;
    double boost_spool_time = 0.6;
    double supercharger_drive_ratio = 1.0; // impeller turns per crank turn
    double supercharger_rated_rpm = 0.0;   // impeller rpm at which the blower makes max_boost_ratio; 0 = not given
    double compressor_inertia_kgm2 = 0.00005;
    std::string wastegate_type = "internal"; // internal, external, none
    double wastegate_pressure_ratio = 0.0;
    double turbine_efficiency = 0.70;
    double intake_area_scale = 1.0;
    double throttle_bore_mm = 30.0;
    int throttle_count = 1;
    bool individual_throttles = false;  // one throttle body per cylinder (see EngineSpec.individual_throttles)
    double throttle_body_length_mm = 40.0;
    int cylinders = 1;
    double manifold_volume_scale = 1.0;
    // Compressor geometry (EngineSpec.compressor_*): 0 (backsweep -1) = not given; used only when all are given.
    double compressor_exducer_mm = 0.0;
    double compressor_exit_blade_height_mm = 0.0;
    double compressor_backsweep_deg = -1.0;
    double compressor_slip_factor = 0.0;
    double compressor_efficiency = 0.0;
    double compressor_inducer_area_mm2 = 0.0;
    int compressor_count = 0;
    // Charge cooler (0 = none): outlet = inlet - effectiveness x (inlet - ambient); pressure_drop is the share of the boost pressure rise it loses.
    double intercooler_effectiveness = 0.0;
    double intercooler_pressure_drop = 0.0;

    bool geared_blower() const { return mechanical_blower && !electric_compressor && supercharger_rated_rpm > 0.0; }
    int geometry_count() const {
        return (compressor_exducer_mm > 0.0) + (compressor_exit_blade_height_mm > 0.0) + (compressor_backsweep_deg >= 0.0) +
               (compressor_slip_factor > 0.0) + (compressor_efficiency > 0.0) + (compressor_inducer_area_mm2 > 0.0) +
               (compressor_count > 0);
    }
    bool has_geometry() const {
        return geometry_count() == 7 && compressor_backsweep_deg < 90.0 && compressor_slip_factor <= 1.0 &&
               compressor_efficiency <= 1.0;
    }
    // The geometry compressor runs only when no map and no electric drive take the job.
    bool uses_geometry() const { return !electric_compressor && !mechanical_blower && compressor_map_id.empty() && has_geometry(); }
};

struct IntakeModel {
    double pressure = intake::P0;           // manifold pressure, Pa
    double bypass_area = intake::BYPASS_AREA; // m^2, the simulator scales it with displacement
    bool limiter_cut = false;
    double boost_ratio = 1.0;
    double compressor_charge = 1.0;
    double compressor_load = 0.0;
    double ram_air_boost = 1.0;
    double plate_inflow = 0.0;              // kg/s through the throttle in the last manifold_update (the carburettor's venturi air)
    double bypass_inflow = 0.0;             // kg/s through the idle bypass in the last manifold_update
    double supply_pa = intake::P0;          // pressure in front of the throttle in the last manifold_update, Pa
    double charge_temp_k = intake::T0;      // air temperature at the manifold inlet: compressor outlet, after the cooler, K
    double exhaust_pa = intake::P0;         // exhaust pressure at the turbine inlet, Pa; set by the sim each step

    // Compressor state, written by turbo::update_map
    std::shared_ptr<const CompressorMap> compressor_map; // null when no map
    double compressor_speed_rpm = 0.0;
    double compressor_pr = 1.0;
    double compressor_eff = 0.7;
    int surge_count = 0;
    int choke_count = 0;
    double flow_avg = 0.0; // engine air flow averaged over turbo::FLOW_AVG_TIME, kg/s

    // Loads the map (if any) and resets the compressor state, like EngineAir.setup.
    void setup(const IntakeSpec &spec, std::shared_ptr<const CompressorMap> map);

    // Moves the manifold for dt seconds. spec may be null (plain atmospheric manifold).
    void manifold_update(double dt, double throttle, double drawn_kg_s, const IntakeSpec *spec = nullptr,
                         double rpm = 0.0, bool engine_running = true, double bike_speed_ms = 0.0);

    // Compressible mass flow through an orifice from atmosphere into the manifold, kg/s.
    double orifice(double area, double upstream_pressure = intake::P0) const;
    // One step with a throttle body per cylinder: drawn_each is the air each cylinder took from its own body, kg/s. Port of EngineAir.individual_update.
    // The boost, the cooler and the ram air are worked out as in manifold_update; each body is then a small volume between its butterfly and its runner,
    // solved implicitly. `pressure` becomes the mean of the bodies.
    void individual_update(double dt, double throttle, const std::vector<double> &drawn_each, const IntakeSpec *spec, double rpm = 0.0,
                           bool engine_running = true, double bike_speed_ms = 0.0);
    // The airbox supply head shared by the manifold and coupled ITB steps (t_ca171b48).
    void supply_head(double dt, double throttle, double drawn_kg_s, const IntakeSpec *spec, double rpm,
                     bool engine_running, double bike_speed_ms, double &area_scale, double &volume_scale);
    // Coupled ITB path (t_ca171b48): supply side before the cylinders, mass booking after. The node lives in the kernel.
    void supply_update(double dt, double throttle, double drawn_kg_s, const IntakeSpec *spec, double rpm = 0.0,
                       bool engine_running = true, double bike_speed_ms = 0.0);
    void individual_book(const std::vector<double> &plate_masses, const std::vector<double> &bypass_masses,
                         const std::vector<double> &drawn, const std::vector<double> &node_pressures, double dt, const IntakeSpec *spec);
    std::vector<double> node_pressure;     // the pressure after each cylinder's butterfly, Pa (empty for a shared manifold)
    std::vector<double> node_drawn; // kg/s, the draw the last individual_update booked against each body (diagnostic; the conservation gate reads it)
    double node_plate_area = 0.0; // m^2, plate opening area published by supply_update for the coupled ITB path (t_ca171b48)
    double node_bypass_each = 0.0; // m^2, one body's share of the idle bypass, published by supply_update (coupled ITB path)
    double total_drawn_kg_s = 0.0; // kg/s, total runner draw booked in the last individual_update / individual_book
    std::vector<double> each;              // the air each cylinder drew in the last step, set by individual_update for manifold_update to use
    double flow_between(double area, double upstream, double downstream) const; // signed: negative when the downstream pressure is the higher
    double orifice_between(double area, double up, double down) const;
    void step_throttle_bodies(double dt, double throttle, double supply, double area_scale, const IntakeSpec &spec);
};

} // namespace engine_sim

#endif // INTAKE_MODEL_H
