$modelname "woowz11/other/woowzcore_statue.mdl"

$bodygroup "studio" {
	studio "woowzcore_statue.smd"
}

$surfaceprop "flesh"
$contents "solid"
$staticprop
$autocenter
$opaque

$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\"

$texturegroup "skinfamilies" {
	{ "crystal"  }
	{ "crystal2" }
	{ "crystal3" }
	{ "glow" }
	{ "glow2" }
	{ "gray" }
}

$sequence "idle" {
	"woowzcore_statue.smd"
	activity "ACT_IDLE" 1
	fps 1
}

$collisionmodel "woowzcore_statue_phys.smd" {
	$concave
	$mass 50
	$inertia 10
	$damping 0.01
	$rotdamping 1.5
}