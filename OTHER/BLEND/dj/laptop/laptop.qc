$modelname "woowz11/other/dj/laptop.mdl"

$staticprop

$bodygroup "Body" {
	studio "laptop_ref.smd"
}


$surfaceprop "computer"
$contents "solid"
$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\dj\"

$sequence "idle" {
	"laptop_ref.smd"
	fadein 0.2
	fadeout 0.2
	fps 30
}

$collisionmodel "laptop_physics.smd" {
	$mass 14.2274
	$inertia 1
	$damping 0
	$rotdamping 0
	$rootbone " "
	$concave
	$maxconvexpieces 3

}
