#ifndef TURBO_MODEL_H
#define TURBO_MODEL_H

// Port of scripts/intake/turbo.gd (Turbo.update_map). Works on the IntakeModel state, like the GDScript did.

#include "intake_model.h"

namespace engine_sim {

namespace turbo {
constexpr double FLOW_AVG_TIME = 0.03;  // s
constexpr double START_OMEGA = 100.0;   // rad/s
constexpr double CP_AIR = 1005.0;       // J/(kg K)
constexpr double BASE_SPEED_RPM = 50000.0;

constexpr double R_AIR = 287.0;         // J/(kg K)
constexpr int GEOMETRY_ITERATIONS = 8;  // matches Turbo.GEOMETRY_ITERATIONS

struct GeometryResult {
    double pr = 1.0;
    double work = 0.0; // J/kg
    double flow = 0.0; // kg/s passed, all turbos
    bool choked = false;
};

// Compressor from geometry; port of Turbo.compressor_geometry. Needs spec.has_geometry().
GeometryResult compressor_geometry(double omega, double m_total, const IntakeSpec &spec, double T01, double p01);

// Port of Turbo.update_geometry.
void update_geometry(IntakeModel &air, double dt, const IntakeSpec &spec, double m_dot_engine);

// Advances the compressor map model in air by dt seconds, given the engine's air draw m_dot_engine (kg/s).
void update_map(IntakeModel &air, double dt, const IntakeSpec &spec, double m_dot_engine, double throttle,
                bool engine_running);
} // namespace turbo

} // namespace engine_sim

#endif // TURBO_MODEL_H
