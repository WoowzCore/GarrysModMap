$modelname "woowz11/other/woowzcore/teapot.mdl"

$bodygroup "studio" {
	studio "woowzcore_teapot.smd"
}

$surfaceprop "glass"
$contents "solid"
$staticprop
$autocenter
$opaque

$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\java\"
$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\"
$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\model\"
$cdmaterials "woowz11\pisechnik\"

$texturegroup "skinfamilies" {
	{ "default" }
	{ "test3" }
	{ "error" }
	{ "test" }
	{ "test7" }
	{ "test2" }
	{ "test4" }
	{ "test6" }
	{ "test8" }
	{ "sky" }
	{ "crystal" }
	{ "crystal2" }
	{ "crystal3" }
	{ "gray" }
	{ "1x1_vertex" }
	{ "concrete_vertex" }
	{ "textmeshpro_vertex" }
	{ "tablet_base" }
	{ "face1" }
	{ "face2" }
	{ "face3" }
	{ "face5" }
	{ "face9" }
	{ "face15" }
}

$sequence "idle" {
	"woowzcore_teapot.smd"
	activity "ACT_IDLE" 1
	fps 1
}

$collisionmodel "woowzcore_teapot.smd" {
	$mass 50
	$inertia 1.0
	$damping 0.01
	$rotdamping 0.02
}