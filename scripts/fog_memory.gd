extends RefCounted

var seen:=Image.create(196,166,false,Image.FORMAT_L8)
var texture:=ImageTexture.create_from_image(seen)
var last:=Vector3.INF
var refresh:=0.0

func update(world,player,dt:float):
	refresh-=dt
	if refresh>0:
		return
	refresh=.12
	if last.distance_squared_to(player.position)<.01 and world.tick%3!=0:
		return
	last=player.position
	var eye:Vector3=player.eye()
	for k in 145:
		var direction:=Vector3(cos(k*TAU/145.0),0,sin(k*TAU/145.0))
		var end:Vector3=world.ray(eye,eye+direction*14).get("position",eye+direction*14)
		for i in ceili(eye.distance_to(end)*2.5):
			var p:=eye+direction*i*.4
			var x:=clampi(floori((p.x+22)*2),0,195)
			var y:=clampi(floori((p.z+56)*2),0,165)
			seen.set_pixel(x,y,Color.WHITE)
	texture.update(seen)
	world.sight.set_shader_parameter("memory_map",texture)
