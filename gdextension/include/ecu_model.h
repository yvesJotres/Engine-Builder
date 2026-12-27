#ifndef ECU_MODEL_H
#define ECU_MODEL_H

#include <array>
#include <string>
#include <vector>

// Native copy of scripts/ecu/ecu.gd (the idle PI loops, overrun fuel cut, launch control, quickshifter cut and blip,
// power mode and speed limiter). Plain C++, no Godot types; EcuNative wraps it. Same constants and state as ecu.gd.
namespace engine_physics {

// The EngineSpec fields ecu.gd reads.
struct EcuSpec {
	bool quickshifter = false;
	double quickshifter_cut_time = 0.05;
	std::vector<std::vector<std::array<double, 2>>> quickshifter_cut_profile; // per gear: [rpm, cut_ms] points
	double quickshifter_blip_time = 0.08;
	double quickshifter_blip_throttle = 0.3;
	bool quickshifter_flat_shift = false;
	double flat_shift_throttle = 0.15;
	bool launch_control = false;
	double launch_rpm = 8000.0;
	double launch_throttle = 0.95;
	double launch_speed_kmh = 30.0;
	double launch_cut_rpm = 0.0;
	double launch_resume_rpm = 0.0;
	double launch_cut_time = 0.0;
	double redline_rpm = 10600.0;
	bool speed_limit_enabled = false;
	double speed_limit_kmh = 0.0;
	bool decel_cut = true; // ECU cuts fuel and spark on overrun (closed throttle, high rpm); off keeps burning
};

class EcuModel {
public:
	static constexpr double KP = 0.02;
	static constexpr double KI = 0.02;
	static constexpr double TRIM_MIN = -16.0;
	static constexpr double TRIM_MAX = 15.0;
	static constexpr double IDLE_THROTTLE = 0.02;
	static constexpr double ACTIVE_RPM = 300.0;
	static constexpr double RELEASE_RATE = 20.0;
	static constexpr double KP_AIR = 0.8; // log units of air per unit of relative speed error, as ecu.gd
	static constexpr double KI_AIR = 0.6; // log units of air per unit of relative error per second
	static constexpr double AIR_RELEASE_RATE = 2.0;
	static constexpr double START_BOOST_FRAC = 0.5; // below this share of the idle target the start air opens, as ecu.gd
	static constexpr double START_BOOST_LOG = 1.5;
	static constexpr double AIR_BAND = 0.4; // relative error band the idle loop integrates inside
	static constexpr double LEARN_WAIT_S = 1.0; // s, ESTIMATE: outside the band this long, the loops learn again
	static constexpr double AIR_LIMIT = 5.0;
	static constexpr double OVERRUN_CUT = 2.2;
	static constexpr double OVERRUN_RESUME = 1.25;
	static constexpr double RESUME_LEAD_CYCLES = 2.0; // engine cycles between the fuel's return and its push
	static constexpr double CATCH_RPM_FRAC = 0.25; // below this fraction of the target the valve opens wide until the engine catches
	static constexpr double LAUNCH_HOLD_GAIN = 10.0; // proportional, as in ecu.gd
	static constexpr double LAUNCH_HOLD_KI = 30.0; // integral: nulls the proportional term's steady rpm offset
	static constexpr double LAUNCH_BIAS_LIMIT = 1.0;
	static constexpr double LAUNCH_LOCK = 0.98; // clutch engagement at which the launch hands the driveline back
	static constexpr double LAUNCH_CUT = 1.01; // fuel cut above this multiple of the launch target, unless launch_cut_rpm is set
	static constexpr double LAUNCH_RESUME = 0.99; // fuel returns below this multiple, unless launch_resume_rpm is set
	static constexpr double LAUNCH_LEARN_BAND = 0.06; // only learn the holding throttle near the target, as ecu.gd

	double target_rpm = 1200.0;
	double trim = 0.0;
	double manual_air = -1.0;

	void set_power_mode(const std::string &mode);
	double get_power_mode_lambda_mult() const { return power_mode_lambda_mult_; }
	double get_power_mode_timing_offset() const { return power_mode_timing_offset_; }
	bool is_quickshifter_active() const { return qs_active_; }
	bool is_quickshifter_blip_active() const { return blip_active_; }
	bool is_launch_active() const { return launch_active_; }
	double get_launch_target_rpm() const { return launch_target_rpm_; }
	bool overrun() const { return overrun_; }
	double air_factor() const;

	// spec may be null (ecu.gd's default). Returns the throttle override: -1 none, 0 cut, >0 blip.
	double update(double dt, double rpm, double throttle, bool running, const EcuSpec *spec, double speed_ms = 0.0, double clutch_pull = 0.0, int gear = 0, double clutch_engage = 0.0);
	bool trigger_quickshifter(const EcuSpec &spec);
	bool trigger_quickshifter_downshift(const EcuSpec &spec);

private:
	double get_qs_cut_time(const EcuSpec &spec, int gear) const;

	double integral_ = 0.0;
	double air_log_ = 0.0;
	double air_integral_ = 0.0;
	double rpm_mean_ = 0.0; // crank speed averaged over one engine cycle
	double rpm_rate_ = 0.0; // rpm per second of that average
	bool falling_off_cut_ = false; // the fuel is back but the speed is still falling from the overrun
	double outside_s_ = 0.0; // s the idle speed has been outside AIR_BAND, counted back down inside it
	bool overrun_ = false;
	bool qs_active_ = false;
	double qs_timer_ = 0.0;
	bool speed_limited_ = false;
	bool blip_active_ = false;
	double blip_timer_ = 0.0;
	bool launch_active_ = false;
	double launch_target_rpm_ = 0.0;
	double launch_throttle_ = 1.0;
	double launch_bias_ = 0.0;
	double launch_cut_hold_ = 0.0; // s left of the minimum launch fuel cut, as ecu.gd
	int launch_gear_ = 0;
	double power_mode_lambda_mult_ = 1.0;
	double power_mode_timing_offset_ = 0.0;
	double current_rpm_ = 0.0;
	int current_gear_ = 0;
};

} // namespace engine_physics

#endif // ECU_MODEL_H
