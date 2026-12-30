$modelname "woowz11/other/woowzcore/platonic.mdl"

$bodygroup "studio" {
	studio "woowzcore_platonic.smd"
}

$surfaceprop "plastic"
$contents "solid"
$staticprop
$autocenter
$opaque

$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\java\"
$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\"

$texturegroup "skinfamilies" {
	{ "gray" }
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
	{ "wireframe" }
	{ "textmeshpro_vertex" }
	{ "planks_vertex" }
	{ "test8" }
	{ "test9" }
}

$sequence "idle" {
	"woowzcore_platonic.smd"
	activity "ACT_IDLE" 1
	fps 1
}

$collisionmodel "woowzcore_platonic.smd" {
	$mass 75
	$inertia 1.0
	$damping 0.01
	$rotdamping 0.02
}