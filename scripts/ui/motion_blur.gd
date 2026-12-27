class_name MotionBlur
extends Node

# Runs on the main camera before the HUD. The floor reflection camera has
# its own render target and never incurs this pass.
var enabled := false
var _source: Camera3D
var _effect: VelocityEffect
var _strength := 0.4
var _previous: Transform3D
var _paused := false

func setup(_main: Viewport, source: Camera3D) -> void:
	_source = source
	_previous = source.global_transform
	process_priority = 20
	set_process(false)

func set_strength(value: float) -> void:
	_strength = clampf(value,0.0,1.0)

func set_paused(value: bool) -> void:
	_paused = value
	if _effect:
		_effect.enabled = enabled and not value
	_previous = _source.global_transform

func set_enabled(on: bool) -> void:
	enabled = on and RenderingServer.get_current_rendering_method() == "forward_plus" and RenderingServer.get_rendering_device() != null
	if enabled and not _effect:
		_effect = VelocityEffect.new()
		var stack := Compositor.new()
		stack.compositor_effects = [_effect]
		_source.compositor = stack
	if _effect:
		_effect.enabled = enabled and not _paused
	_previous = _source.global_transform
	set_process(enabled)

func _process(_delta: float) -> void:
	var pose := _source.global_transform
	var cut := pose.origin.distance_to(_previous.origin) > 2.0 or pose.basis.z.dot(_previous.basis.z) < 0.95
	_effect.enabled = not cut and not _paused
	_effect.shutter = _strength
	_previous = pose

class VelocityEffect extends CompositorEffect:
	var shutter := 0.4
	var shader := RID()
	var pipeline := RID()
	var nearest := RID()
	var failed := false

	# Pass zero copies current HDR colour. Pass one gathers along motion
	# vectors from that immutable copy, rejecting unrelated depth layers.
	const COMPUTE := """
#version 450
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0,rgba16f) uniform image2D frame;
layout(set=0,binding=1,rgba16f) uniform image2D source;
layout(set=0,binding=2) uniform sampler2D motion;
layout(set=0,binding=3) uniform sampler2D depth;
layout(push_constant,std430) uniform Params {vec2 size; float shutter; float stage;} p;
void main(){
	ivec2 pixel=ivec2(gl_GlobalInvocationID.xy);
	if(any(greaterThanEqual(pixel,ivec2(p.size)))) return;
	if(p.stage<0.5){
		imageStore(source,pixel,imageLoad(frame,pixel));
		return;
	}
	vec2 v=texelFetch(motion,pixel,0).xy*p.size*p.shutter;
	float speed=length(v);
	if(speed<0.75 || isnan(speed) || isinf(speed)) return;
	v*=min(1.0,22.0/speed);
	float z=texelFetch(depth,pixel,0).r;
	vec4 center=imageLoad(source,pixel);
	vec3 sum=center.rgb;
	float weights=1.0;
	for(int i=-4;i<=4;i++){
		if(i==0) continue;
		vec2 at=vec2(pixel)+0.5+v*(float(i)/8.0);
		ivec2 q=clamp(ivec2(at),ivec2(0),ivec2(p.size)-1);
		float d=texelFetch(depth,q,0).r;
		float w=(1.0-smoothstep(0.015,0.09,abs(z-d)/max(z,0.000001)))*(1.0-0.12*abs(float(i)));
		sum+=imageLoad(source,q).rgb*w;
		weights+=w;
	}
	imageStore(frame,pixel,vec4(sum/weights,center.a));
}
"""

	func _init() -> void:
		effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
		needs_motion_vectors = true
		access_resolved_color = true
		access_resolved_depth = true

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			var rd := RenderingServer.get_rendering_device()
			if rd and shader.is_valid():
				rd.free_rid(shader)
			if rd and nearest.is_valid():
				rd.free_rid(nearest)

	func _compile(rd: RenderingDevice) -> void:
		var source := RDShaderSource.new()
		source.source_compute = COMPUTE
		var code := rd.shader_compile_spirv_from_source(source)
		if not code.compile_error_compute.is_empty():
			failed = true
			push_error(code.compile_error_compute)
			return
		shader = rd.shader_create_from_spirv(code)
		pipeline = rd.compute_pipeline_create(shader)
		nearest = rd.sampler_create(RDSamplerState.new())

	func _binding(index: int, texture: RID) -> RDUniform:
		var u := RDUniform.new()
		u.binding = index
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if index < 2 else RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		if index >= 2:
			u.add_id(nearest)
		u.add_id(texture)
		return u

	func _render_callback(_type: int, data: RenderData) -> void:
		var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
		if failed or not buffers:
			return
		var rd := RenderingServer.get_rendering_device()
		if not pipeline.is_valid():
			_compile(rd)
			if failed:
				return
		var size := buffers.get_internal_size()
		if size.x < 1 or size.y < 1:
			return
		if not buffers.has_texture(&"garage_blur",&"copy"):
			buffers.create_texture(&"garage_blur",&"copy",RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
					RenderingDevice.TEXTURE_USAGE_STORAGE_BIT,RenderingDevice.TEXTURE_SAMPLES_1,size,1,1,true,false)
		var copy := buffers.get_texture(&"garage_blur",&"copy")
		for view in buffers.get_view_count():
			var velocity := buffers.get_velocity_layer(view)
			if not velocity.is_valid():
				continue
			var bindings: Array[RDUniform] = [_binding(0,buffers.get_color_layer(view)),_binding(1,copy),
					_binding(2,velocity),_binding(3,buffers.get_depth_layer(view))]
			var uniforms := UniformSetCacheRD.get_cache(shader,0,bindings)
			var cmd := rd.compute_list_begin()
			rd.compute_list_bind_compute_pipeline(cmd,pipeline)
			rd.compute_list_bind_uniform_set(cmd,uniforms,0)
			for stage in 2:
				if stage == 1:
					rd.compute_list_add_barrier(cmd)
				var params := PackedFloat32Array([size.x,size.y,shutter,stage]).to_byte_array()
				rd.compute_list_set_push_constant(cmd,params,16)
				rd.compute_list_dispatch(cmd,ceili(size.x/8.0),ceili(size.y/8.0),1)
			rd.compute_list_end()
