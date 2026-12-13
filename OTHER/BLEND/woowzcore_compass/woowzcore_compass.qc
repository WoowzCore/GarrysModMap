$scale 4

$modelname "woowz11/other/woowzcore_compass.mdl"

$bodygroup "studio" {
	studio "woowzcore_compass.smd"
}

$surfaceprop "concrete"
$contents "solid"
$staticprop
$autocenter
$opaque

$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\java\"

$sequence "idle" {
	"woowzcore_compass.smd"
	activity "ACT_IDLE" 1
	fps 1
}

$collisionmodel "woowzcore_compass.smd" {
	$mass 50
	$inertia 1.0
	$damping 0.01
	$rotdamping 0.02
}