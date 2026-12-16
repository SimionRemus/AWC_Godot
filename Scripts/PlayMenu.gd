extends Control

@export var main_menu:Control
@onready var ip_to_join = $MarginContainer/VBoxContainer/Join/IP_to_join

@onready var external_ip = $MarginContainer/VBoxContainer/HBoxContainer/External_IP

func _ready():
#	external_ip.text=NetworkManager.external_IP
	pass

func _on_host_game_pressed():
	NetworkManager._on_host_game_pressed()


func _on_join_game_pressed():
	var current_ip=ip_to_join.text.strip_edges()
	if current_ip=="":
		current_ip="127.0.0.1"
	NetworkManager._on_join_game_pressed(current_ip)
	#to do: handle invalid IPs

func _on_return_pressed():
	hide()
	main_menu.show()
	
