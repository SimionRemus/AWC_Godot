extends BaseSkill

@export var chance_by_level:Array[float]=[0.0,0.03,0.07,0.10]	# index = skill level
@export var fx_time:float=0.4	# seconds the flash lasts

@onready var player = $"../../.." as Player

func roll(level:int)->bool:
	return randf()<chance_by_level[clampi(level,0,chance_by_level.size()-1)]

func play_fx():
	var mesh:MeshInstance3D=player.get_node("Archer_packed/Armature/GeneralSkeleton/Akai")
	var old=mesh.material_overlay
	var mat=StandardMaterial3D.new()
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(1.0,0.85,0.2,0.45)
	mat.emission_enabled=true
	mat.emission=Color(1.0,0.75,0.1)
	mesh.material_overlay=mat
	await get_tree().create_timer(fx_time).timeout
	if is_instance_valid(mesh) and mesh.material_overlay==mat:
		mesh.material_overlay=old
