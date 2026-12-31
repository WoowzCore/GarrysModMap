$modelname "woowz11/other/dj/speaker.mdl"

$staticprop

$bodygroup "Body" {
	studio "speaker_ref.smd"
}


$surfaceprop "computer"
$contents "solid"
$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\dj\"

$sequence "idle" {
	"speaker_ref.smd"
	fadein 0.2
	fadeout 0.2
	fps 30
}

$collisionmodel "speaker_physics.smd" {
	$mass 595.7283
	$inertia 1
	$damping 0
	$rotdamping 0
	$rootbone " "
	$concave
	$maxconvexpieces 1

}
