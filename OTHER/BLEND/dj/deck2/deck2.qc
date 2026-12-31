$modelname "woowz11/other/dj/deck2.mdl"

$staticprop

$bodygroup "Body" {
	studio "deck2_ref.smd"
}


$surfaceprop "computer"
$contents "solid"
$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\dj\"

$sequence "idle" {
	"deck2_ref.smd"
	fadein 0.2
	fadeout 0.2
	fps 30
}

$collisionmodel "deck2_physics.smd" {
	$mass 15.30542
	$inertia 1
	$damping 0
	$rotdamping 0
	$rootbone " "
	$concave
	$maxconvexpieces 1

}
