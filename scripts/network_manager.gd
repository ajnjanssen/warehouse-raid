extends Node

const PORT = 27840
var guest := 0
var guest_key := ""
var guest_profile := {}
var ready_guest := false
var running := false
var practice:=0
var last_practice:=""
var pending := {}
var inventory_update:Array=[]
var location := 0
var synced := false
const Armory=preload("res://scripts/armory.gd")
signal notice(message: String)

func _ready():
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(leave)
	multiplayer.server_disconnected.connect(leave)
	multiplayer.peer_disconnected.connect(_lost)

func _lost(id: int):
	if id == guest:
		guest = 0
		ready_guest = false
		notice.emit("Partner disconnected")

func attach(peer: MultiplayerPeer):
	multiplayer.multiplayer_peer = peer

func connect_world(address: String):
	if not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		notice.emit("Disconnect before switching sessions.")
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT,1) if address.is_empty() else peer.create_client(address,PORT)
	if err != OK:
		notice.emit(error_string(err))
		return
	attach(peer)
	notice.emit("Hosting on UDP 27840" if address.is_empty() else "Connecting...")

func leave():
	inventory_update=[]
	pending = {}
	synced=false
	multiplayer.multiplayer_peer.close()
	attach(OfflineMultiplayerPeer.new())
	guest = 0
	ready_guest = false
	running = false
	GameManager.select_world(SaveManager.folder.trim_suffix("/").get_file())
	get_tree().change_scene_to_file("res://scenes/start_screen.tscn")

func _connected():
	var path := "user://operator.id"
	if not FileAccess.file_exists(path):
		var f := FileAccess.open(path,FileAccess.WRITE)
		f.store_string(Crypto.new().generate_random_bytes(16).hex_encode())
		f.close()
	register.rpc_id(1,FileAccess.get_file_as_string(path))

@rpc("any_peer","reliable")
func register(key: String):
	if multiplayer.is_server() and running:
		multiplayer.multiplayer_peer.disconnect_peer(multiplayer.get_remote_sender_id())
		return
	if not multiplayer.is_server() or running or guest != 0 or key.length()!=32 or not key.is_valid_hex_number():
		return
	guest = multiplayer.get_remote_sender_id()
	guest_key = key
	guest_profile = SaveManager.read_player(key)
	if int(guest_profile.get("issue_version",0))<1:
		var own := GameManager.profile()
		GameManager.restore(guest_profile)
		guest_profile = GameManager.profile()
		GameManager.restore(own)
		SaveManager.write_player(key,guest_profile)
	sync_profile.rpc_id(guest,guest_profile,GameManager.station_levels)
	notice.emit("Partner connected")

@rpc("authority","reliable")
func sync_profile(data: Dictionary,stations: Dictionary):
	GameManager.restore(data)
	synced=true
	GameManager.station_levels = stations
	notice.emit("World loaded. Deploy to ready up.")

@rpc("any_peer","reliable")
func ready_up():
	if multiplayer.is_server() and multiplayer.get_remote_sender_id()==guest and not running:
		if Armory.select(guest_profile.gear,guest_profile.kit)<0:
			sync_profile.rpc_id(guest,guest_profile,GameManager.station_levels)
			return
		ready_guest = true
		notice.emit("Partner ready. Deploy together.")

func launch(map:int,mode:=0):
	if running:
		return
	if Armory.select(GameManager.prepared_inventory.slots,GameManager.selected_loadout)<0:
		notice.emit("Equip a weapon and matching ammunition first.")
		return
	if not multiplayer.is_server() and not synced:
		notice.emit("Waiting for your world profile.")
		return
	if not multiplayer.is_server():
		ready_up.rpc_id(1)
		notice.emit("Ready. Waiting for host.")
		return
	if guest and not ready_guest:
		notice.emit("Waiting for partner to ready up.")
		return
	location = map
	pending = GameManager.profile()
	if mode in [1,2] and multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		practice=mode
		running=true
		get_tree().change_scene_to_file("res://scenes/raid_3d.tscn")
		return
	if guest:
		var escrow := guest_profile.duplicate(true)
		escrow.gear = GameManager.safe_contents(guest_profile.gear)
		SaveManager.write_player(guest_key,escrow)
		begin.rpc_id(guest,map,guest_profile)
	begin(map,pending)

@rpc("authority","reliable")
func begin(map: int,data: Dictionary):
	inventory_update=[]
	location = map
	running = true
	GameManager.restore(data)
	GameManager.deploy()
	get_tree().change_scene_to_file("res://scenes/raid_3d.tscn")

@rpc("any_peer","unreliable_ordered")
func controls(move: Vector2,aim: Vector3,flags: int):
	var scene := get_tree().current_scene
	if multiplayer.is_server() and multiplayer.get_remote_sender_id()==guest and scene and scene.has_method("control") and move.is_finite() and aim.is_finite():
		scene.control(guest,move.limit_length(),aim,flags)

@rpc("any_peer","reliable")
func order(action: String,a: int,b: int,rotated: bool):
	var scene := get_tree().current_scene
	if multiplayer.is_server() and multiplayer.get_remote_sender_id()==guest and scene and scene.has_method("command"):
		scene.command(guest,action,a,b,rotated)

# Send authoritative inventory on change. Missing a movement packet must
# never hide a completed loot transfer or consume ammunition twice.
@rpc("authority","reliable")
func equipment(gear:Array,container:int,contents:Array):
	if running:
		inventory_update=[gear,container,contents]

@rpc("authority","unreliable_ordered")
func frame(packet:PackedByteArray,raw_size:int):
	var scene:=get_tree().current_scene
	if raw_size<=0 or raw_size>262144 or not scene or not scene.has_method("render_state"):
		return
	var state=bytes_to_var(packet.decompress(raw_size,FileAccess.COMPRESSION_DEFLATE))
	if state is Dictionary:
		if not inventory_update.is_empty():
			scene.received_gear=inventory_update[0]
			scene.received_container=inventory_update[1]
			scene.received_loot=inventory_update[2]
			inventory_update=[]
		scene.render_state(state)

@rpc("authority","reliable")
func finish(data: Dictionary):
	inventory_update=[]
	if practice:
		last_practice="Practice   /   %d kills   ·   %d shots    /    Gear restored, no loot saved."%[data.report.kills,data.report.shots]
		practice=0
		pending={}
		running=false
		get_tree().change_scene_to_file("res://scenes/start_screen.tscn")
		return
	pending={}
	running = false
	ready_guest = false
	GameManager.restore(data)
	GameManager.save_state()
	get_tree().change_scene_to_file("res://scenes/start_screen.tscn")


func mirror(op:String,x:="",y:="",i:=-1,j:=-1,r:=false):
	if not multiplayer.is_server():
		lobby_order.rpc_id(1,op,x,y,i,j,r)

@rpc("any_peer","reliable")
func lobby_order(op:String,x:String,y:String,i:int,j:int,r:bool):
	if not multiplayer.is_server() or running or guest==0 or multiplayer.get_remote_sender_id()!=guest:
		return
	var own:=GameManager.profile()
	GameManager.editing_guest=true
	GameManager.restore(guest_profile)
	match op:
		"prepare":GameManager.prepare_kit(x)
		"recover":GameManager.recover()
		"kit":
			if GameManager.LOADOUTS.has(x):
				GameManager.selected_loadout=x
		"accept":GameManager.accept_quest(x)
		"turn":GameManager.turn_in_quest(x)
		"buy":GameManager.buy_from_trader(x,y)
		"sell":GameManager.sell_to_trader(x,i)
		"upgrade":GameManager.upgrade_station(x)
		"craft":GameManager.craft_item(x,y)
		"grid":
			if x in ["use","unload"]:
				preload("res://scripts/field_grid.gd").bench(GameManager.prepared_inventory.slots,GameManager.stash.slots,x,i)
			else:
				preload("res://scripts/field_grid.gd").transfer(GameManager.prepared_inventory.slots,GameManager.stash.slots,x,i,j,r)
	guest_profile=GameManager.profile()
	ready_guest=false
	GameManager.restore(own)
	GameManager.editing_guest=false
	SaveManager.write_player(guest_key,guest_profile)
	SaveManager.save_world()
	var scene=get_tree().current_scene
	if scene and scene.has_method("_refresh_equipment"):
		scene._refresh_equipment()