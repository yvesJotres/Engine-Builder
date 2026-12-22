#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace godot {

// The four-stroke sub-step loop of EngineSim._advance, in C++: every cylinder, the pipe solver and the intake, `sub` times.
// Cylinder states stay in their arrays for the whole run, so they are packed and unpacked once per step instead of once per call.
// Only the common path (native cylinders, pipe burns the unlit charge, no backfire log); the script loop is the reference for it
// and must give the same bits. Sound and burn bookkeeping feed nothing back, so their per-sub-step inputs are returned for the script.
class StepLoop : public RefCounted {
	GDCLASS(StepLoop, RefCounted)

protected:
	static void _bind_methods();

public:
	static Dictionary run(const Dictionary &in);
};

} // namespace godot
