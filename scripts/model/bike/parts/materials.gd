class_name BikeMaterials
extends RefCounted

# The one material factory the bike's geometry uses. Split out so the modules that build parts (chassis, brakes, cockpit)
# do not each grow their own copy.


# Kept as the bike modules' entry point, but there is only one material factory in the project now.
static func make(colour: Color, roughness: float) -> StandardMaterial3D:
	return Materials.custom(colour, roughness)
