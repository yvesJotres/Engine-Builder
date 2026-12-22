#include "step_loop.h"

#include "cylinder_kernel.h"
#include "exhaust_native.h"
#include "intake_native.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/vector2.hpp>

#include <algorithm>
#include <cmath>
#include <vector>

using namespace godot;

Dictionary StepLoop::run(const Dictionary &in) {
	Dictionary out;
	ExhaustNative *exhaust = Object::cast_to<ExhaustNative>(in["exhaust"]);
	IntakeNative *intake = Object::cast_to<IntakeNative>(in["intake"]);
	ERR_FAIL_NULL_V(exhaust, out);
	ERR_FAIL_NULL_V(intake, out);

	Array states = in["states"];
	const Array cfgs = in["cfgs"], icurves = in["icurves"], ecurves = in["ecurves"];
	const int n = int(states.size());
	std::vector<PackedFloat64Array> st(n), cfg(n), icurve(n), ecurve(n);
	for (int ci = 0; ci < n; ci++) {
		st[ci] = states[ci];
		cfg[ci] = cfgs[ci];
		icurve[ci] = icurves[ci];
		ecurve[ci] = ecurves[ci];
	}
	PackedFloat64Array port_gas_temp = in["port_gas_temp"];

	const int sub = in["sub"];
	const double sub_h = in["sub_h"], dphi = in["dphi"], ign = in["ign"], intake_temp = in["intake_temp"];
	const double afr = in["afr"], lhv = in["lhv"], mode_lambda = in["mode_lambda"], p0 = in["p0"], flow_step = in["flow_step"];
	const bool running = in["running"], spark_cut = in["spark_cut"], cut = in["cut"];
	const bool pipe_active = in["pipe_active"], itb = in["itb"], coupled = in["coupled"];
	const bool record_audio = in["record_audio"], use_airbox = in["use_airbox"];
	const double rpm = in["rpm"], throttle = in["throttle"], ride_speed = in["ride_speed"], bypass_area = in["bypass_area"];
	const double turbine_gauge = in["turbine_gauge"], backpressure_gauge = in["backpressure_gauge"], enthalpy_zero = in["enthalpy_zero"];
	const int throttle_count = in["throttle_count"];

	double tank_kg = in["tank_kg"], last_total_drawn = in["last_total_drawn"], carb_air = in["carb_air"];
	double unlit_kg_total = in["unlit_kg_total"], unlit_j_total = in["unlit_j_total"];
	double gas = 0.0;

	PackedFloat64Array drawn_each, plate_mass, bypass_mass, node_p, burned, audio_flow, audio_pressure;
	if (itb) {
		drawn_each.resize(n);
	}
	if (coupled) {
		plate_mass.resize(n);
		bypass_mass.resize(n);
		node_p.resize(n);
	}

	for (int j = 0; j < sub; j++) {
		double drawn = 0.0;
		if (itb) {
			drawn_each.fill(0.0);
		}
		if (coupled) {
			plate_mass.fill(0.0);
			bypass_mass.fill(0.0);
			node_p.fill(0.0);
			intake->set_bypass_area(bypass_area);
			intake->supply_update(sub_h, throttle, last_total_drawn, rpm, running, ride_speed);
			const double plate_each = intake->get_node_plate_area() / std::max(throttle_count, 1);
			for (int ci = 0; ci < n; ci++) {
				double *w = st[ci].ptrw();
				w[CylinderKernel::S_NODE_SUPPLY] = intake->get_supply_pa();
				w[CylinderKernel::S_NODE_PLATE_AREA] = plate_each;
				w[CylinderKernel::S_NODE_BYPASS_AREA] = intake->get_node_bypass_each();
			}
		}
		for (int ci = 0; ci < n; ci++) {
			double p_ex = p0, t_ex = port_gas_temp[ci], z = 0.0;
			if (pipe_active) {
				p_ex = exhaust->port_incident(ci);
				z = exhaust->port_impedance(ci);
				t_ex = exhaust->port_temperature(ci);
			}
			const double pm = itb ? intake->node_pressure(ci) : intake->get_pressure();
			{
				double *w = st[ci].ptrw();
				w[CylinderKernel::S_EXHAUST_Z] = z;
				w[CylinderKernel::S_TANK_MASS] = tank_kg;
			}
			st[ci] = CylinderKernel::advance(st[ci], cfg[ci], icurve[ci], ecurve[ci], dphi, sub_h, pm, intake_temp, ign, running, afr, lhv,
					mode_lambda, running && !spark_cut, cut, p_ex, t_ex, flow_step);
			double *w = st[ci].ptrw();
			tank_kg = w[CylinderKernel::S_TANK_MASS];
			const double mdot = w[23];
			if (mdot > 0.0) {
				port_gas_temp.set(ci, w[2]);
			}
			// the script reads the pair through a Vector2, which holds floats
			const Vector2 res(w[CylinderKernel::S_OUT_TORQUE], w[CylinderKernel::S_OUT_DRAWN]);
			gas += double(res.x) / sub;
			drawn += double(res.y);
			if (itb) {
				drawn_each.set(ci, double(res.y) / sub_h);
			}
			if (coupled) {
				plate_mass.set(ci, w[CylinderKernel::S_NODE_PLATE_MASS]);
				bypass_mass.set(ci, w[CylinderKernel::S_NODE_BYPASS_MASS]);
				node_p.set(ci, w[CylinderKernel::S_NODE_P]);
			}
			exhaust->apply_valve(ci, mdot, w[24] + mdot * enthalpy_zero);
			const double unlit_kg = w[CylinderKernel::S_UNLIT_KG], unlit_j = w[CylinderKernel::S_UNLIT_J];
			if (unlit_kg > 0.0) {
				exhaust->mark_unlit(ci, unlit_kg, unlit_j / unlit_kg);
			}
			w[15] = 0.0; // backfire_j: the pipe carries the charge and burns it
			unlit_kg_total += unlit_kg;
			unlit_j_total += unlit_j;
			w[CylinderKernel::S_UNLIT_KG] = 0.0;
			w[CylinderKernel::S_UNLIT_J] = 0.0;
		}
		exhaust->set_record_audio(record_audio);
		exhaust->advance(sub_h);
		burned.push_back(exhaust->burned_j());
		if (record_audio && !use_airbox) {
			double mdot = 0.0;
			for (int ci = 0; ci < n; ci++) {
				mdot += st[ci][7]; // runner_q
			}
			audio_flow.push_back(mdot);
			audio_pressure.push_back(intake->get_pressure());
		}
		intake->set_bypass_area(bypass_area);
		if (pipe_active) {
			double sum = 0.0;
			for (int ci = 0; ci < n; ci++) {
				sum += exhaust->port_pressure(ci);
			}
			intake->set_exhaust_pa(sum / n + turbine_gauge);
		} else {
			intake->set_exhaust_pa(p0 + backpressure_gauge + turbine_gauge);
		}
		const double drawn_rate = drawn / sub_h;
		carb_air += (drawn_rate - carb_air) * std::min(std::max(sub_h * rpm / 60.0 / 2.0, 0.0), 1.0);
		last_total_drawn = drawn_rate;
		if (coupled) {
			intake->individual_book(plate_mass, bypass_mass, drawn_each, node_p, sub_h);
		} else if (itb) {
			intake->individual_update(sub_h, throttle, drawn_each, rpm, running, ride_speed);
		} else {
			intake->manifold_update(sub_h, throttle, drawn_rate, rpm, running, ride_speed);
		}
		if (use_airbox) {
			audio_flow.push_back(intake->get_plate_inflow() + intake->get_bypass_inflow());
		}
	}

	for (int ci = 0; ci < n; ci++) {
		states[ci] = st[ci];
	}
	out["states"] = states;
	out["port_gas_temp"] = port_gas_temp;
	out["gas"] = gas;
	out["tank_kg"] = tank_kg;
	out["last_total_drawn"] = last_total_drawn;
	out["carb_air"] = carb_air;
	out["unlit_kg_total"] = unlit_kg_total;
	out["unlit_j_total"] = unlit_j_total;
	out["drawn_each"] = drawn_each;
	out["plate_mass"] = plate_mass;
	out["bypass_mass"] = bypass_mass;
	out["node_p"] = node_p;
	out["burned"] = burned;
	out["audio_flow"] = audio_flow;
	out["audio_pressure"] = audio_pressure;
	return out;
}

void StepLoop::_bind_methods() {
	ClassDB::bind_static_method("StepLoop", D_METHOD("run", "in"), &StepLoop::run);
}
