#ifndef CARBURETTOR_NATIVE_H
#define CARBURETTOR_NATIVE_H

#include "carburettor_model.h"

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>

// Godot wrapper over engine_sim::CarburettorModel (mirror of scripts/fuel/carburettor.gd).
namespace godot {

class CarburettorNative : public RefCounted {
	GDCLASS(CarburettorNative, RefCounted)

	engine_sim::CarburettorModel model;

protected:
	static void _bind_methods();

public:
	void configure(double area_m2, double afr, double rho_fuel, double float_level, double pump_volume_m3, const PackedFloat64Array &needle);
	void reset() { model.reset(); }
	double needle_lambda(double slide) const { return model.needle_lambda(slide); }
	double step(double dt, double throttle, double plate_flow, double bypass_flow, double bypass_area, double manifold_pa, double supply_pa, double air_temp_k);
	double get_film_kg() const { return model.film_kg; }
	double get_pump_kg() const { return model.pump_kg; }
	double get_main_kg_s() const { return model.main_kg_s; }
	double get_pilot_kg_s() const { return model.pilot_kg_s; }
	double get_pump_kg_s() const { return model.pump_kg_s; }
	double get_to_cylinder_kg_s() const { return model.to_cylinder_kg_s; }
};

} // namespace godot

#endif // CARBURETTOR_NATIVE_H
