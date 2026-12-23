extends Node

### Steam stuff
var steam_ok:bool=false
var skip_steam:bool=true #DEBUG ONLY
###
var peer = ENetMultiplayerPeer.new()
var game_tag:String=ProjectSettings.get_setting("application/config/name")

@export var playerScene: PackedScene
signal disable_ui()
signal instance_player(player_node)
signal server_lost()
@export var PORT:int=12121
@export var external_IP:String

func _ready():
	playerScene=preload("res://Scenes/player.tscn")
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	if OS.get_cmdline_user_args().has("nosteam") or skip_steam: # TEMP (agent): skip Steam in headless stress tests, remove after
		print("Steam skipped (nosteam)")
		return

	### Steam stuff
	var r=Steam.steamInitEx(480,false)
	print("Steam init: ",r)
	steam_ok=(r["status"]==0)
	if steam_ok:
		Steam.join_requested.connect(_on_join_requested)
		Steam.lobby_joined.connect(_on_lobby_joined)


func _process(_delta):
	if steam_ok:
		Steam.run_callbacks()

func host_local():
	peer.create_server(PORT)
	multiplayer.multiplayer_peer=peer
	multiplayer.peer_connected.connect(add_player)
	multiplayer.peer_disconnected.connect(remove_player)
	add_player()
#	cam.current = false
#	ui.visible = false
	emit_signal("disable_ui")
	
func host_steam():
	Steam.lobby_created.connect(_on_lobby_created, CONNECT_ONE_SHOT)
	Steam.createLobby(Steam.LOBBY_TYPE_FRIENDS_ONLY, 8)

func _on_lobby_created(result, lobby_id):
	if result != Steam.RESULT_OK:
		print("Steam lobby failed: ", result)
		return
	Steam.setLobbyData(lobby_id, "game", game_tag)
	var steam_peer = SteamMultiplayerPeer.new()
	var err = steam_peer.host_with_lobby(lobby_id)
	print("Steam lobby ", lobby_id, " host_with_lobby: ", err)
	if err != OK:
		return
	multiplayer.multiplayer_peer = steam_peer
	multiplayer.peer_connected.connect(add_player)
	multiplayer.peer_disconnected.connect(remove_player)
	add_player()
	emit_signal("disable_ui")

func _on_join_requested(lobby_id, steam_id):
	print("Steam invite from ", Steam.getFriendPersonaName(steam_id), " lobby ", lobby_id)
	Steam.joinLobby(lobby_id)

func _on_lobby_joined(lobby_id, _permissions, _locked, response):
	if Steam.getLobbyOwner(lobby_id) == Steam.getSteamID():
		return
	if response != Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		print("Steam lobby join failed: ", response)
		return
	if Steam.getLobbyData(lobby_id, "game") != game_tag:
		print("Not an "+game_tag+" lobby, leaving")
		Steam.leaveLobby(lobby_id)
		return
	var steam_peer = SteamMultiplayerPeer.new()
	var err = steam_peer.connect_to_lobby(lobby_id)
	print("Steam connect_to_lobby: ", err)
	if err != OK:
		return
	multiplayer.multiplayer_peer = steam_peer
	emit_signal("disable_ui")


	
func join_local(ip="127.0.0.1"):
	# print_debug(ip)
	peer.create_client(str(ip),PORT)
	multiplayer.multiplayer_peer=peer
#	cam.current = false
#	ui.visible = false
	emit_signal("disable_ui")

func add_player(id=1):
	var player=playerScene.instantiate()
	player.name=str(id)
#	call_deferred("add_child",player)
	emit_signal("instance_player",player)

func remove_player(id):
	var p=get_node_or_null("/root/World/"+str(id))
	if p:
		p.queue_free()

func _on_server_disconnected():
	print("host lost")
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	peer=ENetMultiplayerPeer.new()
	for p in get_tree().get_nodes_in_group("Players"):
		p.queue_free()
	server_lost.emit()
