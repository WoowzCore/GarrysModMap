$scale 4

$modelname "woowz11/other/sphere.mdl"

$bodygroup "studio" {
	studio "sphere.smd"
}

$surfaceprop "metal"
$contents "solid"
$staticprop
$autocenter
$opaque

$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\"
$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\java\"

$texturegroup "skinfamilies" {
	{ "crystal"  }
	{ "crystal2" }
	{ "crystal3" }
	{ "concrete_vertex" }
	{ "glow" }
	{ "black" }
	{ "wireframe" }
	{ "compass" }
	{ "default" }
	{ "error" }
	{ "test" }
	{ "test2" }
	{ "test3" }
	{ "test4" }
	{ "test6" }
	{ "test7" }
	{ "test8" }
	{ "test9" }
	{ "1x1_vertex" }
	{ "planks_vertex" }
	{ "crystal4" }
	{ "textmeshpro_vertex" }
	{ "gray" }
	{ "animation" }
}

$sequence "idle" {
	"sphere.smd"
	activity "ACT_IDLE" 1
	fps 1
}

$collisionmodel "sphere_phys.smd" {
	$mass 500
	$inertia 1.0
	$damping 0.01
	$rotdamping 0.02
}