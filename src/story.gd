extends Node3D
# Three short, optional encounters in the valley.
var points=[]
var found=0
var game
var dusk=false
var lanterns=[]
const LORE=[
 "渡口遗信　·　这里没有东瀛。带刀的异客，莫让灰冠王敲响第三声。",
 "湖畔断碣　·　先王铸钟镇住裂隙，将两枚钟印托付给东西哨所。",
 "残破剑谱　·　钟声之间，静听一息。临身弹反，可破王甲。"
]
func setup(g):
 game=g
 for v in [Vector2(-3.7,61),Vector2(-34,33),Vector2(6.1,-15)]:
  var pos=game.world.solve(game.ground(v.x,v.y),.68)
  var stone=Node3D.new()
  add_child(stone)
  stone.position=pos
  var slate=StandardMaterial3D.new()
  slate.albedo_texture=load("res://art/realm/castle_wall_slates_Diffuse.jpg")
  slate.albedo_color=Color(.39,.41,.46)
  for i in 4:
   var box=BoxMesh.new()
   box.size=[Vector3(1.,.41,.77),Vector3(.68,1.24,.39),Vector3(.81,.1,.49),Vector3(.58,.13,.46)][i]
   game.fx.mesh(stone,box,slate,Vector3.UP*[.01,.71,1.28,1.36][i])
  var gold=game.fx.mat(Color(.87,.57,.15),1.68)
  for side in [1,-1]:
   for j in 2:
    var line=BoxMesh.new()
    line.size=Vector3(.021,.357,.018)
    var n=game.fx.mesh(stone,line,gold,Vector3(side*.086,.78+.15*(1-j*2),.21))
    n.rotation.z=(1-j*2)*side*.5
  var gem=game.fx.sphere(pos+Vector3.UP*1.76,.091,game.fx.AMBER)
  points.append([pos,gem])
 for z in [67.,53.,40.,17.,-16.,-33.]:
  for side in [-1.,1.]:
   var x=side*3.6
   var pos=game.ground(x,z)
   var light=OmniLight3D.new()
   light.omni_range=6.
   light.light_color=Color("ff8736")
   light.light_energy=1.68
   light.position=pos+Vector3.UP*1.46
   add_child(light)
   lanterns.append(light)
   var metal=StandardMaterial3D.new()
   metal.albedo_color=Color("382926")
   metal.metallic=.56
   for i in 5:
    var pillar=CylinderMesh.new()
    pillar.radial_segments=6
    pillar.top_radius=[.16,.043,.16,.126,.045][i]
    pillar.bottom_radius=[.23,.072,.09,.094,.198][i]
    pillar.height=[.38,1.1,.08,.305,.17][i]
    var m=metal if i!=3 else game.fx.mat(Color("ffc76e"),1.7)
    game.fx.mesh(self,pillar,m,pos+Vector3.UP*[.08,.76,1.32,1.51,1.73][i])
   game.world.block(x,z,.12)
 for point in points:game.world.block(point[0].x,point[0].z,.34)
 refresh()

func refresh():
 for i in points.size():points[i][1].visible=(found&(1<<i))==0
 for light in lanterns:light.visible=dusk
 var sun=game.world.sun
 var env=game.world.env
 var dir=Vector3(-.56,.55,-.61).normalized()
 if dusk:dir=Vector3(-.44,.18,-.85).normalized()
 sun.look_at(-dir)
 sun.light_energy=1.52 if dusk else 2.24
 sun.light_color=Color("ff9b54") if dusk else Color(1,.943,.84)
 env.sky.sky_material.set_shader_parameter("sun",dir)
 env.sky.sky_material.set_shader_parameter("dusk",1. if dusk else 0.)
 env.ambient_light_energy=.52 if dusk else .43
 env.fog_light_color=Color("c37b68") if dusk else Color(.375,.527,.723)
 env.fog_density=.0045 if dusk else .00345
 env.glow_bloom=.08 if dusk else .01

func read_note(use):
 for i in points.size():
  if game.p.distance_to(points[i][0])>2.72:continue
  game.prompt="X　读碑　·　"+["渡口遗信","湖畔断碣","残破剑谱"][i]
  if use:
   game.notice(LORE[i],6.3)
   if not (found&(1<<i)):
    found|=1<<i
    game.fx.burst(points[i][0]+Vector3.UP*1.6,game.fx.AMBER,22,2.)
    game.sound.cue("rest")
    game.money+=20
    if found==7:game.flasks+=1
    refresh()
    game.save_game()
  return true
 return false

func tick(t):
 for i in points.size():
  points[i][1].position.y=points[i][0].y+1.77+sin(t*2+i)*.084
 for i in lanterns.size():
  if dusk:lanterns[i].light_energy=1.88+.2*sin(t*6.4+i)+.12*cos(t*8.53+i)
