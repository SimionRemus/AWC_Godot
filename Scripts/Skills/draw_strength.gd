extends BaseSkill

@export var mult_by_level:Array[float]=[1.0,1.5,2.0,2.5]	# index = skill level

func get_mult(level:int)->float:
	return mult_by_level[clampi(level,0,mult_by_level.size()-1)]
