$modelname "woowz11/other/source/winerack_small.mdl"

$bodygroup "studio" {
	studio "winerack_small.smd"
}

$staticprop

$surfaceprop "wood"
$contents "solid"

$cdmaterials "models\cs_italy\"

$sequence "idle" {
	"winerack_small.smd"
	fadein 0.2
	fadeout 0.2
	fps 30
}

$collisionmodel "winerack_small_phys.smd" {
	$mass 100
	$concave
	$maxconvexpieces 50
}

$keyvalues {
	prop_data {
		"base" "Wooden.Medium"
		"health" "160"
	}
}