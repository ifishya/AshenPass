extends Node3D
const ICE=Color(.19,.81,1)
const AMBER=Color(1,.48,.13)
const CRIMSON=Color(1,.047,.022)
var trail_mesh=ImmediateMesh.new()
var path=[]
var materials={}
var markers=[]

var timer=0.
var sparks=[]
var trail_material

func mat(col,energy=2.):
 var key=str(col)+str(energy)
 if materials.has(key):return materials[key]
 var m=StandardMaterial3D.new()
 m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 m.albedo_color=col*energy
 m.albedo_color.a=1
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 if energy>1.:
  m.emission_enabled=true
  m.emission=col
  m.emission_energy_multiplier=energy
 materials[key]=m
 return m

func mesh(par,geometry,material,pos):
 var n=MeshInstance3D.new()
 n.mesh=geometry
 n.material_override=material
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 par.add_child(n)
 n.position=pos
 return n

func _ready():
 trail_material=StandardMaterial3D.new()
 trail_material.vertex_color_use_as_albedo=true
 trail_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 trail_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 trail_material.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
 trail_material.cull_mode=BaseMaterial3D.CULL_DISABLED
 mesh(self,trail_mesh,trail_material,Vector3.ZERO)

func trail(dt,jin,active):
 for row in path:row[2]-=dt
 while path and path[0][2]<=0:path.pop_front()
 if active:path.append([jin.guard.global_position,jin.tip.global_position,.126])
 trail_mesh.clear_surfaces()
 if path.size()<2:return
 trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
 for row in path:
  var a=clamp(row[2]*7.,0.,1.)
  trail_mesh.surface_set_color(Color(.045,.44,1.,.025*a))
  trail_mesh.surface_add_vertex(row[0])
  trail_mesh.surface_set_color(Color(.34,.93,1.,.97*a))
  trail_mesh.surface_add_vertex(row[1])
 trail_mesh.surface_end()

func sphere(p,r,co):
 var m=SphereMesh.new()
 m.radius=r
 m.height=r*2.
 m.radial_segments=10
 m.rings=5
 return mesh(self,m,mat(co,3.),p)

func ray(a,b,co,thick=.035,lifetime=.19):
 var cube=BoxMesh.new()
 cube.size=Vector3(thick,thick,a.distance_to(b))
 var n=mesh(self,cube,mat(co,3.),(a+b)*.5)
 if (a-b).length()>.001:n.look_at(b,Vector3.RIGHT if abs((b-a).normalized().y)>.9 else Vector3.UP)
 var tw=create_tween()
 tw.tween_property(n,"scale",Vector3(.001,.001,.92),lifetime)
 tw.tween_callback(n.queue_free)

func burst(p,co,count=16,v=4.):
 var m=SphereMesh.new()
 m.radius=.018
 m.height=.16
 m.radial_segments=5
 m.rings=2
 for i in count:
  var n=mesh(self,m,mat(co,3.),p)
  var velocity=Vector3(randf_range(-1.,1.),randf_range(-.2,1.5),randf_range(-1.,1.)).normalized()*randf_range(v*.36,v)
  n.quaternion=Quaternion(Vector3.UP,velocity.normalized())
  sparks.append([n,velocity,randf_range(.22,.58)])

func wave(at,r,co,sec=.44):
 var tor=TorusMesh.new()
 tor.outer_radius=r
 tor.inner_radius=r*.965
 tor.rings=64
 tor.ring_segments=6
 var n=mesh(self,tor,mat(co,2.),at+Vector3.UP*.24)
 n.scale=Vector3(.08,.94,.08)
 var tw=create_tween()
 tw.tween_property(n,"scale",Vector3(1,.1,1),sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 tw.tween_callback(n.queue_free)

func shrine(at,type):
 var holder=Node3D.new()
 add_child(holder)
 holder.position=at
 var co=[AMBER,ICE,Color(.29,1.,.61)][type]
 var metal=StandardMaterial3D.new()
 metal.albedo_color=Color("453534")
 metal.metallic=.56
 metal.roughness=.5
 var gold=StandardMaterial3D.new()
 gold.albedo_color=Color("c69355")
 gold.metallic=.75
 var stone=StandardMaterial3D.new()
 stone.albedo_texture=load("res://art/land/mossy_rock_Diffuse.jpg")
 for i in 4:
  var drum=CylinderMesh.new()
  drum.radial_segments=8
  drum.top_radius=[.82,.62,.42,.57][i]
  drum.bottom_radius=drum.top_radius+.06
  drum.height=[.37,.15,.35,.1][i]
  mesh(holder,drum,[stone,gold,metal,gold][i],Vector3.UP*[-.06,.19,.43,.63][i])
 var hoop=Node3D.new()
 holder.add_child(hoop)
 hoop.position.y=1.32
 for i in 3:
  var tor=TorusMesh.new()
  tor.outer_radius=.54-i*.093
  tor.inner_radius=tor.outer_radius-(.047 if i!=1 else .014)
  tor.rings=48
  tor.ring_segments=6
  var ring=mesh(hoop,tor,gold if i==0 else mat(co),Vector3.ZERO)
  ring.rotation=Vector3(PI/2 if i<2 else .3,0,0)
 var gem=SphereMesh.new()
 gem.radial_segments=5
 gem.rings=1
 gem.radius=.11
 gem.height=.56
 mesh(hoop,gem,mat(co,4.),Vector3.ZERO)
 var light=OmniLight3D.new()
 light.light_color=co
 light.omni_range=4.
 light.light_energy=2.
 hoop.add_child(light)
 markers.append(hoop)
 return holder

func tick(dt):
 timer+=dt
 for obj in markers:
  if not is_instance_valid(obj):continue
  obj.rotation.y+=dt*.83
  obj.position.y=1.38+sin(timer*2.)*.078
  obj.get_child(2).rotation.x+=dt
  if randf()<dt*3 and obj.is_visible_in_tree():
   burst(obj.global_position,ICE,1,1.)
 for i in range(sparks.size()-1,-1,-1):
  var a=sparks[i]
  a[1].y-=dt*8.
  a[0].position+=a[1]*dt
  a[2]-=dt
  a[0].scale=Vector3.ONE*clamp(a[2]*4.,.001,1.)
  if a[2]<=0:
   a[0].queue_free()
   sparks.remove_at(i)

func constellation(at):
 var geometry=PrismMesh.new()
 geometry.size=Vector3(.133,1.21,.051)
 for i in 14:
  var dir=Vector3.FORWARD.rotated(Vector3.UP,TAU*i/14.)
  var from=at+dir*2.6+Vector3.UP*(2.44+sin(i*1.2)*.4)
  var root=Node3D.new()
  add_child(root)
  root.position=from
  root.quaternion=Quaternion(Vector3.UP,(dir*.52-Vector3.UP).normalized())
  mesh(root,geometry,mat(ICE,2.8),Vector3.UP*.56)
  var bar=BoxMesh.new()
  bar.size=Vector3(.265,.023,.032)
  mesh(root,bar,mat(Color.WHITE,2.),Vector3.ZERO)
  var grip=BoxMesh.new()
  grip.size=Vector3(.046,.27,.045)
  mesh(root,grip,mat(ICE,1.6),Vector3.DOWN*.12)
  root.scale=Vector3.ONE*.05
  var tween=create_tween()
  tween.tween_property(root,"scale",Vector3.ONE,.14+i*.007)
  tween.tween_property(root,"position",at+dir*4.3,.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
  tween.tween_property(root,"scale",Vector3.ONE*.02,.18)
  tween.tween_callback(root.queue_free)

func danger(at,seconds):
 for j in 2:
  var ring=TorusMesh.new()
  ring.outer_radius=5.7
  ring.inner_radius=5.64 if j==0 else 5.56
  ring.rings=96
  ring.ring_segments=6
  var n=mesh(self,ring,mat(CRIMSON,2.4),at+Vector3.UP*.13)
  var tween=create_tween()
  if j==1:
   n.scale=Vector3(.13,1.,.13)
   tween.tween_property(n,"scale",Vector3.ONE,seconds)
  else:tween.tween_interval(seconds)
  tween.tween_callback(n.queue_free)

func barrier(at):
 var holder=Node3D.new()
 add_child(holder)
 holder.position=at
 var color=Color(.09,.51,.87)
 var glyph=mat(color,1.7)
 for i in 3:
  var hoop=TorusMesh.new()
  hoop.outer_radius=2.73-i*.05
  hoop.inner_radius=hoop.outer_radius-.019
  hoop.rings=96
  hoop.ring_segments=4
  var n=mesh(holder,hoop,glyph,Vector3.UP*(.11 if i==0 else 1.56))
  if i>0:n.rotation=Vector3(.47,0,.49*(1 if i==1 else -1))
 for i in 18:
  var diamond=SphereMesh.new()
  diamond.radial_segments=4
  diamond.rings=1
  diamond.radius=.074
  diamond.height=.36 if i%3==0 else .19
  var d=Vector3.FORWARD.rotated(Vector3.UP,TAU*i/18)
  mesh(holder,diamond,glyph,d*2.63+Vector3.UP*1.55)
 return holder
