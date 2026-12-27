#ifndef EXHAUST_GAS_H
#define EXHAUST_GAS_H

// C++ port of scripts/exhaust/exhaust_gas.gd (1D unsteady exhaust gas, HLLE Euler solver).
// Plain C++ with no godot-cpp dependency; the lead registers the class and provides the layout.

#include <cstdint>
#include <vector>

namespace engine_sim {

// Mirrors ExhaustLayout's Vector3 points. Scene units: layout.scene_per_m scene units per metre.
struct ExhaustPoint {
    float x = 0.0f;
    float y = 0.0f;
    float z = 0.0f;
};

// Mirrors ExhaustLayout.Pipe. Requires radii.size() == pts.size().
struct ExhaustPipe {
    std::vector<ExhaustPoint> pts;
    std::vector<float> radii;        // scene units, one per point
    int cyl = -1;                    // primary pipes only: the cylinder feeding it
    std::vector<int> feeders;        // pipes that join at this pipe's upstream end
    float channel_m = 0.0f;          // hydraulic diameter of a catalyst's channels, m; 0 for an open tube

    float pack_m = 0.0f;             // radius of the case round a perforated core packed with glass fibre, m; 0 for a plain tube

    std::vector<float> bend_k;       // dynamic heads lost turning at each point (ExhaustLayout.Pipe.bend_k); empty for none

    double length_m(double scene_per_m) const;
    double area_m2(double scene_per_m) const;
};

// Mirrors ExhaustLayout: pipes listed upstream first, the last one is the tailpipe.
struct ExhaustLayoutData {
    double scene_per_m = 10.0;       // ExhaustLayout.M (Units.M_TO_SCENE)
    std::vector<ExhaustPipe> pipes;
};

class ExhaustGas {
public:
    static constexpr double GAMMA = 1.3;
    static constexpr double R = 287.0;
    static constexpr double P0 = 101325.0;
    static constexpr double T0 = 300.0;
    static constexpr double CELL_M = 0.02;
    static constexpr int GHOSTS = 2; // spare cells at each end of a pipe, so every cell sees two neighbours on both sides
    static constexpr double AUDIO_RATE = 44100.0;
    // Fibre glass at 100 kg/m3 and a core with 25.7 % of 2.49 mm holes: Lee, dissertation, Ohio State University (2005), tables 5.1 and 6.1.
    static constexpr double PACK_RESISTIVITY = 4896.0; // Pa s/m2 at 20 C
    static constexpr double PACK_POROSITY = 0.962;
    static constexpr double CORE_OPEN = 0.257;
    static constexpr double CORE_HOLE_M = 0.00249;
    static constexpr double CORE_WALL_M = 0.0009;
    // Conductivity of glass fibre wrap, W/(m K): 0.057 at 150 C and 0.081 at 250 C (GLT Radial Wrap data sheet); ORNL/TM-2003/98 finds over 0.100 at 400 C.
    static constexpr double PACK_K = 0.057;
    static constexpr double PACK_K_AT = 423.15;
    static constexpr double PACK_K_PER_K = 2.4e-4;
    static constexpr int RINGS = 3;
    static constexpr double CFL = 0.9;
    static constexpr double END_CORRECTION = 0.6133; // radii, unflanged open pipe
    static constexpr double CHANNEL_OPEN = 0.9; // open share of the honeycomb's face
    static constexpr double FRICTION_F = 0.045; // Backpressure.FRICTION_F, rough exhaust tube
    // Unlit fresh charge (see exhaust_gas.gd): carried as a scalar with the gas and burnt as a turbulent deflagration.
    static constexpr double FLAMMABLE_CHARGE_FRACTION = 0.5; // limiting oxygen concentration (NFPA 69), about 11 vol percent
    static constexpr double IGNITION_K = 900.0;               // K, estimate
    // Pipe wall, mirrors ExhaustGas (exhaust_gas.gd): Dittus-Boelter inside, natural convection and radiation outside.
    static constexpr double WALL_THICKNESS_M = 0.0012;
    static constexpr double WALL_DENSITY = 7900.0;
    static constexpr double WALL_CP = 500.0;
    static constexpr double WALL_EMISSIVITY = 0.8;
    static constexpr double OUTER_H = 10.0;
    static constexpr double STEFAN_BOLTZMANN = 5.670374e-8;
    static constexpr double PRANDTL = 0.7;
    static constexpr double PRANDTL_POW = 0.8985;
    static constexpr double DEFAULT_FLAME_SPEED = 30.0;      // m/s, estimate
    double flame_speed = DEFAULT_FLAME_SPEED;                // settable, for the sensitivity of the bang to the estimate

    // Tail samples for the sound. The gas step always runs; the valves breathe that pressure.
    bool record_audio = true;

    void build(const ExhaustLayoutData &layout);
    double port_pressure(int cylinder_index) const;
    double port_temperature(int cylinder_index) const;
    double port_incident(int cylinder_index) const;
    double port_impedance(int cylinder_index) const;
    // mdot > 0 is gas leaving the cylinder into the pipe. power is the enthalpy flux, watts, same sign.
    void apply_valve(int cylinder_index, double mdot, double power);
    void add_energy(int cylinder_index, double joules);
    // Marks charge_kg of unlit fresh charge in the port cell; each kg releases q_per_kg joules burning.
    void mark_unlit(int cylinder_index, double charge_kg, double q_per_kg);
    double unlit_kg() const;
    double max_wall_temperature() const;
    void set_wall_temperature(double kelvin);
    double vented_kg = 0.0; // unlit charge that left through the open end unburnt, kg
    double burned_j = 0.0; // heat released by deflagration since build, J
    double station_pressure(int pipe_index) const;
    double tail_volume_flow() const;
    std::vector<float> take_flow();
    void advance(double dt);

    static double ambient_sound_speed();
    static double ambient_air_speed();

private:
    int _n = 0;
    int _npipes = 0;
    double _scene_per_m = 10.0;
    // One entry per cell, pipes in a row with GHOSTS spare cells at both ends of each. Face i lies between cells i and i + 1.
    std::vector<float> _rho, _ru, _re;
    std::vector<float> _rf, _rq; // unlit charge density (kg/m3) and its heat of combustion (J/m3)
    bool _unlit = false;         // any unlit charge in the pipes
    std::vector<double> _tw;     // wall temperature, K
    std::vector<float> _wall_c, _wall_j; // wall heat capacity per cell (J/K), and the heat it has taken since _tw was last moved (J)
    double _engine_dt = 0.0;     // the engine's last step, s
    double _wall_t = 0.0;        // s since then
    std::vector<float> _area, _dx, _channel;
    std::vector<int> _pipe0, _pipe_n, _parent, _cyl_pipe;
    std::vector<std::vector<int>> _feeders;
    std::vector<float> _mdot, _power, _mdot_was, _power_was;
    std::vector<float> _heat, _heat_u, _wall_k; // between wall and gas, W/(m3 K): the still part and that per m/s; and the wall's temperature
    std::vector<float> _flow;

    std::vector<float> _r, _u, _p, _c;       // density, velocity, pressure and speed of sound at the start of the step
    std::vector<float> _edge[3], _bend[3];   // of density, velocity and pressure: the value at each face, and the second difference
    std::vector<float> _lr, _lu, _lp, _rr, _rv, _rp; // the gas that reaches each cell's left and right face, averaged over the step
    std::vector<float> _fm, _fu, _fe, _fs, _fq; // mass, momentum, energy and unlit charge through each face, per second
    std::vector<float> _open;                // area of the faces inside a pipe, m2; 0 at pipe ends, whose flow the boundaries set
    std::vector<float> _inv_v, _inv_dx, _cone; // 1 / cell volume (0 in a spare cell), 1 / length, and area gain / volume
    std::vector<float> _skin, _turn;         // the parts of _rough: wall friction, and bends at high Reynolds number
    std::vector<float> _rough, _laminar;     // drag per m/s in a tube; drag times density in a catalyst channel
    std::vector<double> _face_a;             // area of each cell's right face, m2 (the pipe's own end area at its last cell)
    std::vector<double> _mouth_a;            // area of each pipe's upstream end, m2
    std::vector<float> _wide_down, _wide_up; // separation loss at each cell's right face, in speed heads of the arriving gas: flow towards the outlet, and back
    std::vector<int> _steep;                 // faces where the bore changes
    std::vector<double> _joint_shift;        // how far the losses at each pipe's mouth moved its joint pressure from the loss-free answer, Pa
    // Glass fibre between a perforated core and its case: rings of gas round each core cell, small pressure changes only.
    struct Packing {
        int first = 0, cells = 0;
        double dx = 0.0, core_r = 0.0, ring = 0.0; // m
        double temp[RINGS] = { T0, T0, T0 };     // K, in the middle of each ring
        std::vector<double> p, in, along; // pressure above the outside air, and flow speed inward from the next ring out and towards the outlet
    };
    std::vector<Packing> _packs;
    std::vector<double> _rad_q;              // per pipe: the part of an open end's flow that carries the air mass outside it, m3/s
    double _tail_q = 0.0;                    // volume flow through the open end, m3/s, as the last gas step ended
    double _audio_left = 0.0;   // time from the end of the last step to the next sample
    double _q_prev = 0.0;       // tail volume flow at the end of the last step

    int _port_cell(int cylinder_index) const;
    double _area_at(const ExhaustPipe &pipe, double dist_m) const;
    void _build_faces(const ExhaustLayoutData &layout);
    double _primitives();
    void _faces(double dt);
    void _junction(int parent);
    void _step(double dt, double ramp);
    void _clamp_cell(int cell);
    void _burn(double dt);
    void _packing(double dt);
    double _through_packing(const Packing &pack, double tw, double *case_k = nullptr) const;
    void _wall_heat(double dt);
    double _pressure(int cell) const;
    double _velocity(int cell) const;
};

} // namespace engine_sim

#endif // EXHAUST_GAS_H
