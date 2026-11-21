#ifndef CARBURETTOR_MODEL_H
#define CARBURETTOR_MODEL_H

// Port of scripts/fuel/carburettor.gd (jet equation, needle, idle circuit, accelerator pump, wall film). Plain C++, nothing registered.
// The same operations in the same order as the GDScript, so tests/unit/engine/carburettor_native_test.gd can hold them to 1e-9.

#include <vector>

namespace engine_sim {

struct CarburettorModel {
    static constexpr double G = 9.80665;
    static constexpr double FILM_FRACTION = 0.3; // Aquino SAE 810494 range ~0.2-0.5
    static constexpr double FILM_TAU = 0.25;     // s, Aquino range ~0.2-1
    static constexpr double PUMP_TAU = 0.3;      // s
    static constexpr double MAX_LAMBDA = 10.0;

    std::vector<double> needle{1.0, 1.0};
    double venturi_area_m2 = 0.0;
    double afr = 14.7;
    double fuel_density = 745.0;
    double float_level_m = 0.0;
    double pump_m3 = 0.0;

    double film_kg = 0.0;
    double pump_kg = 0.0;
    double throttle_prev = 0.0;
    double main_kg_s = 0.0;
    double pilot_kg_s = 0.0;
    double pump_kg_s = 0.0;
    double to_cylinder_kg_s = 0.0;
    double lambda_now = 1.0;

    void reset();
    double needle_lambda(double slide) const;
    double step(double dt, double throttle, double plate_flow, double bypass_flow, double bypass_area, double manifold_pa,
                double supply_pa, double air_temp_k);
};

} // namespace engine_sim

#endif // CARBURETTOR_MODEL_H
