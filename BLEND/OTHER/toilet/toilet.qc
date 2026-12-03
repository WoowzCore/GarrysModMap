$modelname "woowz11/other/source/toilet.mdl"

$bodygroup "Body" {
	studio "toilet.smd"
}

$bodygroup "lid" {
	studio "toilet_lid.smd"
	studio "toilet_lid_closed.smd"
	blank
}

$bodygroup "seatpad" {
	studio "toilet_seatpad.smd"
	studio "toilet_seatpad_open.smd"
	blank
}

$staticprop

$surfaceprop "metal"
$contents "solid"

$cdmaterials "models\props\cs_militia\"

$sequence "idle" {
	"toilet.smd"
	fadein 0.2
	fadeout 0.2
	fps 30
}

$collisionmodel "toilet_physics.smd" {
	$mass 80
	$inertia 1
	$damping 0
	$rotdamping 0
	$concave
	$maxconvexpieces 10

}
