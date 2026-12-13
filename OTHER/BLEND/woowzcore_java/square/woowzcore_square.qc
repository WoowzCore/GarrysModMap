$modelname "woowz11/other/woowzcore/square.mdl"

$bodygroup "studio" {
	studio "woowzcore_square.smd"
}

$surfaceprop "metal"
$contents "solid"
$staticprop
$autocenter
$opaque

$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\java\"
$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\"

$texturegroup "skinfamilies" {
	{ "test"  }
	{ "test2" }
	{ "test3" }
	{ "test4" }
	{ "compass" }
	{ "test6" }
	{ "test7" }
	{ "default" }
	{ "error" }
	{ "1X1_vertex" }
	{ "chromotest" }
	{ "concrete_vertex" }
	{ "crystal" }
	{ "crystal2" }
	{ "crystal3" }
	{ "crystal4" }
	{ "glow" }
	{ "glow2" }
	{ "gray" }
	{ "wireframe" }
	{ "textmeshpro_vertex" }
	{ "planks_vertex" }
	{ "test8" }
	{ "test9" }
}

$sequence "idle" {
	"woowzcore_square.smd"
	activity "ACT_IDLE" 1
	fps 1
}

$collisionmodel "woowzcore_square.smd" {
	$mass 20
	$inertia 1.0
	$damping 0.01
	$rotdamping 0.02
}