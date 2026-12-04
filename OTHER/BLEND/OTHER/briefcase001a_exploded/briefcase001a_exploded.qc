$modelname "woowz11/other/source/briefcase001a_exploded.mdl"

$bodygroup "Body" {
	studio "briefcase001a_exploded.smd"
}

$staticprop

$surfaceprop "cardboard"
$contents "solid"

$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\other\"

$sequence "idle" {
	"briefcase001a_exploded.smd"
	fadein 0.2
	fadeout 0.2
	fps 30
}

$collisionmodel "briefcase001a_exploded_phys.smd" {
	$mass 15
	$inertia 1
	$damping 0
	$rotdamping 0
	$concave
	$maxconvexpieces 10

}

$keyvalues {
	prop_data  {
		"base" "Cloth.Medium"
		"health" "0"
	}
}
