class_name EngineSpec
extends Resource

@export var cylinders := 1
# A car's engine stands upright: when nothing has set the cylinder lean, making the spec a car sets it to 0 (the 20 degree default is a
# motorcycle convention). An explicit slant_deg, set before or after the vehicle type, is kept.
@export var vehicle_type := "motorcycle":
	set(value):
		vehicle_type = value
		if value == "car" and not _slant_given:
			slant_deg = 0.0
			_slant_given = false
@export var transmission_type := "manual"
@export var stroke_type := "four_stroke" # "four_stroke" | "two_stroke"
@export var final_drive_style := "chain" # visual option: chain or belt
@export var swingarm_style := "double_sided"
@export var frame_style := "standard" # model only: "standard" or a key of TYPES in scripts/model/bike/frames.gd
@export var frame_color := "" # model only: html colour, empty for the frame type's own
@export var seat_style := "bike_seat" # model only: "bike_seat" is the bike's own, the rest start with a Seat.STYLES name
@export var rear_suspension := "link" # model only: "link", "frame_rocker", "horizontal_back_link" or "twin_shock"
@export var fork_model := "standard_fork"
# Front fork, model only; 0 where the bike's figure is not known. Sources: docs/front_suspension_references.md
@export var fork_tube_mm := 0.0 # stanchion diameter
@export var fork_travel_mm := 0.0
@export var rake_deg := 0.0 # from vertical
@export var trail_mm := 0.0
# Fitment, model only: moves and turns parts away from where the builder puts them. 0 everywhere leaves a bike as built.
# Gearbox shafts measured from the crank, model only: back and up. 0 leaves them side by side behind the crank, at its height.
@export var mainshaft_back_mm := 0.0
@export var mainshaft_rise_mm := 0.0
@export var output_shaft_back_mm := 0.0
@export var output_shaft_rise_mm := 0.0
@export var engine_rise_mm := 0.0 # the whole engine and gearbox, up
@export var pivot_rise_mm := 0.0 # the swingarm pivot, up from its place on the gearbox
@export var pivot_back_mm := 0.0 # and back
@export var exhaust_header_model := "bike"
@export var exhaust_system_id := ""
@export var exhaust_catalyst_model := "auto" # Auto preserves legacy R1M builds.
@export var r1_exhaust := false # the YZF-R1/R1M's own system: ExhaustR1M
@export var r6_exhaust := false # the YZF-R6's own side silencer and heat shield: ExhaustR6
@export var header_drop_back_mm := 0.0 # an inline engine's headers, back towards the block on their way down
@export var tank_back_mm := 0.0 # the tank, back from its place over the engine
@export var frame_leg_tilt_deg := 0.0 # an outboard frame leg about the pivot; positive leans its top back
@export var front_brake_model := "twin_330"
@export var front_master_model := "generic" # visual option: generic or cbr250rr_axial
@export var rear_brake_model := "standard_220"
@export var wheel_model := "five_spoke"
@export var tyre_model := "sport_v" # the tread drawn on both tyres
@export var final_drive_chain_links := 102 # Visual chain length in links.
@export var final_drive_chain_size := 520 # 428, 520, 525 or 530
@export var front_sprocket_teeth := 0 # 0: estimated from final_drive; else used with rear_sprocket_teeth
@export var block_model := "separate_jackets"
@export var cylinder_pitch_factor := CYLINDER_PITCH_FACTOR
@export var crank_ends_mm := SHAFT_LENGTH * 1000.0 # drawn crank beyond the outer cylinder centres, both ends together
@export var cam_drive_side := "left" # the end of the engine that carries the cam chain
@export var casting_profile := "standard"
@export var rod_model := "auto" # visual option: auto | split_shell | pressed_roller
@export var throttle_link_model := "pull_cable"
@export var clutch_link_model := "clutch_cable"
@export var clutch_release_model := "cover_pull" # drawing only: how the cable moves the pressure plate, see clutch_release.gd; "automatic" has no hand lever
@export var clutch_spring_count := 6 # drawing only
@export var clutch_bearing_mm: Array = [] # drawing only: basket needle bearing bore, outside diameter, width; empty: not sourced
@export var clutch_washer_mm: Array = [] # drawing only: thrust washer in front of the hub, bore, outside diameter, thickness
@export var chain_side := "left" # visual option: RIDER's side the chain, the swingarm and (single-sided) the rear brake sit on. "left" is world +X (the bike faces +Z) and is what the model has always drawn; "right" mirrors the plane. The engine's own crank stubs do not move.
@export var cam_drive_style := "chain" # visual option for four-stroke engines
@export var desmo_play_mm := 0.0 # sound only: total play between a desmo valve's two rockers; 0 means spring valves
@export var cam_layout := "dohc" # visual/mechanical option for four-stroke engines: dohc | sohc | ohv (pushrods). Valve timing and lift are unchanged.
@export var induction := "injection" # how the fuel gets in: "injection" (a nozzle per cylinder) | "carburettor" (a bell with a float bowl, two-strokes)
@export var wheelbase_mm := 1310.0
# Car layout, for the drawing only (the sim does not read these): where the engine sits, which wheels it drives, and what the
# gearbox housing looks like. Each car preset gives its sources in its notes; a value with no source there is an assumption.
@export var engine_position := "front" # "front" | "mid" | "rear": longitudinal, with the flywheel end toward the rear of the car
@export var drive_wheels := "rwd" # "rwd" | "awd" | "fwd"
# Differential and wheel loads (DrivenAxle). The tyre-limited driveline runs only for a rear-wheel-drive car that gives BOTH load figures;
# otherwise the old rigid driveline runs. There are no defaults for them: the bike's weight share and centre-of-gravity height are not a car's.
@export var differential_type := "open" # "open" | "locked"; limited-slip needs the maker's preload and bias and is not modelled
@export var rear_load_share := 0.0 # share of the car's weight on the rear axle at rest, 0 = not given
@export var cg_height_m := 0.0 # centre-of-gravity height for longitudinal load transfer, 0 = not given
@export var gearbox_housing := "automatic" # "automatic" | "dual_clutch" | "manual" | "sequential": the shape of the closed case
@export var engine_offset_mm := 800.0 # from the nearest axle (front for a front engine, rear otherwise) to the engine's centre
@export var rider_kg := 75.0
@export var vehicle_mass_includes_rider := true # legacy presets used combined mass; explicit curb-mass presets set false
@export var wheel_radius_m := 0.0
@export var vehicle_length_mm := 0.0
@export var vehicle_width_mm := 0.0
@export var vehicle_height_mm := 0.0
@export var front_track_mm := 0.0
@export var rear_track_mm := 0.0
@export var front_wheel_radius_m := 0.0
@export var front_tire_width_mm := 0.0
@export var rear_tire_width_mm := 0.0
@export var front_tire_aspect := 0.80
@export var rear_tire_aspect := 0.70
@export var front_rim_in := 17.0
@export var rear_rim_in := 17.0
@export var fuel_capacity_l := 12.0
@export var drag_area_m2 := 0.4
@export var max_boost_ratio := 1.0
@export var electric_compressor := false # estimated electric compressor, controlled independently of engine speed
@export var mechanical_blower := false # engine-driven supercharger: adds a speed-locked whine to the sound
@export var v3r_style := false # V3R-inspired appearance, not a measured replica
@export var compressor_battery_wh := 40.0 # estimated usable electrical energy
@export var compressor_power_w := 2000.0 # estimated power at full boost
@export var compressor_charge_w := 1000.0 # estimated charging power
@export var boost_spool_time := 0.6
@export var compressor_map_id: String = "" # e.g. "garrett_gtx3076r"
@export var compressor_inertia_kgm2: float = 0.00005 # kg·m², compressor+turbine shaft
@export var turbine_a_r: float = 0.63 # turbine housing A/R, for non-electric
@export var wastegate_type: String = "internal" # internal, external, none
@export var wastegate_pressure_ratio: float = 0.0 # PR at which wastegate opens (0 = spring pressure)
@export var turbine_efficiency: float = 0.70 # adiabatic efficiency
# Compressor geometry (docs/engine_physics/15_turbo_compressor_research.md, section 6). Used only when ALL of them are given and
# the engine has no compressor map and no electric compressor; a preset that gives none keeps its old boost model. There are no
# defaults on purpose: 0 (backsweep -1) means "not given". Each value is per turbo, from the turbo's own datasheet or measurement.
@export var compressor_exducer_mm: float = 0.0 # impeller exit (tip) diameter D2
@export var compressor_exit_blade_height_mm: float = 0.0 # impeller exit blade height b2
@export var compressor_backsweep_deg: float = -1.0 # exit blade angle from radial: 0 = radial blades, -1 = not given
@export var compressor_slip_factor: float = 0.0 # sigma = actual exit whirl / ideal exit whirl
@export var compressor_efficiency: float = 0.0 # isentropic (total-to-total) efficiency
@export var compressor_inducer_area_mm2: float = 0.0 # inlet throat flow area, sets the choke flow
@export var compressor_count: int = 0 # turbos sharing the engine's air flow
# Charge cooler between the compressor and the throttle: 0 = none. effectiveness = (T_in - T_out) / (T_in - T_ambient); pressure_drop = share of the
# boost pressure rise the cooler loses (a simplification: the real drop grows with the flow squared). Both are per-car data or labelled estimates.
@export var intercooler_effectiveness := 0.0
@export var intercooler_pressure_drop := 0.0
# Visual only: where the intercooler is drawn. Empty keeps the generic position above the engine. Keys are
# position_mm [x, y, z] and size_mm [length, height, depth] in engine-local millimetres (origin at the crank), rotation_deg
# [x, y, z] in the Node3D convention, and optional inlet_route_mm / outlet_route_mm lists of engine-local waypoints.
# A route is used only when the engine has one drawn turbo (inlet) or one intake plenum (outlet); otherwise the generic pipe runs.
@export var intercooler_placement: Dictionary = {}
@export var intake_area_scale := 1.0
@export var throttle_bore_mm := 30.0 # fallback estimate; override only with a source
@export var throttle_count := 1 # physical butterfly count feeding the lumped manifold
# One throttle body per cylinder (individual throttle bodies, ITBs) instead of one plenum with a shared throttle: each cylinder's runner is fed through its
# own butterfly of throttle_bore_mm, the air upstream of them (the airbox) is at the supply pressure, and each body has its own small volume. Four-stroke
# injected engines only; a carburettor or two-stroke engine keeps the shared manifold. Off by default; throttle_count then sets the shared inlet area.
@export var individual_throttles := false
## Share of the dynamic pressure a forward-facing intake duct keeps in the airbox while riding; 0 = no ram duct.
@export var ram_air_recovery := 0.0
@export var throttle_body_length_mm := 40.0 # throttle plate to runner, sets each body's volume with the bore; an estimate, set it when a bike's is known
@export var manifold_volume_scale := 1.0
@export var clutch_capacity_nm := 0.0
@export var displacement_cc := 149.16 # Honda CBR150R (K45N) - exact bore x stroke
@export var bore_mm := 57.3
@export var stroke_mm := 57.8
@export var layout := "inline" # inline | V
@export var bank_angle := 90.0 # V layout only, degrees between banks
@export var rod_ratio := 1.6 # rod length / stroke: the cylinder model's rod/crank-radius ratio is twice this
@export var header := "4-2-1" # stock | 4-1 | 4-2-1
@export var header_primary_mm := 0.0 # primary pipe diameter. 0 uses the generic 32 mm tube; per-bike values are sourced or similar-bike estimates
@export var muffler_style := "stock" # ExhaustLayout.CANS: stock | sport | short | chambered | straight | megaphone | none; approximate dimensions, four-stroke only
@export var silencer_core := "" # inside of the stock silencer: "" one packed core or empty box | three_chamber (MT-07) | two_chamber (Panigale V4 box); docs/exhaust_references.md
@export var exhaust_route := "side" # side | underbody
@export var exhaust_outlets := "by_count" # by_count (two for a six) | single | twin (inline bikes): ExhaustLayout.twin_outlets
@export var collector_mm := 0.0 # collector and mid-pipe diameter, 0: scaled from the primary
@export var collector_back_mm := 0.0 # moves the merge rearward, lengthening the headers
@export var exhaust_tail_mm := 0.0 # outlet diameter, 0: 56 mm
@export var underbody_joint := "separate" # separate | integrated
@export var underbody_volume_l := 0.0 # zero sizes the chamber from the available space
@export var header_balance_pipe := false # external crossover hardware
@export var exhaust_drop_mm := 0.0 # lowers the under-engine run clear of the clutch cover (measured by clutch_fit_test.gd)
@export var db_killer := false # a baffle insert in the muffler outlet: narrows the gas path, so it costs back pressure and noise
@export var db_killer_mm := 0.0 # bore of the insert, 0: 26 mm
@export var catalytic_converter := true # false: an aftermarket full system with the catalyst left out (a straight pipe, no canister loss); four-stroke bikes
# ESTIMATE override axes (t_09aa4923, Fireblade SC82). 0/false keeps the generic behaviour, so every other bike is untouched.
@export var catalyst_length_mm := 0.0 # 0: generic 155 mm canister. >0: axial length; SC82 = generic SC77-class 155 + 10 mm documented delta (Honda 2019-10-16 press, E10), ESTIMATE +-15 mm
@export var muffler_diameter_mm := 0.0 # 0: muffler_style default. >0: end-can diameter; SC82 Ti Akrapovic can sized from the -38% volume delta (E10), ESTIMATE +-5 mm
@export var muffler_length_mm := 0.0 # 0: muffler_style default. >0: end-can length; SC82 holds the stock 380 mm (no documented length delta), ESTIMATE +-40 mm
# Optional placement anchors (t_05f22338): the user places the collector and/or the muffler, the pipes route to them.
# {} = today's automatic layout, byte-identical. Schema and frame definition: docs/engine_physics/21_exhaust_anchors.md.
# {"collector": {"position_m": [x,y,z], "outlet_axis": [x,y,z], "part": "stock"},
#  "muffler":   {"position_m": [x,y,z], "axis": [x,y,z], "part": "stock|sport|short"}}
# Positions are metres, engine-local: origin at the crank centre passed to ExhaustLayout.build, axes parallel to the
# scene axes (+y up, +z toward the front wheel). Either anchor may be omitted on its own. The layout answers with
# ExhaustLayout.anchor_report (per-leg bend/ground/tyre checks); a failed leg is reported, never silently rerouted.
@export var exhaust_anchors: Dictionary = {}
@export var exhaust_valve := false # true: rpm+load-gated end-can butterfly (ExhaustValve) in the mean backpressure path; SC82 stopper-valve patent JP7644841B2 + press
@export var exhaust_reversion_wave := false # one-way acoustic correction for unresolved valve reversion
@export var sound_pressure_playback := false # the intake noise comes from the airbox model, drawn for the ZX-25R's 250 four. Every engine plays at the same fixed level, with or without it
@export var fuel := "ron95" # a FuelTank.KINDS entry: ron90, ron92, ron95, ron98 or e85
@export var ecu_binary := "" # optional verified ECU flash; unsupported layouts are ignored safely
@export var sound_physical_pipe := false # Legacy preset field, ignored by playback.
@export var sport_muffler_model := "" # Vehicle-specific replacement for the generic sport can.
@export var slip_on_outlet_mm := 0.0 # Acoustic bore of the insert. Zero selects the standard gas path.
@export var slip_on_insert_length_mm := 0.0 # Length of the narrow insert. Zero uses the layout's exposed tip length.
@export var slip_on_sleeve_mm := 0.0 # Perforated core length between end caps.
@export var exhaust_ir_path := "" # Legacy preset field, ignored by playback.

# Cam lobe. 0 = half sine. 1 = a cam card: raised cosine between the 0.050 inch points, straight ramps to the seat
# (mgispeedware.com/camshaft-calculator). 2 = a lift table in crank degrees and millimetres.
enum CamLobeProfile { HALF_SINE, CAM_CARD, CUSTOM }
@export var cam_lobe_profile: int = 1 # default to flat-taper for realism
@export var intake_lobe_profile: int = 1 # override per-valve (or -1 to use cam_lobe_profile)
@export var exhaust_lobe_profile: int = 1
# For CUSTOM profile: lift curve as [deg_after_firing_TDC, lift_mm] pairs, 0-720 deg.
# Example: [[350, 0], [380, 2], [420, 6], [460, 6], [500, 2], [530, 0]]
@export var intake_lift_curve: Array = []
@export var exhaust_lift_curve: Array = []
# Kept so an older preset still loads. The cam-card lobe does not use a flat top.
@export var intake_flat_fraction := 0.3
@export var exhaust_flat_fraction := 0.3
# Seat to the 0.050 inch point, crank degrees. 0 uses the calculator's default: the seat is 1.14 times the 0.050 duration.
@export var intake_open_ramp_deg := 0.0
@export var intake_close_ramp_deg := 0.0
@export var exhaust_open_ramp_deg := 0.0
@export var exhaust_close_ramp_deg := 0.0
@export var intake_duration_050_deg := 0.0 # duration at 0.050 inch. 0 derives it from the seat duration
@export var exhaust_duration_050_deg := 0.0

@export var redline_rpm := 10600.0 # fuel cut-off, per engine: limiter from a press dyno test, not Honda
@export var idle_target_rpm := 1200.0 # rpm the ECU holds at idle
@export var electrical_load_w := 100.0 # W the running engine and its lamps use, ESTIMATE for the CBR150R. Large bikes carry 220: pump 60, coils 50, ECU 25, headlamp 55, tail and plate lamps 26 (Powerlet's typical figures, fan left out)
@export var crank_friction_nm := 0.0 # N·m, constant crankshaft friction from the engine-sim reference; 0 leaves it out
@export var flywheel_kg := 2.5 # estimate for the CBR150R, replace with the service manual figure
@export var flywheel_width_mm := 35.0
@export var flywheel_rim_percent := 10.0
@export var flywheel_holes := 5.0
@export var flywheel_hole_percent := 24.0
@export var flywheel_bore_percent := 16.0
@export var primary_ratio := 3.26 # crank to mainshaft, K45R (BikesWiki, 2017+ engine, not confirmed for K45R)
@export var gearbox_setback_mm := 0.0 # additional clearance for a rear cylinder bank
@export var reed_rise_mm := 0.0 # raise the two-stroke intake as one assembly above the gearbox
@export var gearbox_input_inertia_kgm2 := 0.002 # estimate: input shaft and its rotating gears in neutral
@export var gearbox_input_drag_nm := 0.02 # estimate: neutral shaft bearing and oil drag
@export var final_drive := 3.0 # countershaft to wheel, K45R 45/15 sprockets
@export var gearbox_main_tooth_counts: Array = []
@export var gearbox_counter_tooth_counts: Array = []
@export var gear_ratios: Array = [3.0833, 1.9412, 1.5, 1.2273, 1.0417, 0.9231] # K45R tooth counts, 1st to 6th
@export var twin_pin_deg := 360.0 # 2-cylinder only: crank-pin angle between the two cylinders, 360, 270 or 180
@export var split_pin_v4 := false # 4-cylinder V with a 70 degree split crank pin (Ducati Panigale V4)
@export var shared_v_crankpins := false # pair cylinders 1-2, 3-4, etc. on common V-engine crankpins
@export var crank_pin_sep_deg := 0.0 # degrees between the two pins of an unshared pair; the second cylinder fires bank_angle - this
@export var crossplane := false # 4-cylinder only: crossplane crank, firing 270/180/90/180 apart (Yamaha R1 family)
@export var fire_deg: Array = [] # wire angle per cylinder from engine-sim's ignition wiring, in its cylinder order; empty = generic order
# Rider aids are split into hardware availability and the rider's switch state.
# A preset must explicitly advertise a feature before the panel can enable it.
@export var has_quickshifter := false
@export var has_launch_control := false
@export var has_abs := false
@export var has_traction_control := false
# Quickshifter: cuts ignition/fuel during upshift to unload the gearbox for clutchless shift
@export var decel_cut := true # ECU cuts fuel and spark on overrun (closed throttle, high rpm). Off: the charge keeps burning, as on an ECU without decel cut
@export var quickshifter := false # rider switch, only valid when has_quickshifter
@export var limiter_spark_cut := false # true: the rev limiter cuts the SPARK and keeps the fuel, so it bangs (a rev bomb)
@export var quickshifter_cut_time := 0.05 # s, ignition+fuel cut duration during upshift
@export var quickshifter_cut_profile: Array = [] # per-gear cut time profile: [ [ [rpm, cut_ms], ... ], ... ] for gears 1-6
@export var quickshifter_min_rpm := 3000.0 # rpm above which quickshifter activates
@export var quickshifter_down := true # false: upshifts only, no auto-blip (the 2015 YZF-R1M)
# Downshift blip
@export var quickshifter_blip_time := 0.08 # s, throttle blip duration for clutchless downshift
@export var quickshifter_blip_throttle := 0.3 # throttle fraction during downshift blip
@export var quickshifter_sensitivity := 0.7 # force the shifter needs before it shifts: higher needs a firmer press
@export var quickshifter_flat_shift := false # keep the throttle cracked during the upshift cut instead of closing it
@export var flat_shift_throttle := 0.15 # throttle fraction held during a flat-shift cut
# Power modes: F (Full), M (Mid), L (Low) - changes throttle response and ignition timing
@export var power_mode := "F" # "F", "M", or "L"
# Launch control: holds RPM at launch_rpm while clutch pulled + throttle > launch_throttle + speed < launch_speed
@export var launch_control := false # enable launch control (Kawasaki SE, etc.)
@export var launch_rpm := 8000.0 # target RPM for launch control
@export var launch_throttle := 0.95 # throttle fraction to arm launch control
@export var launch_speed_kmh := 30.0 # speed below which launch control is active (km/h)
@export var launch_cut_rpm := 0.0 # launch fuel cut-off; 0 = 1% over the launch target
@export var launch_resume_rpm := 0.0 # launch fuel returns below this; 0 = 1% under the launch target
@export var launch_cut_time := 0.0 # s, minimum hold of the launch fuel cut; 0 = keep cutting only while rpm is above the resume point
# Speed limiter: the voluntary 300 km/h limit most makers fit. The ECU closes the throttle at the limit and the bike holds it.
@export var speed_limit_enabled := false # fit the limiter
@export var speed_limit_kmh := 300.0 # the limit, km/h
# Sound levels from the panel: multipliers on the tuned sound, 1.0 leaves it as it was
@export var sound_valvetrain := 1.0 # valve ticks and cam chain
@export var sound_mechanical := 1.0 # bearing rumble
@export var sound_gear_whine := 1.0 # primary gear mesh whine
@export var sound_driveline := 1.0 # gear whine, clutch rattle, clunk, chain
@export var sound_turbo := 1.0 # whistle, wastegate, blow-off
@export var sound_knock := 1.0 # detonation pings
@export var sound_structure := 1.0 # structure-borne combustion noise (block radiation, doc 25)
@export var sound_intake := 1.0 # intake noise level
@export var sound_mic_exhaust_m := 0.0 # microphone distance from the tailpipe mouth, m; 0 keeps the normal listener (EngineSound.MIC_REFERENCE_M)
@export var sound_mic_engine_m := 0.0 # microphone distance from the engine (intake, valvetrain, mechanical, driveline), m; 0 keeps the normal listener
@export var sound_ir_amount := 1.0 # Legacy preset field, ignored by playback.
# Acoustic hardware data. These only drive the procedural sound layers; they do not change the torque model.
# Defaults are documented estimates. A preset overrides them where a service manual or measured part gives the value.
@export var primary_crank_teeth := 23 # crankshaft pinion teeth at the primary gear mesh
@export var gearbox_input_teeth := 17 # input-shaft gear teeth at the engaged gearbox mesh
@export var rear_sprocket_teeth := 42 # rear sprocket teeth, sets the chain link-passing rate
@export var alternator_drive_ratio := 1.0 # alternator turns per crank turn; 1.0 is a crank-mounted rotor
@export var alternator_poles := 12 # rotor poles/slots, sets the alternator whine order
@export var starter_reduction := 4.4 # starter armature turns per crank turn
@export var starter_free_rpm := 900.0 # unloaded motor speed reflected to the crank, rpm
@export var sequential_start := true # four-strokes: find the cam phase before firing, meter the cranking air, and lead the idle air by the speed trend
@export var starter_segments := 17 # starter commutator segments
@export var turbo_blade_count := 9 # compressor wheel blades, sets blade-pass frequency
@export var compressor_blade_count := 9 # electric compressor wheel blades
@export var supercharger_type := "none" # "none" | "roots" | "centrifugal"
@export var supercharger_drive_ratio := 1.0 # impeller/rotor turns per crank turn
@export var supercharger_rated_rpm := 0.0 # impeller rpm at which a centrifugal blower makes max_boost_ratio; 0 = not given (boost then follows the throttle)
@export var supercharger_lobes := 3 # roots blower lobes per rotor
@export var supercharger_blades := 9 # centrifugal impeller blades
@export var supercharger_gear_teeth := 0 # drive gear teeth, 0 disables the gear-mesh tone
@export var dry_clutch := false # dry clutch rattle only when true; most motorcycles are wet
@export var knock_frequency_hz := 0.0 # 0 derives it from the bore
@export var abs_enabled := false # rider switch; turning it on adds the hardware and the system to a bike without ABS
# Anti-lock braking, when abs_hardware() is true (has_abs, or either switch). Defaults are a 250-class bike on dry tarmac; the
# physics that reads them lives in scripts/sim/wheel.gd and scripts/sim/abs_controller.gd.
@export var brake_torque_nm := 700.0 # front caliper torque at a full lever; about 2x what it takes to lock a 215 kg bike
@export var abs_slip_target := 0.12 # slip the controller holds the tyre at, i.e. its peak grip
@export var abs_cycle_hz := 8.0 # modulation cycles per second at full lever
@export var abs_min_speed_kmh := 7.0 # below this ABS hands the brake back to the rider
@export var wheel_inertia_kgm2 := 0.8 # per wheel, wheel plus tyre
@export var traction_control_enabled := false # rider switch, only valid when has_traction_control
# Volumetric efficiency scale on the air drawn from the manifold. 1.0 keeps the cylinder model as it is: its own volumetric
# efficiency is already about 90% on the dyno, so a further cut double counts the losses and pulls torque below the published figure.
@export var ve_scale := 1.0
# Lambda target map: target lambda [throttle][rpm]. Rows = throttle 0.0-1.0, cols = RPM 0-redline.
# Richer at high load for combustion cooling. Stoich (1.0) at idle/cruise, ~0.87 at WOT/redline.
@export var lambda_target: Array = [
	[1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 1.00], # 0% throttle
	[1.00, 1.00, 1.00, 1.00, 0.98, 0.96, 0.95, 0.94, 0.93, 0.92], # 10%
	[1.00, 1.00, 0.99, 0.97, 0.95, 0.93, 0.92, 0.91, 0.90, 0.89], # 20%
	[1.00, 0.99, 0.97, 0.95, 0.93, 0.91, 0.90, 0.89, 0.88, 0.87], # 30%
	[0.99, 0.98, 0.95, 0.93, 0.91, 0.89, 0.88, 0.87, 0.87, 0.86], # 40%
	[0.98, 0.96, 0.94, 0.92, 0.90, 0.88, 0.87, 0.86, 0.86, 0.85], # 50%
	[0.97, 0.95, 0.92, 0.90, 0.88, 0.87, 0.86, 0.85, 0.85, 0.85], # 60%
	[0.96, 0.94, 0.91, 0.89, 0.87, 0.86, 0.85, 0.85, 0.85, 0.85], # 70%
	[0.95, 0.93, 0.90, 0.87, 0.86, 0.85, 0.85, 0.85, 0.85, 0.85], # 80%
	[0.94, 0.92, 0.89, 0.86, 0.85, 0.85, 0.85, 0.85, 0.85, 0.85], # 90%
	[0.93, 0.91, 0.88, 0.85, 0.85, 0.85, 0.85, 0.85, 0.85, 0.85], # 100% (WOT)
]
# Valve timing, in crank degrees after firing top dead centre (0 to 720), and lift. Defaults are the stock cams the sim always used.
@export var intake_centre_deg := 470.0 # centre of the intake event (360 to 600): opens 120 deg before it, closes 120 deg after
@export var intake_duration_deg := 240.0 # intake valve open, degrees of crank
@export var intake_lift_mm := 6.0 # intake peak lift
@export var intake_valve_mm := 20.0 # one intake valve head, two valves. 20 mm is the small-single estimate; a published head size replaces it
@export var exhaust_valve_mm := 17.0 # one exhaust valve head, two valves
# The drawing and cam model give every four-stroke two intake and two exhaust valves per cylinder. The sound reads this for
# the valve tick rate; change it only together with the valve model, or the tick and the drawing disagree.
@export var valves_per_cylinder := 4
# Scales this engine's idle bypass on top of the displacement rule. 1.0 is the rule; an engine whose idle air the rule oversupplies sets less.
@export_range(0.05, 2.0) var idle_air_scale := 1.0
# The ECU's idle-air valve integral gain (log units of air per unit of relative rpm error per second). The ECU is general; this is the bike's calibration of it.
# An engine whose idle torque is very sensitive to air (light flywheel, little friction) needs a slower valve than the default or the idle hunts.
@export_range(0.1, 5.0) var idle_air_ki := 0.6
# Carburettor (induction == "carburettor"): how far the float-bowl level sits below the jet exit, and the accelerator pump's stroke volume per carburettor at full
# throttle travel. The jets are sized from the bore and the lambda map (scripts/fuel/carburettor.gd). Estimates unless a preset says otherwise.
@export var carb_float_level_mm := 0.0 # 0: the bowl level at the jet exit. A level below it starves the main jet at low flow (set per preset when known)
@export var carb_pump_ml := 0.0
@export var runner_length_m := 0.25 # throttle body to the valve. 0.25 m is the small-single estimate; a shorter runner holds its fill to a higher rpm
@export var runner_bore_mm := 0.0 # 0 preserves the legacy 6.6 cm² runner; equivalent bore, not butterfly diameter
@export var intake_display := "stock" # Stock airbox, open stacks, or a naturally aspirated V twin side cleaner
@export var intake_stock_only := false # the factory housing carries equipment without an alternate mount
@export var velocity_stack_length_mm := 70.0 # visual aftermarket stack length, not a factory dimension
@export var wall_heat_scale := 1.0 # 1 keeps the generic wall-heat estimate. Lower keeps more of the burn as torque on an engine that publishes more than that estimate gives
@export var intake_seat_mm := 0.0 # one intake valve seat inner diameter, the flow area. 0 = Cylinder.SEAT_OF_HEAD x the head (estimate)
@export var exhaust_seat_mm := 0.0 # the same for one exhaust valve
@export var valve_cd := 0.7 # valve flow against the bench curve (Cylinder.VALVE_FLOW): 0.7 is the curve itself, 0.77 flows 10% more
@export var intake_port_throat_mm2 := 0.0 # used only by native libraries older than 2026-12-23: the bench curve that replaced it includes the port
@export var intake_port_loss_k := 0.0 # loss coefficient of the lumped runner, 0 = 1.5 (estimate). Older native libraries also charge it at the valve
@export var exhaust_centre_deg := 255.0 # centre of the exhaust event
@export var exhaust_duration_deg := 230.0 # exhaust valve open, degrees of crank
@export var exhaust_lift_mm := 5.0 # exhaust peak lift
@export var ignition_offset_deg := 0.0 # ignition advance (+) or retard (-) on top of the engine's timing map, degrees
@export var flywheel_draw_diameter_mm := 0.0 # outer diameter of the rotor as drawn; 0 draws the inertia disc. Inertia never reads it.
@export var flywheel_radius_mm := 75.0 # estimate, not a published figure: a light single needs this much inertia to hold idle and rev cleanly
@export var compression_ratio := 11.3 # Honda CBR150R (K45N), dealer page
# Two-stroke specific (ignored when stroke_type == "four_stroke")
@export var crankcase_compression_ratio := 1.5 # crankcase volume / swept volume ratio
@export var transfer_port_open_deg := 120.0 # degrees ATDC when transfer ports open
@export var transfer_port_close_deg := 150.0 # degrees ATDC when transfer ports close (symmetrical)
@export var exhaust_port_open_deg := 90.0 # degrees ATDC when exhaust port opens
@export var exhaust_port_close_deg := 90.0 # degrees ATDC when exhaust port closes (symmetrical)
@export var intake_port_type := "reed" # "reed" | "rotary" | "piston"
@export var intake_port_open_deg := 60.0 # degrees ATDC when intake port opens (reed/rotary)
@export var intake_port_close_deg := 60.0 # degrees ATDC when intake port closes
@export var reed_stiffness := 50000.0 # N/m, reed valve stiffness
@export var reed_damping := 0.5 # reed valve damping coefficient
@export var expansion_chamber := false # enable expansion chamber model
@export var expansion_chamber_length_m := 1.0 # total length of expansion chamber
@export var expansion_chamber_volume_cc := 500.0 # total volume of expansion chamber
@export var oil_injection_ratio := 50.0 # fuel:oil ratio (50 = 50:1)
@export var oil_pump_type := "fixed" # "fixed" | "variable" | "none"
@export var crankcase_volume_cc := 0.0 # auto-calculated if 0
@export var transfer_port_area_mm2 := 0.0 # total transfer port area per cylinder
@export var exhaust_port_area_mm2 := 0.0 # exhaust port area per cylinder
@export var intake_port_area_mm2 := 0.0 # intake/reed area per cylinder
@export var vehicle_kg := 215.0 # bike and rider, estimate; the CBR250RR preset uses engine-sim's 165 kg
@export var tyre_kg := 8.0 # both tyres, estimate (about 4.5 kg rear, 3.5 kg front); wheel and tyre masses are not published for the K45R
@export var rim_kg := 8.0 # both wheels with brake discs and the rear sprocket, estimate
var _slant_given := false # true once slant_deg has been set by a preset or the panel
@export var slant_deg := 20.0: # cylinder lean, degrees, top toward the front. Estimate, not from a manual
	set(value):
		slant_deg = value
		_slant_given = true
# Slipper clutch: reduces clutch capacity during engine braking to prevent rear wheel hop
@export var slipper_clutch := false # enable slipper clutch (Kawasaki ZX-25R, etc.)
@export var slipper_ramp := 0.5 # fraction of clutch capacity retained during engine braking (0.5 = 50%)
# The air the correction factor is quoted against. The cylinders still breathe Cylinder.P0 and Cylinder.T0; these numbers
# only turn a finished dyno sheet into an SAE J1349 figure, so a published comparison can say which day it was corrected to.
@export var ambient_pressure_pa := 101325.0
@export var ambient_temp_k := 300.0
@export var relative_humidity := 0.0 # 0 to 1, water vapour taken out of the dry-air pressure in the SAE factor
@export var starter_torque_nm := 0.0 # N·m at zero speed. 0 keeps the 20 N·m per 150 cc estimate
@export var oil_temp_c := 100.0 # °C at the start of a run. 100 is already warm, so a dyno matches a hot engine
@export var coolant_temp_c := 90.0
@export var oil_operating_c := 100.0
@export var coolant_operating_c := 90.0
# Optional oil heat balance (oil_thermal.gd), used only when both are supplied: the oil then warms from the friction heat and cools to the air,
# instead of easing toward oil_operating_c. Left at 0 the older warm-up applies.
@export var oil_heat_capacity_j_k := 0.0 # oil and the metal that follows it, J/K
@export var oil_cooler_conductance_w_k := 0.0 # oil to air through sump and cooler, W/K
# Optional oil-pressure network; viscosity is constant only within the specified range.
@export var oil_pressure_enabled := false
@export var oil_pump_ratio := 0.0
@export var oil_pump_displacement_m3_rev := 0.0
@export var oil_pump_efficiency := 0.0
@export var oil_viscosity_pa_s := 0.0
@export var oil_viscosity_min_c := 0.0
@export var oil_viscosity_max_c := 0.0
@export var oil_gallery_conductance_m3_s_pa := 0.0
@export var oil_relief_pressure_pa := 0.0
@export var oil_relief_conductance_m3_s_pa := 0.0
# Thermal balance is used only when both capacities and wall-to-coolant conductance are supplied.
@export var wall_heat_capacity_j_k := 0.0
@export var coolant_heat_capacity_j_k := 0.0
@export var wall_coolant_conductance_w_k := 0.0
@export var radiator_conductance_w_k := 0.0
# A radiator given by its size (cooling.gd) replaces radiator_conductance_w_k. Cores are [width, height, depth] in mm, temperatures in C.
@export var radiator_core_mm: Array = []
@export var coolant_flow_lpm := 0.0 # water pump delivery at the redline
@export var thermostat_c: Array = [] # [starts to open, fully open]
@export var radiator_fan_c: Array = [] # [off, on]
@export var oil_cooler_core_mm: Array = []
@export var oil_flow_lpm := 0.0 # oil through the cooler at the redline
@export var oil_coolant_conductance_w_k := 0.0 # oil to the water-cooled case and block
# Dyno shift. 0 means the test's own default (97% of redline, an 8 s plateau wait, the clutch opened fully).
@export var dyno_shift_fraction := 0.0
@export var dyno_shift_style := "clutch" # clutch: open the lever. flat: a short slip, throttle kept cracked
@export var dyno_rider_skill := 1.0 # 1 feeds the clutch at the normal rate and shifts at dyno_shift_fraction
@export var dyno_plateau_rpm := 0.0 # rpm gained over the plateau window. 0 picks a fine value from the redline
@export var dyno_plateau_after := 0.0 # s in a gear before a flat rpm trace ends it. 0 uses 8 s

@export var piston_kg := 0.09 # piston with rings and pin, estimate
@export var rod_kg := 0.20 # connecting rod, estimate, so crank plus rod is about 2.5 kg
@export var rod_big_fraction := 0.4 # share of the rod's mass at the crank pin, typical split, estimate
@export var balancer_kg := 0.2 # counter-balancer weight on the balancer shaft, estimate (part weight not in the catalogue)

const BALANCER_RADIUS := 0.02 # m, weight centre from the balancer shaft, estimate

# Crankshaft geometry, steel, in metres: a one-piece crank built from the parts that carry its mass - nose pulley,
# main journals, crank pins, counterweight webs and the flywheel flange - instead of one disc around the axis.
# The journal sizes follow the service manual's measured code tables for this engine family (section 9): crank pin
# code 26.992-27.000 mm running in a 30.000 mm con-rod bore on 1.50 mm shells, main journal code 27.992-28.000 mm in a
# 31.000 mm crankcase bore. A web is one solid plate: an arm out to the crank pin on the pin side, balance mass on the
# far side, hub around the main journal. Its thickness is 0.29 of the bore and its balance radius 0.66 of the bore, so
# both stay proportional to the engine being built.
const STEEL_DENSITY := 7800.0 # kg/m³
const CRANK_PIN_RADIUS := 0.0135 # m, Ø 27 mm crank pin
const CRANK_PIN_WIDTH := 0.019 # m, con-rod big-end width on the pin
const MAIN_JOURNAL_RADIUS := 0.0140 # m, Ø 28 mm main journal
const MAIN_JOURNAL_WIDTH := 0.017 # m
const COUNTERWEIGHT_SPAN_DEG := 220.0 # degrees of the web that carry balance mass, centred opposite the pin
const COUNTERWEIGHT_ARM_DEG := 140.0 # degrees of the web that reach across to the crank pin
const COUNTERWEIGHT_BORE_FACTOR := 0.66 # balance radius as a share of the bore
const COUNTERWEIGHT_THICKNESS_FACTOR := 0.29 # web thickness as a share of the bore
const COUNTERWEIGHT_CLEARANCE := 0.003 # m of metal left outside the pin circle, so the arm always carries the pin
const COUNTERWEIGHT_RIM_FACTOR := 0.09 # m of balance mass outside the pin, as a share of the bore
const COUNTERWEIGHT_PITCH_LIMIT := 0.75 # the balance radius stays inside this share of the cylinder pitch
const FLYWHEEL_FLANGE_RADIUS := 0.030 # m, the flange the flywheel bolts to
const FLYWHEEL_FLANGE_WIDTH := 0.008 # m
const PULLEY_RADIUS := 0.020 # m, accessory pulley on the crank nose
const PULLEY_WIDTH := 0.012 # m
const SHAFT_LENGTH := 0.10 # m, shaft between the outer webs, the drawing's nominal body length
const CYLINDER_PITCH_FACTOR := 1.3 # cylinder centre spacing, in bores: the crank, exhaust and cases all use it


# Crank throw, m. Half the stroke.
func crank_throw_m() -> float:
	return stroke_mm * 0.0005


# Crank pins the crank carries. A shared pin serves two cylinders in a V, four in a W; inline engines get one per
# cylinder unless both rods run on a single pin (a 360 degree twin), which this counts as two pins - a 0.08 kg error.
func crank_pin_count() -> int:
	if layout == "boxer":
		return maxi(cylinders / 2, 1)
	if layout == "W":
		return maxi(ceili(cylinders / 4.0), 1)
	if layout == "V" and shared_v_crankpins:
		return maxi(ceili(cylinders / 2.0), 1)
	return maxi(cylinders, 1)


# Radius the web reaches on the pin side, m: just past the pin circle, so the arm carries the pin.
func web_arm_radius_m() -> float:
	return crank_throw_m() + CRANK_PIN_RADIUS + COUNTERWEIGHT_CLEARANCE


# Balance radius on the far side of the web, m: bore-proportional, always outside the pin, never into the next station.
func counterweight_radius_m() -> float:
	var r := maxf(COUNTERWEIGHT_BORE_FACTOR * bore_mm * 0.001, web_arm_radius_m() + COUNTERWEIGHT_RIM_FACTOR * bore_mm * 0.001)
	return minf(r, cylinder_pitch_m() * COUNTERWEIGHT_PITCH_LIMIT)


# Web thickness, m: the face that runs against the con-rod big end.
func counterweight_thickness_m() -> float:
	return COUNTERWEIGHT_THICKNESS_FACTOR * bore_mm * 0.001


# Face area of one web, m²: the pin-side arm plus the balance mass opposite it. The web is a solid plate around the
# journal, so there is no hole to subtract.
func counterweight_area_m2() -> float:
	var arm := deg_to_rad(COUNTERWEIGHT_ARM_DEG)
	var mass := deg_to_rad(COUNTERWEIGHT_SPAN_DEG)
	return 0.5 * (arm * pow(web_arm_radius_m(), 2.0) + mass * pow(counterweight_radius_m(), 2.0))


# Axial width one crank pin needs, m: the pin between its two counterweight webs.
func crank_bay_m() -> float:
	return CRANK_PIN_WIDTH + 2.0 * counterweight_thickness_m()


# Axial width of one main journal, m: the gap the counterweights leave between two crank bays, which is what a
# one-piece crank's journal actually is. Clamped so it never collapses or runs long on an extreme bore/stroke.
func main_journal_width_m() -> float:
	return clampf(cylinder_pitch_m() - crank_bay_m(), 0.012, 0.024)


# Centre distance between cylinders, m.
func cylinder_pitch_m() -> float:
	return bore_mm * 0.001 * cylinder_pitch_factor


# Whether the bike carries ABS hardware (tone ring, pickups, module). The parts are metal, so a factory ABS bike has them
# whether or not the rider switch is on; turning the switch on adds them to a bike that was built without ABS. main.gd
# passes this to Drivetrain.build(), which is what actually draws or omits them.
func abs_hardware() -> bool:
	return has_abs or abs_enabled


# Wheelbase in metres, for the load transfer. Falls back to the CBR150R's 1310 mm when a preset leaves it at 0.
func wheelbase_m() -> float:
	return wheelbase_mm * 0.001 if wheelbase_mm > 0.0 else 1.31


func road_mass_kg() -> float:
	return maxf(vehicle_kg + (0.0 if vehicle_mass_includes_rider else maxf(rider_kg, 0.0)), 1.0)


# Mass of the crankshaft alone, kg: counterweight webs, crank pins, main journals, the nose pulley and the flywheel
# flange. The flywheel itself is flywheel_kg, carried separately.
func crank_mass_kg() -> float:
	var pins := crank_pin_count()
	var web_m := STEEL_DENSITY * counterweight_area_m2() * counterweight_thickness_m()
	var pin_m := STEEL_DENSITY * PI * CRANK_PIN_RADIUS * CRANK_PIN_RADIUS * CRANK_PIN_WIDTH
	var journal_m := STEEL_DENSITY * PI * MAIN_JOURNAL_RADIUS * MAIN_JOURNAL_RADIUS * MAIN_JOURNAL_WIDTH
	var flange_m := STEEL_DENSITY * PI * FLYWHEEL_FLANGE_RADIUS * FLYWHEEL_FLANGE_RADIUS * FLYWHEEL_FLANGE_WIDTH
	var pulley_m := STEEL_DENSITY * PI * PULLEY_RADIUS * PULLEY_RADIUS * PULLEY_WIDTH
	return 2.0 * pins * web_m + pins * pin_m + (pins + 1) * journal_m + flange_m + pulley_m


# Inertia of the crankshaft about its axis, kg·m². One web is a solid plate of two arc radii, so its polar second
# moment is ρ·t·(θ_arm·r_arm⁴ + θ_mass·R⁴)/4; a crank pin adds ½·m·r² about its own axis plus m·throw² for its
# offset; journals, pulley and flange are solid discs.
func crank_inertia() -> float:
	var pins := crank_pin_count()
	var t := counterweight_thickness_m()
	var r_hub := MAIN_JOURNAL_RADIUS
	var web_j := STEEL_DENSITY * t * (deg_to_rad(COUNTERWEIGHT_ARM_DEG) * pow(web_arm_radius_m(), 4.0)
		+ deg_to_rad(COUNTERWEIGHT_SPAN_DEG) * pow(counterweight_radius_m(), 4.0)) / 4.0
	var pin_m := STEEL_DENSITY * PI * CRANK_PIN_RADIUS * CRANK_PIN_RADIUS * CRANK_PIN_WIDTH
	var pin_j := 0.5 * pin_m * CRANK_PIN_RADIUS * CRANK_PIN_RADIUS + pin_m * pow(crank_throw_m(), 2.0)
	var journal_m := STEEL_DENSITY * PI * r_hub * r_hub * MAIN_JOURNAL_WIDTH
	var journal_j := 0.5 * journal_m * r_hub * r_hub
	var flange_m := STEEL_DENSITY * PI * FLYWHEEL_FLANGE_RADIUS * FLYWHEEL_FLANGE_RADIUS * FLYWHEEL_FLANGE_WIDTH
	var flange_j := 0.5 * flange_m * FLYWHEEL_FLANGE_RADIUS * FLYWHEEL_FLANGE_RADIUS
	var pulley_m := STEEL_DENSITY * PI * PULLEY_RADIUS * PULLEY_RADIUS * PULLEY_WIDTH
	var pulley_j := 0.5 * pulley_m * PULLEY_RADIUS * PULLEY_RADIUS
	return 2.0 * pins * web_j + pins * pin_j + (pins + 1) * journal_j + flange_j + pulley_j


# Radius of the rotor as drawn, m. flywheel_radius_mm is the radius of the equivalent solid disc the inertia is computed from, as ATG's .mr files
# use it; a real crank-end rotor is a cup with its mass near the rim, so its outer diameter is not that radius. 0 draws the inertia disc.
func rotor_radius_m() -> float:
	return flywheel_draw_diameter_mm * 0.0005 if flywheel_draw_diameter_mm > 0.0 else flywheel_radius_m()


func flywheel_radius_m() -> float:
	return flywheel_radius_mm * 0.001


# Mass that moves up and down with the piston: the piston plus the rod's small end, not rotating.
func reciprocating_kg() -> float:
	return piston_kg + (1.0 - rod_big_fraction) * rod_kg


# Rotating inertia, kg·m²: flywheel ½·m·r², crank webs, the rod's big end at the crank radius,
# and the reciprocating mass as an equivalent rotating mass (½·m·r², averaged over a cycle).
# Rod length over crank radius, the form the cylinder model uses. rod_ratio is rod length over stroke, and the crank
# radius is half the stroke, so the two differ by a factor of two.
func rod_over_crank_radius() -> float:
	return rod_ratio * 2.0


func rotating_inertia() -> float:
	var r := flywheel_radius_m()
	var crank_r := crank_throw_m()
	var flywheel := 0.5 * flywheel_kg * r * r
	var big_end := rod_big_fraction * rod_kg * crank_r * crank_r
	var reciprocating := 0.5 * reciprocating_kg() * crank_r * crank_r
	# the balancer shaft turns with the crank (driven gear, 43T), so its inertia adds to the total
	var balancer := 0.5 * balancer_kg * BALANCER_RADIUS * BALANCER_RADIUS
	return flywheel + crank_inertia() + big_end + reciprocating + balancer


# Mass the wheels add to the bike when it accelerates, kg: their spin inertia divided by the rolling radius squared.
# The tyre mass sits near the outer radius (a ring at 0.95 R), the rim and discs closer in (a ring at 0.7 R).
func wheel_equivalent_kg() -> float:
	return tyre_kg * 0.95 * 0.95 + rim_kg * 0.7 * 0.7


func cylinder_volume_cc() -> float:
	return displacement_cc / cylinders


func calc_displacement_cc() -> float:
	# mm^3 / 1000 = cc
	return PI / 4.0 * bore_mm * bore_mm * stroke_mm * cylinders / 1000.0


# Returns target lambda for given throttle (0-1) and RPM, bilinear interpolation from lambda_target map.
func get_target_lambda(throttle: float, rpm: float) -> float:
	var t := clampf(throttle, 0.0, 1.0)
	var r := clampf(rpm / redline_rpm, 0.0, 1.0)
	var rows := lambda_target.size()
	if rows == 0:
		return 1.0
	var cols: int = lambda_target[0].size()
	if cols == 0:
		return 1.0
	# throttle -> row index (0 to rows-1)
	var ti: float = t * (rows - 1)
	# rpm -> col index (0 to cols-1)
	var ri: float = r * (cols - 1)
	var ti0: int = int(floor(ti))
	var ti1: int = mini(ti0 + 1, rows - 1)
	var ri0: int = int(floor(ri))
	var ri1: int = mini(ri0 + 1, cols - 1)
	var ft: float = ti - ti0
	var fr: float = ri - ri0
	var v00: float = lambda_target[ti0][ri0]
	var v01: float = lambda_target[ti0][ri1]
	var v10: float = lambda_target[ti1][ri0]
	var v11: float = lambda_target[ti1][ri1]
	# bilinear interpolation
	var v0: float = v00 + (v01 - v00) * fr
	var v1: float = v10 + (v11 - v10) * fr
	return v0 + (v1 - v0) * ft


static func supports_open_inlet(vehicle: String, stroke: String, fuel_system: String, boost: float, electric: bool, driven: bool, stock_only := false) -> bool:
	return not stock_only and vehicle != "car" and stroke == "four_stroke" and fuel_system == "injection" and boost <= 1.0 and not electric and not driven


func resolved_intake_display() -> String:
	if intake_display == "stock":
		return "stock"
	if not supports_open_inlet(vehicle_type, stroke_type, induction, max_boost_ratio, electric_compressor or not compressor_map_id.is_empty(), mechanical_blower, intake_stock_only):
		return "stock"
	if intake_display == "velocity_stack" or (intake_display == "side_cleaner" and layout == "V" and cylinders == 2):
		return intake_display
	return "stock"


func effective_ram_air_recovery() -> float:
	return ram_air_recovery if resolved_intake_display() == "stock" else 0.0


# The first problem with the spec as {text, key}: text is what the panel shows, key is the row that fixes it, or "" when
# no row owns it. The text is the public contract - other call sites and tests assert it - so only keys get added here.
func validation_problem() -> Dictionary:
	return _first_problem()


# The first problem with the spec, or "" when it is fine. Shown on the panel as a warning.
func validation_warning() -> String:
	return String(_first_problem().get("text", ""))


static func _problem(text: String, key: String) -> Dictionary:
	return {"text": text, "key": key}


func compressor_geometry_count() -> int:
	var n := 0
	for v in [compressor_exducer_mm, compressor_exit_blade_height_mm, compressor_slip_factor, compressor_efficiency, compressor_inducer_area_mm2]:
		n += 1 if is_finite(v) and v > 0.0 else 0
	n += 1 if is_finite(compressor_backsweep_deg) and compressor_backsweep_deg >= 0.0 else 0
	n += 1 if compressor_count > 0 else 0
	return n


# True when the preset gives the whole geometry set; the geometry compressor then replaces the legacy boost.
func compressor_geometry_given() -> bool:
	return compressor_geometry_count() == 7 and compressor_backsweep_deg < 90.0 and compressor_slip_factor <= 1.0 and compressor_efficiency <= 1.0


# True when the car's own load figures are given, so the driven axle can be modelled.
func driven_axle_given() -> bool:
	return vehicle_type == "car" and drive_wheels == "rwd" and rear_load_share > 0.0 and rear_load_share < 1.0 and cg_height_m > 0.0


func oil_thermal_enabled() -> bool:
	return is_finite(oil_heat_capacity_j_k) and oil_heat_capacity_j_k > 0.0 and is_finite(oil_cooler_conductance_w_k) and oil_cooler_conductance_w_k > 0.0 and is_finite(ambient_temp_k) and ambient_temp_k > 0.0


func radiator_sized() -> bool:
	return radiator_core_mm.size() == 3 and coolant_flow_lpm > 0.0 and thermostat_c.size() == 2 and radiator_fan_c.size() == 2


func thermal_balance_enabled() -> bool:
	return is_finite(wall_heat_capacity_j_k) and wall_heat_capacity_j_k > 0.0 and is_finite(coolant_heat_capacity_j_k) and coolant_heat_capacity_j_k > 0.0 and is_finite(wall_coolant_conductance_w_k) and wall_coolant_conductance_w_k > 0.0 and is_finite(radiator_conductance_w_k) and radiator_conductance_w_k >= 0.0 and is_finite(ambient_temp_k) and ambient_temp_k > 0.0 and is_finite(coolant_temp_c) and coolant_temp_c > -273.15


func _first_problem() -> Dictionary:
	if oil_pressure_enabled and (not is_finite(oil_pump_ratio) or oil_pump_ratio <= 0.0 or not is_finite(oil_viscosity_min_c) or not is_finite(oil_viscosity_max_c) or oil_viscosity_min_c < -273.15 or oil_viscosity_max_c < oil_viscosity_min_c or preload("res://scripts/sim/oil_pressure.gd").solve(1.0, oil_pump_displacement_m3_rev, oil_pump_efficiency, oil_viscosity_pa_s, oil_viscosity_pa_s, oil_gallery_conductance_m3_s_pa, oil_relief_pressure_pa, oil_relief_conductance_m3_s_pa).is_empty()):
		return _problem("Oil pressure requires valid pump, viscosity range and flow parameters", "")
	if runner_bore_mm < 0.0 or runner_bore_mm > 100.0 or not is_finite(runner_bore_mm):
		return _problem("Runner bore must be 0 (legacy) or up to 100 mm", "")
	if differential_type != "open" and differential_type != "locked":
		return _problem("Differential type must be open or locked (a limited-slip needs the maker's preload and bias)", "")
	if (rear_load_share > 0.0) != (cg_height_m > 0.0):
		return _problem("The driven axle needs both the rear load share and the centre-of-gravity height", "")
	var geo_n := compressor_geometry_count()
	if geo_n > 0 and not compressor_geometry_given():
		return _problem("Compressor geometry needs all of exducer, blade height, backsweep (0 to under 90), slip factor (up to 1), efficiency (up to 1), inducer area and turbo count; %d of 7 are given" % geo_n, "")
	if compressor_geometry_given() and mechanical_blower:
		return _problem("Compressor geometry does not model a crank-driven blower yet (its speed is the crank speed times the drive ratio, with no turbine); remove the geometry", "")
	if compressor_geometry_given() and wastegate_type != "none" and wastegate_pressure_ratio <= 1.0 and not electric_compressor and compressor_map_id == "":
		return _problem("Compressor geometry needs a wastegate pressure ratio above 1 (or wastegate type none)", "")
	if (wall_heat_capacity_j_k != 0.0 or coolant_heat_capacity_j_k != 0.0 or wall_coolant_conductance_w_k != 0.0 or radiator_conductance_w_k != 0.0) and not thermal_balance_enabled():
		return _problem("Thermal balance needs valid capacities, conductances and temperatures", "")
	if layout == "W" and cylinders % 4 != 0:
		return _problem("W layout needs a multiple of four cylinders", "cyl")
	if layout == "V" and cylinders < 2:
		return _problem("V layout needs at least two cylinders", "cyl")
	if rod_ratio < 1.2 or rod_ratio > 3.5 or not is_finite(rod_ratio):
		return _problem("Rod ratio must be 1.2 to 3.5", "rod_ratio")
	var calc := calc_displacement_cc()
	if absf(calc - displacement_cc) / displacement_cc > 0.02:
		return _problem("Bore x stroke gives %.0f cc, not %.0f cc" % [calc, displacement_cc], "bore")
	# A two-stroke breathes through ports, not poppet valves, so it has no cam figures to check (the RD350 carries
	# zeros here). Checking them anyway raised a warning on screen for a preset that is correct.
	if stroke_type != "two_stroke":
		if intake_duration_deg < 150.0 or intake_duration_deg > 300.0 or exhaust_duration_deg < 150.0 or exhaust_duration_deg > 300.0:
			return _problem("Valve duration must be 150 to 300 degrees", "in_dur")
		if intake_lift_mm < 2.0 or intake_lift_mm > 15.0 or exhaust_lift_mm < 2.0 or exhaust_lift_mm > 15.0:
			return _problem("Valve lift must be 2 to 15 mm", "in_lift")
		if intake_centre_deg < 360.0 or intake_centre_deg > 600.0 or exhaust_centre_deg < 120.0 or exhaust_centre_deg > 360.0:
			return _problem("Valve centre out of range (intake 360 to 600, exhaust 120 to 360)", "in_centre")
	if absf(ignition_offset_deg) > 10.0:
		return _problem("Ignition offset must be within 10 degrees", "timing")
	# Cam profile validation
	if intake_lobe_profile == CamLobeProfile.CUSTOM and intake_lift_curve.size() < 4:
		return _problem("CUSTOM intake lift curve needs at least 4 points", "")
	if exhaust_lobe_profile == CamLobeProfile.CUSTOM and exhaust_lift_curve.size() < 4:
		return _problem("CUSTOM exhaust lift curve needs at least 4 points", "")
	if intake_flat_fraction < 0.0 or intake_flat_fraction > 0.8:
		return _problem("intake_flat_fraction must be 0.0 to 0.8", "")
	if exhaust_flat_fraction < 0.0 or exhaust_flat_fraction > 0.8:
		return _problem("exhaust_flat_fraction must be 0.0 to 0.8", "")
	if intake_open_ramp_deg < 0.0 or intake_open_ramp_deg > intake_duration_deg * 0.5:
		return _problem("intake_open_ramp_deg must be 0 to half duration", "")
	if intake_close_ramp_deg < 0.0 or intake_close_ramp_deg > intake_duration_deg * 0.5:
		return _problem("intake_close_ramp_deg must be 0 to half duration", "")
	if exhaust_open_ramp_deg < 0.0 or exhaust_open_ramp_deg > exhaust_duration_deg * 0.5:
		return _problem("exhaust_open_ramp_deg must be 0 to half duration", "")
	if exhaust_close_ramp_deg < 0.0 or exhaust_close_ramp_deg > exhaust_duration_deg * 0.5:
		return _problem("exhaust_close_ramp_deg must be 0 to half duration", "")
	# (the ramp rules above are harmless on a two-stroke: its ramps are zero, which always passes)
	if intake_duration_050_deg > 0.0 and (intake_duration_050_deg < 80.0 or intake_duration_050_deg > intake_duration_deg):
		return _problem("intake duration at 0.050 inch must sit inside the seat duration", "in_dur")
	if exhaust_duration_050_deg > 0.0 and (exhaust_duration_050_deg < 80.0 or exhaust_duration_050_deg > exhaust_duration_deg):
		return _problem("exhaust duration at 0.050 inch must sit inside the seat duration", "ex_dur")
	return _problem("", "")


# Valve event edges, crank degrees after firing top dead centre. The event is centred on the centre angle.
func intake_open_deg() -> float:
	return intake_centre_deg - intake_duration_deg * 0.5


func intake_close_deg() -> float:
	return intake_centre_deg + intake_duration_deg * 0.5


func exhaust_open_deg() -> float:
	return exhaust_centre_deg - exhaust_duration_deg * 0.5


func exhaust_close_deg() -> float:
	return exhaust_centre_deg + exhaust_duration_deg * 0.5


# Crank angle where the valve reaches 0.050 inch on the way open, degrees after firing top dead centre.
func intake_050_open_deg() -> float:
	return intake_open_deg() + seat_ramps(intake_duration_deg, intake_duration_050_deg, intake_open_ramp_deg, intake_close_ramp_deg).x


func intake_050_close_deg() -> float:
	return intake_close_deg() - seat_ramps(intake_duration_deg, intake_duration_050_deg, intake_open_ramp_deg, intake_close_ramp_deg).y


func exhaust_050_open_deg() -> float:
	return exhaust_open_deg() + seat_ramps(exhaust_duration_deg, exhaust_duration_050_deg, exhaust_open_ramp_deg, exhaust_close_ramp_deg).x


func exhaust_050_close_deg() -> float:
	return exhaust_close_deg() - seat_ramps(exhaust_duration_deg, exhaust_duration_050_deg, exhaust_open_ramp_deg, exhaust_close_ramp_deg).y


# Degrees from the seat to the 0.050 inch point. Explicit ramps win. Otherwise the seat is 1.14 times the 0.050 duration.
static func seat_ramps(seat_deg: float, duration_050: float, open_ramp: float, close_ramp: float) -> Vector2:
	if open_ramp > 0.0 or close_ramp > 0.0:
		var opening := open_ramp if open_ramp > 0.0 else close_ramp
		var closing := close_ramp if close_ramp > 0.0 else open_ramp
		var cap := seat_deg * 0.45
		return Vector2(minf(opening, cap), minf(closing, cap))
	var at_050 := duration_050 if duration_050 > 0.0 else seat_deg / 1.14
	at_050 = clampf(at_050, seat_deg * 0.5, seat_deg)
	var ramp := (seat_deg - at_050) * 0.5
	return Vector2(ramp, ramp)
