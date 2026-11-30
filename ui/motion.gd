extends RefCounted
## Whether the phone is set to show less movement.


## True if Android's animations are switched off; false anywhere else.
static func reduced() -> bool:
	if not Engine.has_singleton("AndroidRuntime"):
		return false
	var activity: Variant = Engine.get_singleton("AndroidRuntime").getActivity()
	if activity == null:
		return false
	var settings: Variant = JavaClassWrapper.wrap("android.provider.Settings$Global")
	return settings.getFloat(activity.getContentResolver(),
		"transition_animation_scale", 1.0) == 0.0
