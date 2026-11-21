#include "carburettor_native.h"

#include <godot_cpp/core/class_db.hpp>

using namespace godot;

void CarburettorNative::configure(double area_m2, double afr, double rho_fuel, double float_level, double pump_volume_m3, const PackedFloat64Array &needle) {
	model.venturi_area_m2 = area_m2;
	model.afr = afr;
	model.fuel_density = rho_fuel;
	model.float_level_m = float_level;
	model.pump_m3 = pump_volume_m3;
	if (needle.size() >= 2) {
		model.needle.assign(needle.ptr(), needle.ptr() + needle.size());
	}
}

double CarburettorNative::step(double dt, double throttle, double plate_flow, double bypass_flow, double bypass_area, double manifold_pa, double supply_pa, double air_temp_k) {
	return model.step(dt, throttle, plate_flow, bypass_flow, bypass_area, manifold_pa, supply_pa, air_temp_k);
}

void CarburettorNative::_bind_methods() {
	ClassDB::bind_method(D_METHOD("configure", "area_m2", "afr", "rho_fuel", "float_level", "pump_volume_m3", "needle"), &CarburettorNative::configure);
	ClassDB::bind_method(D_METHOD("reset"), &CarburettorNative::reset);
	ClassDB::bind_method(D_METHOD("needle_lambda", "slide"), &CarburettorNative::needle_lambda);
	ClassDB::bind_method(D_METHOD("step", "dt", "throttle", "plate_flow", "bypass_flow", "bypass_area", "manifold_pa", "supply_pa", "air_temp_k"), &CarburettorNative::step);
	ClassDB::bind_method(D_METHOD("get_film_kg"), &CarburettorNative::get_film_kg);
	ClassDB::bind_method(D_METHOD("get_pump_kg"), &CarburettorNative::get_pump_kg);
	ClassDB::bind_method(D_METHOD("get_main_kg_s"), &CarburettorNative::get_main_kg_s);
	ClassDB::bind_method(D_METHOD("get_pilot_kg_s"), &CarburettorNative::get_pilot_kg_s);
	ClassDB::bind_method(D_METHOD("get_pump_kg_s"), &CarburettorNative::get_pump_kg_s);
	ClassDB::bind_method(D_METHOD("get_to_cylinder_kg_s"), &CarburettorNative::get_to_cylinder_kg_s);
}
