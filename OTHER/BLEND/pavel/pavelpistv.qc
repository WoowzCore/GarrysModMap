$modelname "woowz11/player/pavelpistv.mdl"

$model "pavelpistv" "pavelpistv.smd" 

$bodygroup "head" {
	studio "pavelpistv_head.smd"
	studio "pavelpistv_head_2.smd"
	studio "pavelpistv_head_3.smd"
	studio "pavelpistv_head_4.smd"
	studio "pavelpistv_head_5.smd"
	studio "pavelpistv_head_6.smd"
	studio "pavelpistv_head_7.smd"
	studio "pavelpistv_head_8.smd"
	studio "pavelpistv_head_9.smd"
	studio "pavelpistv_head_10.smd"
	studio "pavelpistv_head_11.smd"
	studio "pavelpistv_head_12.smd"
	studio "pavelpistv_head_13.smd"
	studio "pavelpistv_head_14.smd"
	studio "pavelpistv_head_15.smd"
	studio "pavelpistv_head_16.smd"
	studio "pavelpistv_head_17.smd"
	studio "pavelpistv_head_18.smd"
	blank
}

$bodygroup "headphones" {
	blank
	studio "pavelpistv_headphones.smd"
}

$surfaceprop "Alienflesh"

$cdmaterials "woowz11\pavelpistv\"
$cdmaterials "woowz_map\gm_garrymod_map_by_woowz_map_garry_game\woowzcore\"

$texturegroup "skinfamilies"
{
	{ "brow" "eye" "suit" "skin" "hair" "shoe" "teeth" "tongue" }
	{ "brow" "eye_2" "suit" "skin_2" "hair" "shoe" "teeth_2" "tongue_2" }
	{ "brow" "eye_2" "suit_blood" "skin_2_blood" "hair" "shoe" "teeth_2_blood" "tongue_2_blood" }
	{ "invis" "eye_3" "suit_2" "skin_3" "invis" "shoe_2" "teeth_3" "tongue_3" }
	{ "invis" "eye" "suit" "skin" "invis" "shoe" "teeth" "tongue" }
	{ "__error" "eye_3" "suit_2" "skin_3" "black" "shoe_2" "teeth_3" "tongue_3" }
	{ "brow" "eye" "suit" "crystal_player" "hair" "shoe" "teeth" "tongue" }
	{ "invis" "eye" "suit" "crystal_player" "invis" "shoe" "teeth" "tongue" }
	{ "brow" "eye" "suit" "gray_player" "hair" "shoe" "teeth" "tongue" }
	{ "invis" "eye" "suit" "gray_player" "invis" "shoe" "teeth" "tongue" }
	{ "invis" "crystal_player" "crystal_player" "crystal_player" "invis" "crystal_player" "crystal_player" "crystal_player" }
}

$includemodel "m_anm.mdl"

$mostlyopaque

$sequence "ragdoll" {
	"pavelpistv.smd"
	activity "ACT_DIERAGDOLL" 1
	fadein 0.2
	fadeout 0.2
	fps 30
}

$collisionjoints "pavelpistv_phys.smd" {
	$mass 90
	$inertia 10
	$damping 0.01
	$rotdamping 1.5
	$rootbone "valvebiped.bip01_pelvis"


	$jointconstrain "ValveBiped.Bip01_Spine2" x limit -48 48 0
	$jointconstrain "ValveBiped.Bip01_Spine2" y limit -25 25 0
	$jointconstrain "ValveBiped.Bip01_Spine2" z limit -25 50 0

	$jointconstrain "ValveBiped.Bip01_R_UpperArm" x limit -39 39 0
	$jointconstrain "ValveBiped.Bip01_R_UpperArm" y limit -79 95 0
	$jointconstrain "ValveBiped.Bip01_R_UpperArm" z limit -93 23 0

	$jointconstrain "ValveBiped.Bip01_L_UpperArm" x limit -30 30 0
	$jointconstrain "ValveBiped.Bip01_L_UpperArm" y limit -95 84 0
	$jointconstrain "ValveBiped.Bip01_L_UpperArm" z limit -86 26 0

	$jointconstrain "ValveBiped.Bip01_L_Forearm" x limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_L_Forearm" y limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_L_Forearm" z limit -149 4 0

	$jointconstrain "ValveBiped.Bip01_L_Hand" x limit -37 37 0
	$jointconstrain "ValveBiped.Bip01_L_Hand" y limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_L_Hand" z limit -57 59 0

	$jointconstrain "ValveBiped.Bip01_R_Forearm" x limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_R_Forearm" y limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_R_Forearm" z limit -149 4 0

	$jointconstrain "ValveBiped.Bip01_R_Hand" x limit -60 60 0
	$jointconstrain "ValveBiped.Bip01_R_Hand" y limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_R_Hand" z limit -57 70 0

	$jointconstrain "ValveBiped.Bip01_R_Thigh" x limit -12 12 0
	$jointconstrain "ValveBiped.Bip01_R_Thigh" y limit -8 75 0
	$jointconstrain "ValveBiped.Bip01_R_Thigh" z limit -97 32 0

	$jointconstrain "ValveBiped.Bip01_R_Calf" x limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_R_Calf" y limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_R_Calf" z limit -12 126 0

	$jointconstrain "ValveBiped.Bip01_Head1" x limit -20 20 0
	$jointconstrain "ValveBiped.Bip01_Head1" y limit -25 25 0
	$jointconstrain "ValveBiped.Bip01_Head1" z limit -13 30 0

	$jointconstrain "ValveBiped.Bip01_L_Thigh" x limit -12 12 0
	$jointconstrain "ValveBiped.Bip01_L_Thigh" y limit -73 6 0
	$jointconstrain "ValveBiped.Bip01_L_Thigh" z limit -93 30 0

	$jointconstrain "ValveBiped.Bip01_L_Calf" x limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_L_Calf" y limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_L_Calf" z limit -8 126 0

	$jointconstrain "ValveBiped.Bip01_L_Foot" x limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_L_Foot" y limit -19 19 0
	$jointconstrain "ValveBiped.Bip01_L_Foot" z limit -15 35 0

	$jointconstrain "ValveBiped.Bip01_R_Foot" x limit 0 0 0
	$jointconstrain "ValveBiped.Bip01_R_Foot" y limit -25 6 0
	$jointconstrain "ValveBiped.Bip01_R_Foot" z limit -15 35 0

	$jointcollide "ValveBiped.Bip01_R_Forearm" "ValveBiped.Bip01_R_Thigh"
	$jointcollide "ValveBiped.Bip01_R_Forearm" "ValveBiped.Bip01_L_Thigh"
	$jointcollide "ValveBiped.Bip01_L_Forearm" "ValveBiped.Bip01_R_Thigh"
	$jointcollide "ValveBiped.Bip01_L_Forearm" "ValveBiped.Bip01_L_Thigh"
	$jointcollide "ValveBiped.Bip01_R_Foot" "ValveBiped.Bip01_L_Calf"
	$jointcollide "ValveBiped.Bip01_L_Foot" "ValveBiped.Bip01_R_Calf"
	$jointcollide "ValveBiped.Bip01_L_Foot" "ValveBiped.Bip01_R_Foot"
	$jointcollide "ValveBiped.Bip01_R_Calf" "ValveBiped.Bip01_L_Calf"
	$jointcollide "ValveBiped.Bip01_R_Thigh" "ValveBiped.Bip01_L_Thigh"
	$jointcollide "ValveBiped.Bip01_R_Forearm" "ValveBiped.Bip01_Spine2"
	$jointcollide "ValveBiped.Bip01_L_Forearm" "ValveBiped.Bip01_Spine2"
	$jointcollide "ValveBiped.Bip01_R_Forearm" "ValveBiped.Bip01_Pelvis"
	$jointcollide "ValveBiped.Bip01_L_Forearm" "ValveBiped.Bip01_Pelvis"
}
