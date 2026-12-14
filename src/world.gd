extends Node3D
var noise=FastNoiseLite.new()
var rng=RandomNumberGenerator.new()
var env=Environment.new()
var sun=DirectionalLight3D.new()
var blocks={}
var grass_cells=[]
var watercenter=Vector2(-51,39)
var waterlevel=-2.4

func setup():
 rng.seed=516614
 noise.seed=116
 noise.frequency=.028
 noise.fractal_octaves=4
 lighting()
 terrain()
 var houses=preload("res://src/realm.gd").new()
 add_child(houses)
 houses.build(self)
 scatter()

func lighting():
 var we=WorldEnvironment.new()
 add_child(we)
 we.environment=env
 env.background_mode=Environment.BG_SKY
 env.sky=Sky.new()
 var m=ShaderMaterial.new()
 m.shader=preload("res://src/sky.gdshader")
 m.set_shader_parameter("pano",load("res://art/land/sky.jpg"))
 var dir=Vector3(-.56,.55,-.61).normalized()
 m.set_shader_parameter("sun",dir)
 env.sky.sky_material=m
 env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
 env.ambient_light_energy=.43
 env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 env.tonemap_exposure=.96
 env.tonemap_white=5.
 env.fog_enabled=true
 env.fog_light_color=Color(.375,.527,.723)
 env.fog_light_energy=.80
 env.fog_sky_affect=.1
 env.fog_density=.00345
 env.fog_sun_scatter=.085
 env.fog_aerial_perspective=.17
 env.glow_enabled=true
 env.glow_intensity=.61
 env.glow_bloom=.01
 env.glow_blend_mode=Environment.GLOW_BLEND_MODE_SOFTLIGHT
 env.ssao_enabled=true
 env.ssao_radius=1.25
 env.ssao_intensity=2.1
 env.ssao_power=1.4
 env.adjustment_enabled=true
 env.adjustment_contrast=1.10
 env.adjustment_saturation=1.03
 add_child(sun)
 sun.look_at(-dir)
 sun.light_energy=2.24
 sun.light_color=Color(1,.943,.84)
 sun.light_angular_distance=.35
 sun.shadow_enabled=true
 sun.shadow_bias=.035
 sun.shadow_normal_bias=.95
 sun.directional_shadow_max_distance=78
 sun.directional_shadow_blend_splits=true

func block(x,z,r):
 var key=Vector2i(floori(x/6.),floori(z/6.))
 var reach=ceili((r+.6)/6.)
 for i in range(-reach,reach+1):
  for j in range(-reach,reach+1):
   var k=key+Vector2i(i,j)
   if not blocks.has(k):blocks[k]=[]
   blocks[k].append(Vector3(x,r,z))

func solve(p,r=.35):
 p.x=clamp(p.x,-91.,91.)
 p.z=clamp(p.z,-69.,94.)
 var q=Vector2(p.x,p.z)
 for b in blocks.get(Vector2i(floori(p.x/6.),floori(p.z/6.)),[]):
  var diff=q-Vector2(b.x,b.z)
  var d=diff.length()
  if d<b.y+r:
   q+=diff.normalized()*(b.y+r-d)
 return Vector3(q.x,h(q.x,q.y),q.y)

func h(x,z):
 var pos=Vector2(x,z)
 var f=1.-smoothstep(13.,29.,pos.distance_to(Vector2(0,-52)))
 var g=smoothstep(24.,36.,z)*(1.-smoothstep(65.,82.,z))*(1.-smoothstep(23.,36.,abs(x)))
 var m=smoothstep(89.,157.,pos.length()+noise.get_noise_2d(x*.6,z*.6)*21.)
 var hills=noise.get_noise_2d(x,z)*4.+noise.get_noise_2d(x*.26,z*.26)*8.
 var base=3.2-z*.065+hills*(.32+.72*smoothstep(7.,43.,abs(x)))
 base=lerp(base,3.2-z*.065,g)
 base=lerp(base,6.5,max(f,1.-smoothstep(1.,8.,max(abs(x)-45.,z+69.))))
 var lake=1.-smoothstep(11.,21.,pos.distance_to(watercenter))
 base=lerp(base,-3.2+hills*.05,lake)
 var dist=pos.length()
 var ridge=39.+noise.get_noise_2d(x*.32,z*.32)*63.+noise.get_noise_2d(x*1.4,z*1.4)*13.+smoothstep(160.,270.,dist)*46.
 # Keep the playable slopes intact. Broader ridge lines progressively replace far noise.
 var crest=24.+noise.get_noise_2d(x*.20+27.,z*.20)*49.+noise.get_noise_2d(x*.6,z*.6)*7.+smoothstep(154.,298.,dist)*44.
 return base+m*lerp(ridge,crest,smoothstep(116.,163.,dist))

func trail(x,z):
 var n=noise.get_noise_2d(x*4.,z*4.)
 var offset=sin(z*.085)*3.*(1.-smoothstep(16.,39.,abs(z)))
 var main=abs(x-offset)
 var side=abs(z-19.+abs(x)*.38+sin(x*.18)*2.)+max(0.,abs(x)-51.)+.63
 var d=min(main,side)
 d=min(d,Vector2(x,z+52).length()-9.)
 return 1.-smoothstep(.78,2.55,d+n*.97)

func tiled_texture(path):
 var tex=load(path)

 var src=tex.get_image()
 if src.has_mipmaps():return tex
 if src.is_compressed():src.decompress()
 src.generate_mipmaps()
 return ImageTexture.create_from_image(src)

func terrain():
 var mat=ShaderMaterial.new()
 mat.shader=preload("res://src/land.gdshader")
 var tex=["grass_ground","rocky_trail","mossy_rock"]
 for i in 3:
  mat.set_shader_parameter(["grass","pathtex","rock"][i],tiled_texture("res://art/land/"+tex[i]+"_Diffuse.jpg"))
  mat.set_shader_parameter(["grasn","pathn","rockn"][i],tiled_texture("res://art/land/"+tex[i]+"_nor_gl.jpg"))
 var coords=[]
 for i in range(-240,241):
  var k=abs(i)
  coords.append(sign(i)*(.6*min(170,k)+max(0,k-170)*3.6))
 var size=coords.size()
 var samples=PackedVector3Array()
 for z in coords:
  for x in coords:
   samples.append(Vector3(x,h(x,z),z))
 # Shared edge samples and normals keep the 24m terrain patches watertight.
 var patch=40
 var indices=PackedInt32Array()
 for j in patch:
  for i in patch:
   var p=i+j*(patch+1)
   indices.append_array(PackedInt32Array([p,p+1,p+patch+2,p,p+patch+2,p+patch+1]))
 for j in range(0,size-1,patch):
  for i in range(0,size-1,patch):
   var v=PackedVector3Array()
   var co=PackedColorArray()
   var norms=PackedVector3Array()
   for y in range(j,j+patch+1):
    for x in range(i,i+patch+1):
     var p=x+y*size
     var point=samples[p]
     var dx=samples[p+int(x<size-1)]-samples[p-int(x>0)]
     var dz=samples[p+size*int(y<size-1)]-samples[p-size*int(y>0)]
     v.append(point)
     norms.append(dz.cross(dx).normalized())
     co.append(Color(trail(point.x,point.z),.52+.45*noise.get_noise_2d(point.x*1.8,point.z*1.8),smoothstep(97.,146.,Vector2(point.x,point.z).length())))
   var arrays=[]
   arrays.resize(Mesh.ARRAY_MAX)
   arrays[Mesh.ARRAY_VERTEX]=v
   arrays[Mesh.ARRAY_NORMAL]=norms
   arrays[Mesh.ARRAY_COLOR]=co
   arrays[Mesh.ARRAY_INDEX]=indices
   var land=MeshInstance3D.new()
   land.mesh=ArrayMesh.new()
   land.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
   land.material_override=mat
   if i<40 or i>=440 or j<40 or j>=440:
    land.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   add_child(land)
 var pond=MeshInstance3D.new()
 pond.mesh=PlaneMesh.new()
 pond.mesh.size=Vector2(36,36)
 var water=ShaderMaterial.new()
 water.shader=preload("res://src/water.gdshader")
 water.set_shader_parameter("ripple",load("res://art/land/mossy_rock_nor_gl.jpg"))
 pond.material_override=water
 pond.position=Vector3(watercenter.x,waterlevel,watercenter.y)
 add_child(pond)

func spatial_groups(mesh,items,cell,far,custom=false,bias=1.0):
 var cells={}
 for t in items:
  var key=Vector2i(floori(t.origin.x/cell),floori(t.origin.z/cell))
  if not cells.has(key):cells[key]=[]
  cells[key].append(t)
 for batch in cells.values():
  group(mesh,batch,far,custom,bias)

func group(mesh,items,far=0.,custom=false,bias=1.0):
 if items.is_empty():return
 var render=MultiMeshInstance3D.new()
 var batch=MultiMesh.new()
 batch.transform_format=MultiMesh.TRANSFORM_3D
 batch.use_custom_data=custom
 batch.mesh=mesh
 batch.instance_count=items.size()
 for i in items.size():
  batch.set_instance_transform(i,items[i])
  if custom:batch.set_instance_custom_data(i,Color(rng.randf_range(.73,1.18),rng.randf_range(.77,1.1),rng.randf_range(.65,1.15)))
 render.multimesh=batch
 render.lod_bias=bias
 if far>0.:
  render.visibility_range_end=far
  render.visibility_range_end_margin=2.
 if far==47. or far==32.:
  render.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  if far==47.:grass_cells.append(render)
 add_child(render)

func at_pos(x,z,s,sink=0.):
 return Transform3D(Basis(Vector3.UP,TAU*rng.randf()).scaled(Vector3.ONE*s),Vector3(x,h(x,z)-sink,z))

func safe(x,z):
 for camp in [Vector2(2.7,76),Vector2(-3.2,23),Vector2(3,-25)]:
  if camp.distance_to(Vector2(x,z))<5.5:return false
 if (abs(x)<26 and z>38 and z<70) or (abs(x)<46 and z< -67):return false
 if Vector2(x,z+52).length()<17 or Vector2(x,z).distance_to(watercenter)<14:return false
 if Vector2(abs(x)-50,z).length()<9 or abs(x)<4.2 or trail(x,z)>.1:return false
 return true

func scatter():
 var flora=preload("res://src/flora.gd").new()
 var rockroot=preload("res://art/land/rock_moss_set_01.gltf").instantiate()
 var fernroot=preload("res://art/land/fern_02.gltf").instantiate()
 var rocks=rockroot.find_children("*","MeshInstance3D",true,false)
 var ferns=fernroot.find_children("*","MeshInstance3D",true,false)
 for i in 3:
  var trees=[]
  for k in [124,45,330][i]:
   var x=rng.randf_range(-135,135)
   var z=rng.randf_range(-117,125)
   if not safe(x,z) or (abs(x)<36 and rng.randf()<.55):continue
   var scale0=rng.randf_range(.62,1.53)
   trees.append(at_pos(x,z,scale0,.13))
   block(x,z,.38*scale0)
  spatial_groups(flora.tree(i),trees,30.,157.,true)
 for r in rocks:
  var box=r.mesh.get_aabb()
  var width=max(box.size.x,box.size.z)
  var pile=[]
  for k in 94:
   var x=rng.randf_range(-111.,111.)
   var z=rng.randf_range(-107.,103.)
   if not safe(x,z):continue
   var rad=pow(rng.randf(),2.3)*2.85+.29
   var b=at_pos(x,z,rad*2./width)
   var c=box.get_center()
   b.origin-=b.basis*Vector3(c.x,c.y-box.size.y*.18,c.z)
   pile.append(b)
   if rad>.54:block(x,z,rad*.76)
  spatial_groups(r.mesh,pile,22.,82.,false,.32)
 for r in ferns:
  var pile=[]
  var width=r.mesh.get_aabb().size.y
  for k in 250:
   var x=rng.randf_range(-96.,96.)
   var z=rng.randf_range(-68.,98.)
   if trail(x,z)>.26 or h(x,z)<waterlevel:continue
   pile.append(at_pos(x,z,rng.randf_range(.26,.84)/max(width,.01),.04))
  spatial_groups(r.mesh,pile,18.,32.,false,.47)
 rockroot.free()
 fernroot.free()
 var herbs=[flora.clutch(0),flora.clutch(1),flora.clutch(2),flora.clutch(3)]
 for i in range(-6,6):
  for j in range(-5,6):
   var batches=[[],[],[],[]]
   for k in 2220:
    var x=(i+rng.randf())*18
    var z=(j+rng.randf())*18
    if trail(x,z)>pow(rng.randf(),.75)*.96 or Vector2(x,z).distance_to(watercenter)<12.:continue
    var n=noise.get_noise_2d(x*3,z*3)
    var id=0
    if n>.23 and rng.randf()<.22:id=1 if n<.43 else 2
    if n< -.38 and rng.randf()<.3:id=3
    var t=at_pos(x,z,rng.randf_range(.74,1.36)*(1.+n*.41),.035)
    batches[id].append(t)
   for k in 4:group(herbs[k],batches[k],47.,true)

