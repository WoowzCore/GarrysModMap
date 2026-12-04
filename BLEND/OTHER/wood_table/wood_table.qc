$modelname "woowz11/other/source/wood_table.mdl"

$bodygroup "Body" {
	studio "wood_table.smd"
}

$staticprop

$surfaceprop "wood_plank"
$contents "solid"
$cdmaterials "models\props\cs_militia\"

$sequence "idle" {
	"wood_table.smd"
	fadein 0.2
	fadeout 0.2
	fps 30
}

$collisionmodel "wood_table_physics.smd" {
	$mass 80
	$concave
	$maxconvexpieces 10
}

$keyvalues {
	prop_data {
		"base" "Wooden.Medium"
		"health" "80"
	}
}