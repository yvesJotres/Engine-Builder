#include "carburettor_model.h"

#include "intake_model.h"

#include <algorithm>
#include <cmath>

namespace engine_sim {

namespace {
constexpr double kPi = 3.14159265358979323846;
}

void CarburettorModel::reset() {
    film_kg = 0.0;
    pump_kg = 0.0;
    throttle_prev = 0.0;
    lambda_now = 1.0;
}

double CarburettorModel::needle_lambda(double slide) const {
    const int n = static_cast<int>(needle.size());
    const double x = std::clamp(slide, 0.0, 1.0) * double(n - 1);
    const int i = std::min(static_cast<int>(x), n - 2);
    return needle[i] + (needle[i + 1] - needle[i]) * (x - double(i));
}

double CarburettorModel::step(double dt, double throttle, double plate_flow, double bypass_flow, double bypass_area,
                              double manifold_pa, double supply_pa, double air_temp_k) {
    const double s = std::clamp(throttle, 0.0, 1.0);
    const double rho_a = std::max(supply_pa, 1.0) / (intake::R_AIR * air_temp_k);
    const double rho_std = intake::P0 / (intake::R_AIR * intake::T0);
    const double rho_ratio = std::sqrt(rho_std / fuel_density);
    const double g = intake::GAMMA;
    const double choke_pr = std::pow(2.0 / (g + 1.0), g / (g - 1.0));
    const double choked_flow_per_area = intake::CD * intake::P0 / std::sqrt(intake::R_AIR * intake::T0) * std::sqrt(g * std::pow(2.0 / (g + 1.0), (g + 1.0) / (g - 1.0)));
    const double head = fuel_density * G * float_level_m;
    const double f = 1.0 - std::cos(s * kPi / 2.0);
    const double lam_slide = needle_lambda(s);
    const double lam_wot = needle_lambda(1.0);

    double dp_v = 0.0;
    if (plate_flow > 0.0 && f > 0.0) {
        const double ca = intake::CD * venturi_area_m2 * f;
        dp_v = plate_flow * plate_flow / (2.0 * rho_a * ca * ca);
    }
    const double a_main = intake::CD * venturi_area_m2 * rho_ratio / (afr * lam_wot) * f * (lam_wot / lam_slide);
    main_kg_s = a_main * std::sqrt(2.0 * fuel_density * std::max(dp_v - head, 0.0));

    const double a_pilot = bypass_area * choked_flow_per_area / (afr * needle[0] * std::sqrt(2.0 * fuel_density * intake::P0 * (1.0 - choke_pr)));
    pilot_kg_s = a_pilot * std::sqrt(2.0 * fuel_density * std::max(supply_pa - manifold_pa - head, 0.0));

    pump_kg += std::max(s - throttle_prev, 0.0) * pump_m3 * fuel_density;
    throttle_prev = s;
    const double e_pump = std::exp(-dt / PUMP_TAU);
    pump_kg_s = pump_kg * (1.0 - e_pump) / dt;
    pump_kg *= e_pump;

    const double fuel_in = main_kg_s + pilot_kg_s + pump_kg_s;
    const double e_film = std::exp(-dt / FILM_TAU);
    const double film_new = film_kg * e_film + FILM_FRACTION * fuel_in * FILM_TAU * (1.0 - e_film);
    to_cylinder_kg_s = fuel_in - (film_new - film_kg) / dt;
    film_kg = film_new;

    const double air = plate_flow + bypass_flow;
    if (to_cylinder_kg_s > 1.0e-12) {
        lambda_now = std::min(air / (afr * to_cylinder_kg_s), MAX_LAMBDA);
    } else {
        lambda_now = air < 1.0e-9 ? 1.0 : MAX_LAMBDA;
    }
    return lambda_now;
}

} // namespace engine_sim
