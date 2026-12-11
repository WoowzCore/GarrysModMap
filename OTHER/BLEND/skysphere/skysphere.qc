$modelname "woowz11/other/skysphere.mdl"

$bodygroup "studio" {
	studio "skysphere.smd"
}

$surfaceprop "glass"
$contents "solid"
$staticprop
$autocenter
$opaque

$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\java\"

$sequence "idle" {
	"skysphere.smd"
	activity "ACT_IDLE" 1
	fps 1
}

$collisionmodel "skysphere.smd" {
	$mass 500
	$inertia 1.0
	$damping 0.01
	$rotdamping 0.02
}