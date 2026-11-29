$modelname "woowz11/other/broken_statue.mdl"

$bodygroup "studio" {
	studio "broken_statue.smd"
}

$surfaceprop "concrete"
$contents "solid"
$staticprop
$autocenter
$opaque

$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\model\"

$sequence "idle" {
	"broken_statue.smd"
	activity "ACT_IDLE" 1
	fps 1
}

$collisionmodel "broken_statue_phys.smd" {
	$concave
	$maxconvexpieces 50
}