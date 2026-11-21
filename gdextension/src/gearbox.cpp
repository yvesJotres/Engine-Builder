#include "gearbox.h"

#include <algorithm>

namespace engine_physics {

Gearbox::Gearbox() : gear_ratios(ratios()) {}

// Gearbox ratio for each gear, 1st to 6th, from the K45R tooth counts.
std::vector<double> Gearbox::ratios() {
    std::vector<double> out;
    for (size_t i = 0; i < GEARBOX_MAIN_TEETH.size(); ++i) {
        out.push_back(static_cast<double>(GEARBOX_COUNTER_TEETH[i]) / GEARBOX_MAIN_TEETH[i]);
    }
    return out;
}

// Gearbox ratio for the selected gear, 0 in neutral.
double Gearbox::ratio() const {
    return gear > 0 ? gear_ratios[gear - 1] : 0.0;
}

void Gearbox::shift_up() {
    const int n = static_cast<int>(gear_ratios.size());
    gear = (gear == 0) ? std::min(1, n) : std::min(gear + 1, n);
}

void Gearbox::shift_down() {
    const int n = static_cast<int>(gear_ratios.size());
    gear = (gear == 0) ? std::min(1, n) : gear - 1;
}

std::string Gearbox::label() const {
    return gear == 0 ? "N" : std::to_string(gear);
}

} // namespace engine_physics
