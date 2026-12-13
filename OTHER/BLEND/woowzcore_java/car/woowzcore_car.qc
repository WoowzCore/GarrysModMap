$modelname "woowz11/other/woowzcore/car.mdl"

$bodygroup "studio" {
	studio "woowzcore_car.smd"
}

$surfaceprop "metal"
$contents "solid"
$staticprop
$autocenter
$opaque

$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\java\"

$texturegroup "skinfamilies" {
	{ "test4" }
	{ "test" }
	{ "test2" }
	{ "test3" }
	{ "test7" }
	{ "test6" }
	{ "default" }
	{ "error" }
	{ "compass" }
	{ "sky" }
	{ "test8" }
}

$sequence "idle" {
	"woowzcore_car.smd"
	activity "ACT_IDLE" 1
	fps 1
}

$collisionmodel "woowzcore_car_phys.smd" {
	$mass 1200
	$inertia 1.0
	$damping 0.01
	$rotdamping 0.02
	$concave
	$maxconvexpieces 50
}