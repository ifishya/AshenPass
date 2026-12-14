extends Node3D
## Roadside hamlet and the closed gate of the Ashen King.
## All dimensions are metres. A building is baked to one mesh with one surface per material.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const STONE := 0
const OAK := 1
const SLATE := 2
const LIME := 3
const IRON := 4
const GOLD := 5
const GLASS := 6
const RUBY := 7
const LAMP := 8
const IVY := 9
const ASSET := "res://art/realm/"

var mats: Array[StandardMaterial3D] = []
var tools := {}
var rnd := RandomNumberGenerator.new()
var land: Node3D
var frame := Transform3D.IDENTITY
var smoke_mat: ShaderMaterial
var banner_mat: ShaderMaterial
var tex_scale := [3.1, 2.18, 2.9, 3.35, 1., 1., 1., 2.5, 1., 1.]

func build(world: Node3D) -> void:
	land = world
	rnd.seed = 24341
	_material("castle_wall_slates", Color("b7b8c3"), Color("84776c"))
	_material("wooden_planks", Color("686468"), Color("53372a"))
	_material("grey_roof_tiles", Color("5d6c7d"), Color("374456"))
	_material("white_plaster_rough_01", Color("d6d2cb"), Color("d9c5ad"))
	_material("", Color("232023"), Color("232023"), 0.7)
	_material("", Color("d3a15c"), Color("d3a15c"), 0.64)
	_material("", Color("191a1c"), Color("191a1c"))
	_material("white_plaster_rough_01", Color("6d1c23"), Color("632827"))
	_material("", Color("fcc376"), Color("fcc376"))
	_material("",Color.WHITE,Color("86928a"))
	mats[IVY].cull_mode = BaseMaterial3D.CULL_DISABLED
	mats[STONE].normal_scale = 0.82
	mats[LAMP].emission_enabled = true
	mats[LAMP].emission = Color("ff9a41")
	mats[LAMP].emission_energy_multiplier = 1.67
	_prepare_fx()
	_house(Vector2(11.4, 61.8), -1.50, 4.25, 3.45, 6.25, true, true)
	_house(Vector2(-10.2, 57), 0.18, 3.1, 3.75, 5.35, false, false)
	_house(Vector2(10.2, 49.5), -0.14, 3.55, 4.3, 5.8, true, true)
	_house(Vector2(-12, 44.8), 1.67, 4, 3.6, 5.8, false, true)
	_house(Vector2(20.1, 57.5), 0.12, 3.3, 4.6, 6.5, false, false)
	_house(Vector2(-20.4, 51), 1.51, 3.6, 3.15, 6.95, false, true)
	_cart(Vector2(-6.85, 64.4), 0.33)
	_fence(Vector2(6.35, 62), Vector2(6.55, 68), 4)
	_fence(Vector2(-7.8, 67.7), Vector2(-14, 66.6), 4)
	_fence(Vector2(-6.2, 44), Vector2(-6.35, 50), 4)
	_fence(Vector2(15.6, 43), Vector2(19, 48), 3)
	_castle()

func _material(asset: String, tint: Color, backup: Color, metal := 0.0) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = backup
	m.roughness = 0.45 if metal > 0.0 else 0.86
	m.metallic = metal
	m.vertex_color_use_as_albedo = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var path := ASSET + asset
	if asset != "" and ResourceLoader.exists(path + "_Diffuse.jpg"):
		m.albedo_color = tint
		m.albedo_texture = load(path + "_Diffuse.jpg")
		if ResourceLoader.exists(path + "_nor_gl.jpg"):
			m.normal_enabled = true
			m.normal_texture = load(path + "_nor_gl.jpg")
			m.normal_scale = 1.18
		if ResourceLoader.exists(path + "_arm.jpg"):
			m.ao_enabled = true
			m.ao_texture = load(path + "_arm.jpg")
			m.roughness_texture = m.ao_texture
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			m.roughness = 1.
			m.ao_light_affect = 0.42
	mats.append(m)

func _flush(label: String) -> void:
	var mesh := ArrayMesh.new()
	for id in tools:
		var tool: SurfaceTool = tools[id]
		tool.index()
		tool.commit(mesh)
	var obj := MeshInstance3D.new()
	obj.name = label
	obj.mesh = mesh
	obj.transform = frame
	add_child(obj)
	tools.clear()
	frame = Transform3D.IDENTITY

func _face(id: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint := Color.WHITE, offset := 0.) -> void:
	# Bottom to top, counterclockwise from the outside. Godot uses clockwise winding.
	var st: SurfaceTool = tools.get(id)
	if not st:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mats[id])
		tools[id] = st
	var tangent := (b - a).normalized()
	var normal := tangent.cross(d - a).normalized()
	var vertical := normal.cross(tangent)
	var s := 1.0 / float(tex_scale[id])
	var anchor := Vector2(offset, 0.)
	var along_grain := id == OAK and c != d and d.distance_squared_to(a)>b.distance_squared_to(a)*1.4
	if along_grain:
		# Align the timber grain to the length of each post instead of the global X axis.
		_face(id,b,c,d,a,tint,offset)
		return
	var t := Plane(tangent, -1.)
	st.set_normal(normal)
	st.set_tangent(t)
	st.set_color(tint)
	st.set_uv(anchor)
	st.add_vertex(a)
	st.set_uv(anchor + Vector2((c-a).dot(tangent), -(c-a).dot(vertical)) * s)
	st.add_vertex(c)
	st.set_uv(anchor + Vector2((b-a).length() * s, 0))
	st.add_vertex(b)
	if c != d:
		st.set_uv(anchor)
		st.add_vertex(a)
		st.set_uv(anchor + Vector2((d-a).dot(tangent), -(d-a).dot(vertical)) * s)
		st.add_vertex(d)
		st.set_uv(anchor + Vector2((c-a).dot(tangent), -(c-a).dot(vertical)) * s)
		st.add_vertex(c)

func _box(id: int, p: Vector3, size: Vector3, basis := Basis.IDENTITY, tint := Color.WHITE) -> void:
	var x := basis.x * size.x * 0.5
	var y := basis.y * size.y * 0.5
	var z := basis.z * size.z * 0.5
	for s in [-1., 1.]:
		var i := float(s)
		_face(id, p+i*(z-x)-y, p+i*(z+x)-y, p+i*(z+x)+y, p+i*(z-x)+y, tint)
		_face(id, p+i*(x+z)-y, p+i*(x-z)-y, p+i*(x-z)+y, p+i*(x+z)+y, tint)
		_face(id, p-x+i*(y+z), p+x+i*(y+z), p+x+i*(y-z), p-x+i*(y-z), tint)

func _beam(id: int, a: Vector3, b: Vector3, w: float, d := 0., out := Z, tint := Color.WHITE) -> void:
	var u := (b-a).normalized()
	if absf(u.dot(out)) > 0.98:
		out = X
	var v := out.cross(u).normalized()
	_box(id, (a+b)*0.5, Vector3(a.distance_to(b), w, d if d > 0.0 else w), Basis(u, v, u.cross(v)), tint)

func _rad(a: float) -> Vector3:
	return Vector3(sin(a), 0, cos(a))

func _drum(id: int, p: Vector3, r: float, top: float, h: float, n: int, tint := Color.WHITE, cap := true) -> void:
	var step := TAU / n
	var du := 2. * r * sin(0.5 * step) / float(tex_scale[id])
	# Align the mortar joints across adjacent faces.
	du = roundf(du * n) / n if du * n > 1. else du
	for i in n:
		var a := _rad((i - 0.5)*step)
		var b := _rad((i + 0.5)*step)
		_face(id,p+r*a,p+r*b,p+Y*h+top*b,p+Y*h+top*a,tint,du*i)
		if cap and top > 0.0:
			_face(id,p+Y*h+top*a,p+Y*h+top*b,p+Y*h,p+Y*h,tint)

func _rect_collider(w: float, d: float) -> void:
	var count_x := ceili(2*w/1.9)
	var count_z := ceili(2*d/1.9)
	for i in range(count_x+1):
		for j in range(count_z+1):
			if i != 0 and i != count_x and j != 0 and j != count_z:
				continue
			var p := frame * Vector3(lerpf(0.95-w, w-0.95, float(i)/count_x), 0., lerpf(0.95-d, d-0.95, float(j)/count_z))
			land.block(p.x, p.z, 1.08)

func _ground(q: Vector2) -> Vector3:
	return Vector3(q.x, land.h(q.x,q.y), q.y)

func _house(q: Vector2, angle: float, w: float, d: float, eave: float, balcony: bool, smoking: bool) -> void:
	var base := _ground(q)
	frame = Transform3D(Basis(Y,angle),base)
	_rect_collider(w,d)
	var peak := eave + w*rnd.randf_range(0.78, 1.16)
	var stain := Color.from_hsv(rnd.randf_range(0.06, 0.12), rnd.randf_range(0.015, 0.095), rnd.randf_range(0.84, 1.0))
	_box(STONE, Y*(-0.28), Vector3(2*w, 6., 2*d))
	_box(LIME, Y*(eave+2.72)*0.5, Vector3(2*w+0.34,eave-2.72,2*d+0.34), Basis.IDENTITY, stain)
	for side in [0,1,2,3]:
		var rot := Basis(Y,side*PI*0.5)
		var p := rot.z*(d if side%2==0 else w)
		var span := (w if side%2==0 else d)
		var x := rot.x
		var out := rot.z
		var facade := p + out*0.17
		_box(OAK, facade+Y*2.77, Vector3(2*span+0.51,0.23,0.24),rot)
		_box(OAK, facade+Y*(eave-0.1), Vector3(2*span+0.53,0.22,0.22),rot)
		if side%2==0:
			_face(LIME,facade-span*x+Y*eave,facade+span*x+Y*eave,facade+Y*peak,facade+Y*peak,stain)
			_window(facade+Y*(eave+0.91),rot,0.68,0.95,false)
			for i in [-3,-2,-1,1,2,3]:
				var offset := span*float(i)*0.25
				_beam(OAK,facade+x*offset+Y*eave,facade+x*offset+Y*lerpf(peak,eave,absf(i)*0.25),0.106,0.125,out)
		for i in 5:
			var xx := (i-2)*span*0.5
			_box(OAK, facade+x*xx+Y*(eave+2.7)*0.5, Vector3(0.154,eave-2.6,0.175),rot)
			_box(OAK, p+x*xx+Y*2.60,Vector3(0.22,0.27,0.79),rot)
			if i==0 or i==4:
				_beam(OAK, facade+x*xx+Y*2.88,facade+x*(xx*0.56)+Y*(eave-0.13), 0.155,0.182,out)
			if i==1 or i==2:
				_window(facade+x*(xx+span*0.25)+Y*(eave+2.9)*0.5,rot,span*0.28,1.41,rnd.randf()<0.3)
		for s in [-1., 1.]:
			_window(p+x*span*0.63*float(s)+Y*1.61,rot,0.74,0.97,false)
		if side == 0:
			_door(p,rot)
			if balcony:
				_porch(p,rot,span-0.3)
			_ivy(p-x*(span-0.41)+Y*2.69+out*0.31,rot,0.85,1.7)
		else:
			_box(STONE,p+Y*0.28,Vector3(span*2+0.23,0.38,0.28),rot)
			if side%2==1:
				_ivy(p+x*(span-0.58)+Y*2.74+out*0.34,rot,1.58,2.25)
	_roof(w,d,eave,peak)
	var chimney := Vector3(0.50*w*rnd.randf_range(0.61,1.16),eave,d*0.45)
	var ch := peak-eave+0.74
	_box(STONE,chimney+Y*(ch-0.4)*0.5,Vector3(0.83,ch+0.4,0.79))
	for i in [0.,-0.39]:
		_box(STONE,chimney+Y*(ch+float(i)),Vector3(1.,0.16,0.96))
	if smoking:
		_smoke(frame*(chimney+Y*(ch+0.08)))
	for i in 3:
		var b := Vector3(-w+0.58+i*0.68,0,d+0.63+0.25*sin(i*4.))
		var pos := frame*b
		b.y = land.h(pos.x,pos.z)-base.y - 0.04
		_barrel(b,rnd.randf_range(0.73,1.05))
		land.block(pos.x,pos.z,0.36)
	_flush("ReeveHouse")

func _window(p: Vector3, rot: Basis, w: float, h: float, lit: bool) -> void:
	var out := rot.z
	var x := rot.x
	_box(IRON,p+out*0.018,Vector3(w+0.08,h+0.04,0.06),rot)
	_box(LAMP if lit else GLASS,p+out*0.06,Vector3(w-0.06,h-0.06,0.035),rot)
	for s in [-0.5,0.,0.5]:
		var i := float(s)
		_box(OAK,p+x*w*i+out*0.092,Vector3(0.045 if i==0 else 0.088,h+0.095,0.127),rot)
		_box(OAK,p+Y*h*i+out*0.096,Vector3(w+0.1,0.046 if i==0 else 0.089,0.13),rot)
	_box(OAK,p-Y*(h*0.5+0.08)+out*0.135,Vector3(w+0.26,0.083,0.34),rot)
	for v in [-0.25,0.25]:
		_box(IRON,p+Y*h*float(v)+out*0.088,Vector3(w,0.019,0.022),rot)

func _door(p: Vector3, rot: Basis) -> void:
	_box(OAK,p+Y*0.63+rot.z*0.088,Vector3(1.48,3.09,0.25),rot,Color("b5a392"))
	_box(OAK,p+Y*2.23+rot.z*0.14,Vector3(1.94,0.23,0.34),rot)
	for i in [-1.,1.]:
		_box(OAK,p+rot.x*0.77*float(i)+Y*0.65+rot.z*0.128,Vector3(0.18,3.16,0.24),rot)
	for i in [0.42,1.72]:
		_box(IRON,p+Y*float(i)+rot.z*0.226,Vector3(1.4,0.09,0.043),rot)
	_box(GOLD,p+Y*1.12+rot.z*0.26+rot.x*0.38,Vector3(0.084,0.15,0.081),rot)
	_box(STONE,p+rot.z*0.24-Y*0.19,Vector3(1.95,0.6,0.83),rot)
	_box(STONE,p+rot.z*0.77-Y*0.36,Vector3(2.04,0.61,0.42),rot)
	var sign_pos := p+rot.x*1.21+Y*2.18
	_box(OAK,sign_pos+rot.z*0.44,Vector3(0.13,0.14,1.12),rot)
	var lamp := sign_pos+rot.z*0.8-Y*0.41
	_box(IRON,lamp,Vector3(0.35,0.51,0.35),rot)
	_box(LAMP,lamp,Vector3(0.365,0.38,0.365),rot)
	_drum(IRON,lamp+Y*0.225,0.32,0.074,0.14,4)
	_drum(IRON,lamp-Y*0.364,0.08,0.24,0.13,4)
	for j in 4:
		_box(IRON,lamp+_rad(j*PI*0.5+PI*0.25)*0.242,Vector3(0.04,0.47,0.04),rot)

func _porch(p: Vector3, rot: Basis, w: float) -> void:
	var out := rot.z
	var n := ceili(w*2./0.35)
	_box(OAK,p+Y*2.72+out*0.9,Vector3(w*2.0,0.18,1.9),rot)
	_box(OAK,p+Y*3.83+out*1.78,Vector3(w*2.0,0.11,0.16),rot)
	for i in n+1:
		var center := p+rot.x*lerpf(-w,w,float(i)/n)
		if i == 0 or i == n or i == n/2:
			_box(OAK,center+out*1.78+Y*1.24,Vector3(0.19,5.22,0.19),rot)
			_beam(OAK,center+out*1.78+Y*1.68,center+out*0.8+Y*2.68,0.14)
			var pos := frame*(center+out*1.78)
			land.block(pos.x,pos.z,0.19)
		else:
			_box(OAK,center+out*1.78+Y*3.28,Vector3(0.079,1.05,0.081),rot)
	for s in [-1,1]:
		var end := p+rot.x*w*float(s)
		_box(OAK,end+out*0.98+Y*3.83,Vector3(0.13,0.11,1.7),rot)
		for i in 4:
			_box(OAK,end+out*(0.42+i*0.34)+Y*3.28,Vector3(0.079,1.05,0.081),rot)

func _roof(w: float,d: float,eave: float,peak: float) -> void:
	var ridge := Y*peak
	for s in [-1.,1.]:
		var i := float(s)
		var e := X*i*(w+0.66) + Y*(eave-0.59*(peak-eave)/w)
		var lip := Z*(d+0.71)*i
		_face(SLATE,e+lip,e-lip,ridge-lip,ridge+lip)
		_face(OAK,e-lip,e+lip,ridge+lip,ridge-lip,Color("968b77"))
		_beam(OAK,e+lip,e-lip,0.225)
		_beam(OAK,ridge+lip,e+lip,0.23)
		_beam(OAK,ridge-lip,e-lip,0.23)
		for j in 12:
			var dz := Z*lerpf(-d-0.4,d+0.4,j/11.0)
			_beam(OAK,e+dz-Y*0.127,lerp(e,ridge,0.28)+dz-Y*0.127,0.14)
	_beam(IRON,ridge+Z*(d+0.8),ridge-Z*(d+0.8),0.22)


func _barrel(p: Vector3, s: float) -> void:
	_drum(OAK,p,0.31*s,0.37*s,0.49*s,12,Color("cfab87"),false)
	_drum(OAK,p+Y*0.49*s,0.37*s,0.31*s,0.48*s,12,Color("cfab87"))
	for y in [0.02,0.24,0.69,0.91]:
		var radius := s*(0.38-absf(y-0.46)*0.119)
		_drum(IRON,p+Y*y*s,radius,radius,0.055*s,12,Color.WHITE,false)

func _cart(q: Vector2, angle: float) -> void:
	frame = Transform3D(Basis(Y,angle),_ground(q))
	land.block(q.x,q.y,0.95)
	_box(OAK,Y*0.76,Vector3(1.35,0.12,2.18))
	_box(IRON,Y*0.68,Vector3(2.21,0.134,0.15))
	_barrel(Vector3(0.14,0.82,-0.43),0.98)
	_box(OAK,Vector3(-0.23,1.21,0.5),Vector3(0.65,0.78,0.82),Basis(Y,0.09),Color("d4bb9b"))
	for sign_ in [-1.,1.]:
		var i := float(sign_)
		for j in 3:
			_box(OAK,X*0.65*i+Y*(0.92+j*0.175),Vector3(0.067,0.154,2.18))
		for z in [-0.87,0.,0.87]:
			_box(OAK,X*0.7*i+Y*1.08+Z*z,Vector3(0.106,0.86,0.126))
		_beam(OAK,X*0.51*i+Z*0.63+Y*0.69,X*0.49*i-Z*2.73+Y*0.18,0.122)
		var p := X*0.92*i+Y*0.68
		for j in 24:
			var a := p+Basis(X,TAU*j/24.)*Y*0.64
			var b := p+Basis(X,TAU*(j+1)/24.)*Y*0.64
			_beam(OAK,a,b,0.082,0.12,X)
			_beam(IRON,lerp(p,a,1.066),lerp(p,b,1.066),0.023,0.127,X)
			if j % 2 == 0:
				_beam(OAK,p,a,0.065,0.057,X)
	_flush("Cart")

func _fence(a: Vector2, b: Vector2, count: int) -> void:
	var prev: Vector3
	for i in count+1:
		var pos := _ground(a.lerp(b,float(i)/count))
		var top := pos+Y*rnd.randf_range(0.91,1.26)+X*rnd.randf_range(-0.09,0.09)
		_beam(OAK,pos-Y*0.32,top,0.15)
		land.block(pos.x,pos.z,0.18)
		if i > 0:
			for height in [0.32,0.77]:
				_beam(OAK,pos+Y*height,prev+Y*height,0.114)
			var mid := (pos+prev)*0.5
			land.block(mid.x,mid.z,0.39)
		prev = pos
	_flush("Fence")

func _castle() -> void:
	var pivot := _ground(Vector2(0,-73.))
	frame = Transform3D(Basis.IDENTITY,pivot)
	# Curtain wall and uneven machicolations.
	_box(STONE,Vector3(0,1.5,-2.25),Vector3(79.,14.,4.45))
	for y in [0.7,7.6,8.36]:
		_box(STONE,Vector3(0,y,-2.25),Vector3(79.2,0.32,4.9), Basis.IDENTITY,Color("c9bfb4"))
	for i in range(-23,24):
		var p := Vector3(i*1.66,8.92,-0.32)
		_box(STONE,p,Vector3(0.91,1.14,0.94))
		_box(STONE,p+Y*0.57,Vector3(1.14,0.16,1.06))
		_box(STONE,p-Y*0.98+Z*0.19,Vector3(0.41,0.8,0.78))
		if i%4 == 0 and i!=0:
			_box(STONE,p-Y*5.98,Vector3(1.28,11.4,2.46))
			_box(STONE,p-Y*7.65,Vector3(1.57,9.,3.12))
			_box(STONE,p-Y*3.19,Vector3(1.77,0.36,3.53))
			_ivy(p-Y*3.21+Z*1.89,Basis.IDENTITY,1.8,4.2)
			land.block(p.x,pivot.z+0.54,0.78)
	for i in range(-21,22):
		land.block(i*1.84,-74.14,1.26)
	for i in range(-10,11):
		land.block(i*3.6,-77.,1.68)
	_archway()
	_flush("KingGate")
	for side in [-1.,1.]:
		var i := float(side)
		for t in [Vector4(7.8,-0.8,3.81,16.8),Vector4(24.,-2.,3.41,13.9),Vector4(38.,-2.,4.8,20.5)]:
			var p := pivot+Vector3(i*t.x,0,t.y)
			_tower(p,t.z,t.w,true, t.x<10. or t.x>30.)
			land.block(p.x,p.z,t.z)
		# Offset the tallest spires so that the silhouette reads through the village.
		_tower(pivot+Vector3(13.*i,1.,-17.),5.,24.-i*3.6,false,true)
		_tower(pivot+Vector3(24.*i,1.,-30.),5.8,23.+i*5.,true,true)
		_tower(pivot+Vector3(32.*i,0.,-18.),3.8,19.,false,true)
		_tower(pivot+Vector3(6.*i,2.,-30.),5.4,30.+i*3.,false,true)
	frame = Transform3D(Basis.IDENTITY,pivot)
	_box(STONE,Vector3(0.,6.,-24.),Vector3(47.,25.,16.))
	_box(STONE,Vector3(0.,8.,-23.),Vector3(23.,30.,17.))
	_flush("InnerKeep")
	_tower(pivot+Vector3(-1.,2.,-42.),9.8,37.,true,true)

func _tower(pos: Vector3, r: float, h: float, elaborate: bool, spire: bool) -> void:
	frame = Transform3D(Basis.IDENTITY,pos)
	var n := 14 if elaborate else 10
	var step := TAU/n
	var surface := cos(step*0.5)*r
	_drum(STONE,-Y*9,r,r,h+9.,n)
	_drum(STONE,-Y*2,r*1.17,r*1.03,4.2,n)
	_drum(STONE,Y*(h-1.3),r,r+0.55,0.77,n)
	_drum(STONE,Y*(h-0.55),r+0.55,r+0.55,0.7,n)
	for f in [0.18,0.56,0.90,1.0]:
		var radius := r + (0.72 if f==1.0 else 0.17)
		_drum(STONE,Y*h*f,radius,radius,0.24,n,Color("c4bbae"))
	for j in n:
		var rot := Basis(Y,step*j)
		var out := rot.z
		var base := out*surface
		var crown := base+Y*h+out*0.41
		var width := 0.52*r*step
		_box(STONE,crown+Y*0.69,Vector3(width,1.35,0.85),rot)
		_box(STONE,crown+Y*1.4,Vector3(width+0.15,0.15,1.06),rot)
		_box(STONE,crown-Y*0.98,Vector3(width*0.67,1.42,0.61),rot)
		if j%2==0:
			_lancet(base+Y*(h*0.71),rot,minf(1.28,r*0.22),h*0.182,elaborate and j%4==2)
			_lancet(base+Y*(h*0.36),rot,0.51,2.1,false)
		if elaborate and (j%4 == 1 or j==n-1):
			var len := minf(h*0.46,9.1)
			var hang := base+Y*(h-2.2)+out*0.27
			_box(GOLD,hang,Vector3(1.83,0.11,0.17),rot)
			var foot := hang-Y*(len+1.07)
			for k in 12:
				var left := hang + rot.x*(k/12.-0.5)*1.48 + out*sin(k*PI*0.5)*0.047
				var right := hang + rot.x*((k+1)/12.-0.5)*1.48 + out*sin((k+1)*PI*0.5)*0.047
				_face(RUBY,left-Y*len,right-Y*len,right,left,Color.WHITE,k*1.48/30.)
				_face(RUBY,foot,right-Y*len,left-Y*len,left-Y*len)
			for s in [-1.,1.]:
				var i := float(s)
				var top := hang + rot.x*0.644*i + out*0.067
				_beam(GOLD,top,top-Y*len,0.041)
				var gem := hang + out*0.084-Y*2.29
				_beam(GOLD,gem+Y*1.02,gem+rot.x*i*0.48,0.082)
				_beam(GOLD,gem-Y*1.02,gem+rot.x*i*0.48,0.082)
	if spire:
		var high := Y*(h+1.78)
		var tip := high+Y*(r*2.56)
		_drum(SLATE,Y*h,r+0.11,r*0.84,1.78,n)
		_drum(SLATE,high,r*0.84,0.13,r*2.56,n)
		for j in n:
			_beam(IRON,high+_rad((j+0.5)*step)*r*0.84,tip,0.12)
		_drum(GOLD,tip-Y*0.82,0.36,0.11,1.04,8)
		_beam(GOLD,tip,tip+Y*2.78,0.091)
		if elaborate:
			_banner(pos+tip+Y*2.65)
	_flush("Spire")

func _lancet(p: Vector3, rot: Basis, w: float, h: float, lit: bool) -> void:
	var x := rot.x*w*0.5
	var top := p+Y*(0.5*h)
	var end := top+Y*w*0.86
	var out := rot.z
	_box(IRON,p+out*0.036,Vector3(w,h,0.12),rot)
	_face(IRON,top-x+out*0.09,top+x+out*0.09,end+out*0.09,end+out*0.09)
	if lit:
		_box(LAMP,p+out*0.102,Vector3(w*0.7,h*0.96,0.04),rot)
		_box(IRON,p+out*0.125,Vector3(0.076,h,0.04),rot)
		_box(IRON,p+out*0.126,Vector3(w,0.082,0.04),rot)
	for s in [-1.,1.]:
		var a := top+x*float(s)
		_beam(STONE,a,a-Y*h,0.154,0.38,out)
		_beam(STONE,a,end,0.189,0.41,out)
	_box(STONE,p-Y*0.5*h,Vector3(w+0.27,0.145,0.42),rot)

func _archway() -> void:
	# Ironbound double door beneath two concentric courses of voussoirs.
	_box(STONE,Vector3(0.,4.,-1.1),Vector3(12.,17.,4.2))
	_box(STONE,Vector3(0.,12.4,-1.1),Vector3(12.66,0.59,4.8))
	_box(STONE,Vector3(0.,13.16,-1.1),Vector3(12.4,0.79,4.6))
	for i in range(-3,4):
		_box(STONE,Vector3(i*1.65,14.01,0.7),Vector3(0.85,1.1,0.95))
		_box(STONE,Vector3(i*1.65,14.52,0.7),Vector3(1.03,0.19,1.03))
	var arch := Vector3(0.,4.7,1.04)
	var r := 2.96
	_box(OAK,arch-Y*3.,Vector3(2.*r,6.,0.12),Basis.IDENTITY,Color("73655c"))
	for j in 24:
		var a := Vector3(cos(PI*j/24.),sin(PI*j/24.),0.)
		var b := Vector3(cos(PI*(j+1)/24.),sin(PI*(j+1)/24.),0.)
		_face(OAK,arch+Z*0.06,arch+a*r+Z*0.06,arch+b*r+Z*0.06,arch+b*r+Z*0.06,Color("73655c"))
		for layer in 2:
			var l := arch+Z*(0.22+0.15*layer)
			var radius := r+0.245+0.55*layer
			_beam(STONE,l+a*radius,l+b*radius,0.53,0.66,Z,Color("beb5a9") if j%2==0 else Color.WHITE)
	for j in range(-7,8):
		var x := j*0.383
		var height := 6.+sqrt(r*r-x*x)
		_box(IRON,arch+Vector3(x,height*0.5-6.,0.121),Vector3(0.071,height,0.115))
	for s in [-1.,1.]:
		var i := float(s)
		for j in 10:
			_box(STONE,arch+Vector3(i*(r+0.46),-0.31-j*0.6,0.26),Vector3(1.01,0.581,1.05))
		for j in 3:
			var p := arch+Vector3(i*1.58,0.42-j*2.18,0.166)
			_box(IRON,p,Vector3(2.82,0.23,0.14))
			for k in range(-3,4):
				_box(GOLD,p+Vector3(k*0.39,0,0.077),Vector3(0.067,0.067,0.057))
		_lancet(Vector3(3.13*i,10.01,1.05),Basis.IDENTITY,1.16,2.66,true)
		land.block(2.86*i,-72.34,1.36)
	land.block(0.,-72.47,1.13)
	var hub := Vector3(0.,10.01,1.28)
	for j in 24:
		var a := Basis(Z,TAU*j/24.)*X
		var b := Basis(Z,TAU*(j+1)/24.)*X
		_face(RUBY,hub,hub+a*1.69,hub+b*1.69,hub+b*1.69)
		_beam(STONE,hub+a*1.93,hub+b*1.93,0.38,0.62)
		_beam(GOLD,hub+a*1.56+Z*0.1,hub+b*1.56+Z*0.1,0.12)
		if j%2==0:
			_beam(GOLD,hub+Z*0.11,hub+Z*0.11+a*1.59,0.085)
	_box(LAMP,hub+Z*0.18,Vector3(0.38,0.38,0.08),Basis(Z,PI*0.25))

func _prepare_fx() -> void:
	smoke_mat = ShaderMaterial.new()
	smoke_mat.shader = Shader.new()
	smoke_mat.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying float fade;
void vertex() {
	vec3 world = MODEL_MATRIX[3].xyz;
	float life = fract(TIME*0.13 + INSTANCE_CUSTOM.x);
	float seed = INSTANCE_CUSTOM.x*156.02;
	float width = 0.51+life*4.1;
	world.x += 2.6*life*life + sin(seed+life*9.0)*0.49*life;
	world.z += life*cos(seed*1.8+life*5.0)*0.7;
	world.y += 5.8*life;
	POSITION = PROJECTION_MATRIX*(VIEW_MATRIX*vec4(world,1.0)+vec4(VERTEX.xy*width,0.,0.));
	fade = (1.0-life)*smoothstep(0.,0.11,life)*0.22;
}
void fragment() {
	float r = length(UV-vec2(.5));
	ALBEDO = vec3(0.74,0.702,0.641);
	ALPHA = fade*(1.-smoothstep(0.02,0.49,r));
}
"""
	banner_mat = ShaderMaterial.new()
	banner_mat.shader = Shader.new()
	banner_mat.shader.code = """
shader_type spatial;
render_mode cull_disabled;
void vertex(){
	float u = UV.x;
	VERTEX.z += u*(0.39*sin(TIME*3.8 - u*9. - MODEL_MATRIX[3].x) + 0.11*sin(u*15.3 - TIME*6.));
	VERTEX.y += 0.12*u*cos(u*7.3-TIME*4.);
	VERTEX.y -= UV.y*u*0.21;
}
void fragment(){
	if (UV.x>1.-(0.5-abs(UV.y-.5))*.57) { discard; }
	ALBEDO = mix(vec3(.12,.009,.011),vec3(.64,.27,.06),float(abs(UV.y-.5)>.435));
	ROUGHNESS = .91;
}
"""

func _smoke(pos: Vector3) -> void:
	var m := QuadMesh.new()
	m.size = Vector2.ONE
	m.material = smoke_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = m
	mm.instance_count = 42
	for i in mm.instance_count:
		mm.set_instance_transform(i,Transform3D.IDENTITY)
		mm.set_instance_custom_data(i,Color(rnd.randf(),0.,0.,0.))
	var stream := MultiMeshInstance3D.new()
	stream.multimesh = mm
	stream.position = pos
	stream.custom_aabb = AABB(Vector3(-4.,-1.,-5.),Vector3(12.,12.,10.))
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream.visibility_range_end = 105.
	add_child(stream)

func _banner(pos: Vector3) -> void:
	var flag := MeshInstance3D.new()
	var cloth := QuadMesh.new()
	cloth.size = Vector2(4.8,1.49)
	cloth.subdivide_width = 16
	cloth.subdivide_depth = 2
	cloth.material = banner_mat
	flag.mesh = cloth
	flag.position = pos + X*2.4 - Y*0.75
	flag.extra_cull_margin = 1.0
	add_child(flag)


func _ivy(start: Vector3, rot: Basis, width: float, drop: float) -> void:
	# Tapered cascades of ivy. Stagger leaves and push the growing tips away from the wall.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(start.x+start.z)*1203.7)
	for i in 9:
		var root := start + rot.x*(i-4)*width*0.125
		var n := maxi(4, int(drop*rng.randf_range(5.5,10.8)*(1.-absf(i-4)*0.131)))
		var scale_leaf := 1.14 if drop>3.0 else 0.89
		for j in n:
			var k := j/float(n)
			root += -Y*0.096 + rot.x*rng.randf_range(-0.064,0.073)
			var anchor := root + rot.z*(0.047+0.05*cos(k*4.)+rng.randf_range(-0.041,0.04))
			for side in [-1.,1.]:
				var hue := Color.from_hsv(rng.randf_range(0.19,0.27),rng.randf_range(0.53,0.78),rng.randf_range(0.12,0.32))
				var r := rng.randf_range(0.081,0.142)*scale_leaf*(1.-0.43*k)
				var axis := (rot.x*float(side)*0.53-Y*0.65+rot.z*rng.randf_range(0.05,0.68)).normalized()*r
				var across := rot.z.cross(axis).normalized()*r*0.66
				var tip := anchor+axis*1.63
				var mid := anchor+axis*0.64+rot.z*0.051
				_face(IVY,tip,mid+across,anchor,mid-across,hue)


