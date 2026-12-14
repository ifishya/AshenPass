extends Node3D
## Three orders of the Ash Court. One cached, single-surface mesh per joint.
## Local -Z is forward. The encounter driver owns movement and hit timing.

@export_range(0, 2) var kind: int = 0

const IRON = 0
const STEEL = 1
const GOLD = 2
const BRASS = 3
const BLACK = 4
const HIDE = 5
const RED = 6
const LINING = 7
const VELVET = 8
const SILK = 9
const FIRE = 10
const RIME = 11
const EDGE = 12
const SWATCH = [
	"28303c","586473","e0af62","987240","0c0e15","472c23","862332",
	"481527","202338","444365","ff6127","69edff","c3ced5"
]
const METAL = [.62,.78,.72,.61,.05,.0,.0,.0,.0,.08,.03,.03,.87]
static var _meshes: Dictionary = {}
static var _material: ShaderMaterial
static var _palette: Array[Color] = []

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _color := PackedColorArray()
var _king := false
var _mage := false
var _gem := FIRE
var _cloth := RED
var _phase := 0.0
var _step := 0.0
var _motion := 0.0
var _height := 1.0
var _pelvis: Node3D
var _chest: Node3D
var _skull: Node3D
var _train: Node3D
var _upper: Array[Node3D] = []
var _elbow: Array[Node3D] = []
var _palm: Array[Node3D] = []
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _halo: Node3D

func _ready() -> void:
	_king = kind == 2
	_mage = kind == 1
	_gem = RIME if _mage else FIRE
	_cloth = VELVET if _mage else RED
	_height = 1.385 if _king else 1.0
	_phase = float(get_instance_id() % 107) * .31
	_step = _phase
	if _material == null:
		_forge()
	var mount := Node3D.new()
	add_child(mount)
	mount.scale = Vector3.ONE * _height
	_pelvis = _part(mount,"waist",Vector3(0,.966,0),_waist)
	_chest = _part(_pelvis,"torso",Vector3(0,.212,0),_breastplate)
	_skull = _part(_chest,"head",Vector3(0,.432,-.026),_head)
	_train = _part(_chest,"mantle",Vector3(0,.406,.097),_cape)
	for s in [-1,1]:
		if not _mage:
			var hip := _part(_pelvis,"hip%d" % s,Vector3(.128*s,-.031,0),_thigh.bind(s))
			_hips.append(hip)
			var knee := _part(hip,"knee%d" % s,Vector3(0,-.427,0),_boot.bind(s))
			_knees.append(knee)
			_feet.append(_part(knee,"foot%d" % s,Vector3(0,-.411,0),_foot))
		var arm := _part(_chest,"arm%d" % s,Vector3((.315 if _king else .288)*s,.371,0),_arm.bind(s))
		var elbow := _part(arm,"elbow%d" % s,Vector3(0,-.324,0),_vambrace.bind(s))
		var fist := _part(elbow,"hand%d" % s,Vector3(0,-.354,0),_fist.bind(s))
		_upper.append(arm)
		_elbow.append(elbow)
		_palm.append(fist)
	if _mage:
		_halo = _part(_palm[1],"astrolabe",Vector3(0,1.085,0),_astrolabe)
	pose(0,0,"",0)

func _forge() -> void:
	for tint in SWATCH:
		_palette.append(Color(tint).srgb_to_linear())
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
varying vec3 pos;
void vertex() {
	pos = VERTEX;
	float wind = max(COLOR.a-.001, 0.0);
	if (wind > .0) {
		float t = TIME*2.9 + MODEL_MATRIX[3].x + pos.y*3.0;
		VERTEX.x += wind*.092*sin(t);
		VERTEX.z += wind*(.08*sin(t*1.2+pos.x*6.0)+.034*cos(t*2.0));
	}
}
float grain(vec3 p) {
	p = fract(p*vec3(.1031,.11369,.13787));
	p += dot(p,p.zyx+19.19);
	return fract((p.x+p.y)*p.z);
}
void fragment() {
	vec3 p = pos*131.;
	float grit = grain(floor(p))-.5;
	float fading = 1.-smoothstep(.4,1.55,length(fwidth(p)));
	float satin = sin(pos.y*139.+sin(pos.x*38.))*sin(pos.z*81.+pos.x*72.);
	ALBEDO = COLOR.rgb*(1.0 + .16*grit*fading + .066*satin);
	METALLIC = mod(UV.x,2.);
	if (UV.x > 1.5) {
		// The court's split-diamond sigil follows the folds of the train.
		vec2 a = abs(vec2(pos.x-.012*cos(7.*pos.x),pos.y+.458));
		float d = a.x + a.y*.59;
		float border = abs(d-.147)-.007;
		float split = abs(d-.068)-.011;
		float stem = max(a.x-.009,a.y-.359);
		float rays = max(abs(a.x-.097+.584*a.y)-.01,.042-a.x);
		float filigree = min(min(border,split),min(stem,rays));
		float mask = 1.-smoothstep(-.002,.002+fwidth(filigree),filigree);
		ALBEDO = mix(ALBEDO,vec3(.48,.262,.078)*(.91+.32*grit),mask);
		METALLIC = mix(METALLIC,.31,mask);
	}
	ROUGHNESS = clamp(.84-METALLIC*.62+.107*grit*fading+.053*satin, .24, .93);
	EMISSION = COLOR.rgb*UV.y*(1.1+.18*sin(TIME*4.1));
}
"""
	_material = ShaderMaterial.new()
	_material.shader = shader

func _part(base: Node3D, label: String, center: Vector3, maker: Callable) -> Node3D:
	var key := str(kind) + label
	var joint := MeshInstance3D.new()
	joint.name = label
	base.add_child(joint)
	joint.position = center
	if not _meshes.has(key):
		maker.call()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _v
		arrays[Mesh.ARRAY_NORMAL] = _n
		arrays[Mesh.ARRAY_TEX_UV] = _uv
		arrays[Mesh.ARRAY_COLOR] = _color
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(0,_material)
		_meshes[key] = mesh
		_v = PackedVector3Array()
		_n = PackedVector3Array()
		_uv = PackedVector2Array()
		_color = PackedColorArray()
	joint.mesh = _meshes[key]
	return joint

func _point(p: Vector3, normal: Vector3, tint: int, wind: float) -> void:
	_v.push_back(p)
	_n.push_back(normal)
	var c := _palette[tint]
	c.a = wind
	_color.push_back(c)
	_uv.push_back(Vector2(METAL[tint]+(2.0 if wind>0.0 else 0.0),3.6 if tint == RIME or tint == FIRE else 0.0))

func _tri(a: Vector3,b: Vector3,c: Vector3,tint: int,outward: Vector3,wind := false) -> void:
	var n := (c-a).cross(b-a)
	if n.length_squared() < 1.0e-16:
		return
	if n.dot(outward) < 0.0:
		var swap := b
		b = c
		c = swap
		n = -n
	n = n.normalized()
	_point(a,n,tint,.0001+smoothstep(.18,1.41,-a.y) if wind else 0.0)
	_point(b,n,tint,.0001+smoothstep(.18,1.41,-b.y) if wind else 0.0)
	_point(c,n,tint,.0001+smoothstep(.18,1.41,-c.y) if wind else 0.0)

func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: int,normal: Vector3,wind := false) -> void:
	_tri(a,b,c,tint,normal,wind)
	_tri(a,c,d,tint,normal,wind)

# Rings use [height, radius_x, radius_z, center_z, center_x]. The optional
# channels shift a contour toward the toe, face or back of the hood.
func _lathe(rows: Array, tint: int, count := 12, pleat := 0.0) -> void:
	var prev := PackedVector3Array()
	var last := Vector3.ZERO
	for j in rows.size():
		var r: Array = rows[j]
		var o := Vector3(r[4] if r.size()>4 else .0,r[0],r[3] if r.size()>3 else .0)
		var ring := PackedVector3Array()
		for i in count:
			var a := TAU*i/count
			var fold := 1.0 + pleat*cos(a*8.0+.3*j)
			ring.append(o + Vector3(sin(a)*r[1],0,-cos(a)*r[2])*fold)
		if j > 0:
			for i in count:
				var k := (i+1)%count
				var outward := ring[i]+ring[k]+prev[i]+prev[k]-2.0*(o+last)
				var start := _v.size()
				_quad(prev[i],prev[k],ring[k],ring[i],tint,outward)
				if count >= 10 and pleat == .0:
					for index in range(start,_v.size()):
						var origin := o if _v[index].y == o.y else last
						var normal := _n[index]
						var radial := _v[index]-origin
						radial.z *= (r[1]/r[2])**2
						var smooth := radial.normalized()*sqrt(maxf(.0,1.0-normal.y*normal.y))+Vector3.UP*normal.y
						_n[index] = normal.lerp(smooth,.79).normalized()
		if j == 0 or j == rows.size()-1:
			for i in count:
				_tri(o,ring[i],ring[(i+1)%count],tint,Vector3.DOWN if j==0 else Vector3.UP)
		prev = ring
		last = o

func _rod(a: Vector3, b: Vector3, ra: float, rb: float, tint: int, count := 6) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y)<.92 else Vector3.RIGHT).normalized()
	var w := axis.cross(u)
	var v := u
	for i in count:
		var angle := TAU*(i+1)/count
		var d := u*cos(angle)+w*sin(angle)
		_quad(a+v*ra,b+v*rb,b+d*rb,a+d*ra,tint,d+v)
		v = d

func _line(points: Array,r: float,tint: int, count := 5) -> void:
	for i in range(1,points.size()):
		_rod(points[i-1],points[i],r,r,tint,count)

func _seal(p: Vector3, h: float, w: float, tint: int) -> void:
	var h0 := Vector3.UP*h
	var w0 := Vector3.RIGHT*w
	var tip := p + Vector3.FORWARD*w*.65
	_tri(p+h0,p+w0,tip,tint,Vector3.FORWARD)
	_tri(p-h0,p+w0,tip,tint,Vector3.FORWARD)
	_tri(p-h0,p-w0,tip,tint,Vector3.FORWARD)
	_tri(p+h0,p-w0,tip,tint,Vector3.FORWARD)

func _bead(center: Vector3,r: float,tint: int, count := 6) -> void:
	_rod(center-Vector3.UP*r,center,0,r,tint,count)
	_rod(center,center+Vector3.UP*r,r,0,tint,count)

func _waist() -> void:
	if _mage:
		_lathe([[-.82,.351,.29,.105],[-.69,.335,.286,.074],[-.4,.278,.212,.041],[-.07,.24,.17],[.19,.164,.135]],VELVET,32,.09)
		_lathe([[-.801,.358,.30,.10],[-.779,.357,.3,.10]],BRASS,32,.091)
		_lathe([[-.733,.351,.3,.081],[-.723,.348,.3,.081]],SILK,32,.095)
	else:
		_lathe([[-.137,.194,.121],[.04,.226,.15],[.209,.183,.132]],BLACK)
		for i in 3:
			var h := float(i)*.072
			var a := .284-i*.022
			_lathe([[h-.104,a,.197-.011*i],[h-.024,a-.025,.176-.01*i]],IRON)
			_lathe([[h-.104,a+.002,.199-.011*i],[h-.091,a+.003,.2-.011*i]],BRASS if _king else STEEL)
	# A split, gold-edged sash lies over the fauld.
	for s in [-1,1]:
		var m := -.63 if _mage else -.362
		var z := -.338 if _mage else -.235
		var a := Vector3(.127*s,.139,-.146)
		var b := Vector3(.113*s,-.069,-.205)
		var c := Vector3(.08*s,m+.065,z)
		var d := Vector3(.014*s,m,z-.018)
		var e := Vector3(.006*s,-.084,-.219)
		_quad(a,b,e,Vector3(.0,.139,-.176),_cloth,Vector3.FORWARD)
		_quad(b,c,d,e,_cloth,Vector3.FORWARD)
		_line([a,b,c,d],.006,GOLD)
	_lathe([[.08,.226,.176],[.154,.219,.163]],HIDE,16)
	for y in [.084,.145]:
		_lathe([[y,.228,.179],[y+.009,.228,.179]],BRASS,16)
	_seal(Vector3(0,.12,-.184),.081,.065,GOLD)
	_seal(Vector3(0,.12,-.213),.048,.039,IRON)
	_seal(Vector3(0,.12,-.236),.024,.015,_gem)

func _breastplate() -> void:
	var iron := SILK if _mage else IRON
	_lathe([[-.116,.18,.126],[.07,.21,.159],[.282,.277,.189,-.008],[.38,.263,.153],[.452,.105,.11]],iron,16)
	for i in 3:
		var y := -.096+.063*i
		var r := .182+i*.019
		_lathe([[y,r,.15+.011*i],[y+.051,r+.024,.165+.011*i]],iron)
		_lathe([[y+.049,r+.024,.169+.011*i],[y+.06,r+.024,.169+.011*i]],BRASS if _king else STEEL)
	_lathe([[.09,.237,.169],[.202,.271,.209,-.009],[.296,.295,.205,-.009],[.402,.229,.147],[.436,.127,.103]],VELVET if _mage else STEEL,16)
	_lathe([[.36,.25,.181],[.411,.21,.166],[.472,.158,.147],[.498,.143,.122]],_cloth,24,.055)
	_lathe([[.395,.234,.182],[.404,.235,.18]],BRASS,24,.049)
	for s in [-1,1]:
		for j in 3:
			var h := .044*j
			var x := .24-.025*j
			_line([Vector3(0,.053+h,-.189-.013*j),Vector3(s*.123,.159+h,-.211),Vector3(s*x,.242+h,-.137)],.008,BRASS if j != 2 else GOLD)
		var p := Vector3(s*.215,.37,-.121)
		_seal(p,.063,.059,GOLD)
		_seal(p+Vector3.FORWARD*.024,.046,.041,IRON)
		_bead(p+Vector3.FORWARD*.055,.019,BRASS)
		for j in 10:
			var u := j/10.0
			_bead(Vector3(s*.214*(1-u),.37-.138*sin(u*PI*.5),-.158-.08*sin(u*PI*.5)),.012,GOLD if j%2==0 else BRASS,4)
	_seal(Vector3(0,.258,-.223),.143,.065,GOLD)
	_seal(Vector3(0,.258,-.249),.103,.049,IRON)
	_seal(Vector3(0,.263,-.28),.053,.019,_gem)
	if _king:
		# Raised collar with fluted metal ribs.
		for i in range(-5,6):
			var a := i*.341
			var u := Vector3(sin(a),0,cos(a))
			_rod(u*.151+Vector3.UP*.385,u*.294+Vector3.UP*(.699-.013*abs(i)),.053,.01,BRASS,5)
			_rod(u*.178+Vector3.UP*.42,u*.308+Vector3.UP*(.736-.014*abs(i)),.027,0,GOLD,5)

func _head() -> void:
	if _mage:
		_lathe([[-.018,.189,.175,.018],[.109,.177,.181],[.277,.173,.199],[.398,.12,.143,.066],[.458,.045,.087,.154],[.489,.009,.014,.262]],VELVET,24,.051)
		# Rim of the hood around a hollow face.
		for s in [-1,1]:
			var brow := [Vector3(.0,.035,-.195),Vector3(.109*s,.091,-.201),Vector3(.137*s,.227,-.192),Vector3(.112*s,.301,-.191),Vector3(.0,.36,-.179)]
			for i in 4:
				var a: Vector3 = brow[i]
				var b: Vector3 = brow[i+1]
				_tri(a,b,Vector3(0,.215,-.221),BLACK,Vector3.FORWARD)
				_quad(a,b,b+Vector3.BACK*.105,a+Vector3.BACK*.105,VELVET,Vector3(s,0,0))
			_line(brow,.017,SILK,7)
			_line(brow,.009,GOLD,6)
			_line([Vector3(.091*s,.071,-.19),Vector3(.132*s,-.097,-.196),Vector3(.093*s,-.183,-.239)],.014,BRASS)
			_bead(Vector3(.093*s,-.183,-.239),.021,RIME)
			_seal(Vector3(.051*s,.198,-.219),.026,.012,RIME)
		_seal(Vector3(0,.34,-.201),.07,.037,GOLD)
		_seal(Vector3(0,.34,-.221),.033,.014,RIME)
		return
	_lathe([[-.016,.095,.101],[.059,.12,.134],[.198,.138,.156],[.281,.133,.151],[.338,.107,.126],[.391,.029,.046],[.41,.005,.007]],IRON,16)
	_lathe([[.15,.151,.169],[.229,.155,.183],[.248,.149,.173]],BLACK,16)
	_lathe([[.237,.16,.19],[.286,.148,.167],[.362,.092,.1],[.4,.042,.049]],STEEL,16)
	_lathe([[.231,.161,.195],[.251,.161,.194]],GOLD if _king else BRASS,16)
	# Fluted visor tapered down the center line.
	for s in [-1,1]:
		var jaw := Vector3(0,.012,-.173)
		var cheek := Vector3(s*.147,.094,-.06)
		var bridge := Vector3(0,.187,-.234)
		var side := Vector3(s*.16,.187,-.076)
		var upper := Vector3(s*.112,.207,-.147)
		_tri(jaw,cheek,side,IRON,Vector3.FORWARD)
		_tri(jaw,bridge,upper,STEEL,Vector3.FORWARD)
		_tri(jaw,side,upper,IRON,Vector3.FORWARD)
		_line([jaw,cheek,side,upper,bridge],.007,BRASS)
		for j in 4:
			var f := .16+j*.177
			_rod(jaw.lerp(upper,f*.52)+Vector3.FORWARD*.011,bridge.lerp(upper,f)+Vector3(.0,-.019,.001),.003,.006,IRON)
		_rod(Vector3(s*.019,.203,-.211),Vector3(s*.096,.224,-.166),.007,.011,FIRE,5)
		_rod(Vector3(0,.209,-.227),Vector3(s*.138,.269,-.138),.011,.021,GOLD)
		_rod(Vector3(s*.138,.21,0),Vector3(s*.176,.21,0),.062,.047,BRASS,10)
		_bead(Vector3(s*.175,.21,0),.043,STEEL)
	_line([Vector3(.0,.016,-.173),Vector3(.0,.187,-.234),Vector3(0,.226,-.218),Vector3(0,.34,-.133),Vector3(0,.412,.0),Vector3(0,.309,.131)],.012,GOLD)
	if _king:
		for i in 10:
			var a := TAU*i/10
			var dir := Vector3(sin(a),0,-cos(a))
			var h := .694 if i%2==0 else .539
			var root := dir*.158+Vector3.UP*.267
			var middle := dir*.202+Vector3.UP*.443
			var end := dir*(.244 if i%2==0 else .208)+Vector3.UP*h
			_rod(root,middle,.041,.032,BRASS,5)
			_rod(middle,end,.041,0,GOLD,5)
			_rod(root+dir*.037,middle+dir*.035,.012,.004,GOLD,4)
			_bead(middle+dir*.035,.016,FIRE)
		_seal(Vector3(0,.316,-.206),.078,.038,GOLD)
		_seal(Vector3(0,.315,-.233),.039,.013,FIRE)
	else:
		_rod(Vector3(0,.356,.031),Vector3(0,.421,.086),.049,.03,BRASS,8)
		for j in range(-2,3):
			var a := Vector3(.016*j,.421,.084)
			var b := Vector3(.027*j,.459,.206)
			_rod(a,b,.024,.033,RED)
			_rod(b,Vector3(.021*j,.202+j*.047,.36-j*.024),.033,0,RED if j%2==0 else LINING)

func _cape_point(u: float, v: float) -> Vector3:
	var length := 1.452 if _king or _mage else 1.21
	var t := u*PI
	var rag := (.043*sin(16*t)+.056*sin(9*t)+.128*cos(5*t))*(v**7)
	return Vector3(
		u*(.31+.202*v)+v*.038*cos(t+v),
		-v*length-.086*absf(u)+rag,
		.128+.346*v+(.017+.036*v)*sin(6*t+v*1.3)+(.019+.033*v)*sin(3*t-v*2)-.102*u*u
	)

func _cape() -> void:
	for i in 48:
		var l := i/24.0-1.0
		var r := (i+1)/24.0-1.0
		for j in 11:
			var a := j/11.0
			var b := (j+1)/11.0
			var trim := i==1 or i==46 or (j==9 and _king)
			var tint := (BRASS if _king else LINING) if trim else _cloth
			_quad(_cape_point(l,a),_cape_point(r,a),_cape_point(r,b),_cape_point(l,b),tint,Vector3.BACK,true)

func _thigh(s: int) -> void:
	_lathe([[-.426,.078,.091],[-.285,.097,.106],[-.084,.121,.127],[.037,.114,.108]],HIDE)
	_lathe([[-.383,.095,.096],[-.312,.107,.122],[-.204,.118,.136],[-.111,.114,.135]],IRON)
	for i in 3:
		var y := -.367+.084*i
		_lathe([[y,.103+.008*i,.117+.013*i],[y+.013,.106+.008*i,.121+.013*i]],BRASS)
	_seal(Vector3(.041*s,-.258,-.123),.095,.037,STEEL)

func _foot() -> void:
	_lathe([[-.5,.104,.184,-.071],[-.445,.105,.196,-.076],[-.403,.093,.17,-.048],[-.365,.085,.126,-.015],[-.325,.071,.088]],IRON)
	_lathe([[-.508,.108,.194,-.079],[-.486,.11,.196,-.079]],BLACK)
	for j in 3:
		var z := -.24+.049*j
		var y := -.447+j*.023
		_rod(Vector3(-.084,y,z),Vector3(.084,y,z),.02,.02,STEEL)
	for i in _v.size():
		_v[i].y += .411

func _boot(s: int) -> void:
	_lathe([[-.432,.064,.084],[-.325,.081,.086],[-.173,.093,.108],[.023,.084,.086]],IRON)
	_lathe([[-.347,.082,.113],[-.253,.093,.12],[-.158,.11,.134],[-.061,.097,.109]],STEEL)
	_rod(Vector3(0,-.343,-.119),Vector3(0,-.058,-.123),.008,.018,BRASS)
	_lathe([[-.098,.109,.119],[-.016,.12,.143,-.017],[.057,.103,.128]],IRON)
	_lathe([[-.103,.111,.125],[-.089,.111,.133]],BRASS)
	_seal(Vector3(0,.009,-.144),.142,.081,GOLD if _king else STEEL)
	_seal(Vector3(0,.012,-.179),.088,.042,IRON)
	_rod(Vector3(.08*s,-.025,0),Vector3(.166*s,-.005,.064),.072,.0,BRASS)

func _arm(s: int) -> void:
	_lathe([[-.375,.079,.081],[-.266,.091,.106],[-.102,.105,.106],[.031,.094,.091]],_cloth if _mage else HIDE)
	if _mage:
		_lathe([[-.326,.135,.134],[-.129,.124,.121],[.013,.153,.147],[.084,.092,.1]],VELVET,16,.079)
		_lathe([[-.197,.143,.142],[-.176,.145,.149]],BRASS,16)
		return
	for j in 3:
		var y := -.285+j*.066
		var r := .115+.02*j
		_lathe([[y,r,r],[y+.083,r-.011,r-.012]],IRON)
		_lathe([[y,r+.002,r+.002],[y+.012,r+.005,r+.005]],BRASS)
	var size := 1.23 if _king else 1.0
	_lathe([[-.12,.157*size,.175*size],[-.048,.169*size,.188*size],[.074,.152*size,.162*size],[.127,.083*size,.092*size],[.137,.046,.051]],IRON,16)
	_lathe([[-.119,.164*size,.18*size],[-.093,.171*size,.189*size]],GOLD,16)
	_lathe([[-.06,.173*size,.195*size],[-.048,.173*size,.196*size]],BRASS,16)
	for j in range(-2,4):
		var a := j*.588
		var u := Vector3(cos(a)*s,0,sin(a))
		var p := u*.175*size-Vector3.UP*.084
		_bead(p,.014,GOLD,5)
		if _king:
			_rod(u*.104+Vector3.UP*.1,u*.26+Vector3.UP*(.162+.061*cos(a)),.043,0,BRASS,6)
	_seal(Vector3(0,.001,-.187*size),.088,.05,GOLD)
	_seal(Vector3(0,.001,-.211*size),.054,.029,IRON)

func _vambrace(s: int) -> void:
	if _mage:
		_lathe([[-.318,.119,.134,.042],[-.262,.124,.13,.032],[-.08,.137,.133],[-.017,.139,.137],[.059,.115,.104]],VELVET,16,.063)
		_lathe([[-.31,.131,.146,.042],[-.287,.135,.147,.039]],BRASS,16)
		_lathe([[-.259,.133,.143,.034],[-.25,.131,.143,.033]],GOLD,16)
	else:
		_lathe([[-.334,.065,.071],[-.281,.073,.081],[-.169,.093,.099],[-.082,.103,.108],[.008,.088,.084],[.058,.073,.069]],IRON)
		_lathe([[-.289,.081,.088],[-.105,.11,.122],[-.063,.116,.121]],STEEL)
		for y in [-.302,-.26,-.079]:
			var a := .084 if y<-.2 else .118
			_lathe([[y,a,a+.01],[y+.016,a+.004,a+.013]],BRASS)
		_rod(Vector3(s*.069,-.027,0),Vector3(s*.141,-.025,.122),.072,.0,BRASS)

func _fist(s: int) -> void:
	_lathe([[-.073,.038,.059],[-.049,.071,.093],[.044,.067,.084],[.075,.05,.066]],BLACK,9)
	for j in 4:
		var z := -.061+.037*j
		_rod(Vector3(s*.047,.03,z),Vector3(s*.051,-.067,z),.021,.018,STEEL,5)
	_rod(Vector3(-s*.049,.026,-.05),Vector3(-s*.059,-.028,-.093),.032,.02,HIDE)
	if _mage:
		if s == 1:
			_staff()
		else:
			_bead(Vector3(0,-.104,-.161),.053,RIME,8)
	elif s == 1:
		_sword()
	elif not _king:
		_shield()
	else:
		_rod(Vector3(0,-.045,0),Vector3(0,-.174,0),.044,.009,BRASS)
		_bead(Vector3(0,-.161,0),.023,FIRE)

func _shield() -> void:
	var rim := [Vector3(0,.433,-.198),Vector3(.271,.32,-.105),Vector3(.238,-.067,-.123),Vector3(.13,-.263,-.168),Vector3(0,-.455,-.203)]
	var peak := Vector3(0,.011,-.25)
	for s in [-1,1]:
		for j in 4:
			var a: Vector3 = rim[j]*Vector3(s,1,1)
			var b: Vector3 = rim[j+1]*Vector3(s,1,1)
			_tri(a,b,peak,IRON,Vector3.FORWARD)
			_rod(a,b,.018,.018,BRASS)
			_rod(a.lerp(peak,.085),b.lerp(peak,.085),.006,.006,STEEL)
			for k in 4:
				_bead(a.lerp(b,.25*k)+Vector3.FORWARD*.016,.009,GOLD,4)
		for i in 3:
			var a := Vector3(0,.06*i-.084,-.265)
			var b := Vector3(s*(.127+i*.034),.096+i*.07,-.221)
			_rod(a,b,.018,.003,GOLD)
	_seal(Vector3(0,.007,-.253),.369,.061,BRASS)
	_seal(Vector3(0,.012,-.281),.141,.103,GOLD)
	_seal(Vector3(0,.012,-.307),.109,.074,IRON)
	_seal(Vector3(0,.012,-.341),.07,.021,FIRE)

func _sword() -> void:
	var w := .095 if _king else .055
	var h := 1.68 if _king else 1.178
	var grip := .352 if _king else .194
	_rod(Vector3.BACK*grip,Vector3.FORWARD*.18,.022,.024,HIDE,8)
	for j in 9:
		var z := grip-(grip+.17)*j/9
		_rod(Vector3.BACK*z,Vector3.BACK*(z-.01),.026,.026,BRASS)
	_bead(Vector3.BACK*grip,.06,GOLD,8)
	_bead(Vector3.BACK*(grip+.044),.032,_gem)
	for s in [-1,1]:
		var guard := Vector3(s*(.32 if _king else .224),0,-.228)
		_rod(Vector3.FORWARD*.153,guard,.047,.021,GOLD,7)
		_rod(guard,guard+Vector3(.023*s,0,-.074),.035,.0,BRASS)
		if _king:
			_rod(Vector3.FORWARD*.177,Vector3(s*.187,0,-.383),.061,.0,BRASS)
		for j in [-1,1]:
			var a := Vector3(0,.024*j,-.167)
			var b := Vector3(w*s,0,-.178)
			var c := Vector3(w*.68*s,0,-h*.832)
			var d := Vector3(0,.018*j,-h*.832)
			var end := Vector3.FORWARD*h
			var n: Vector3 = Vector3.UP*j
			_quad(a,a.lerp(b,.79),d.lerp(c,.74),d,STEEL,n)
			_quad(a.lerp(b,.79),b,c,d.lerp(c,.74),EDGE,n)
			_tri(c,d,end,EDGE,n)
			_rod(Vector3(0,j*.025,-.203),Vector3(0,j*.018,-h*.797),.009,.001,FIRE if _king else BRASS,4)
			if _king:
				for k in 5:
					var p := Vector3(0,.024*j,-.34-k*.131)
					_rod(p,p+Vector3(s*.037,-j*.006,-.086),.006,.002,FIRE,4)
	_bead(Vector3.FORWARD*.166,.084,BRASS,6)
	_bead(Vector3.FORWARD*.166,.049,FIRE,6)

func _staff() -> void:
	_lathe([[-.846,.002,.002],[-.71,.024,.024],[.701,.027,.027],[.859,.051,.051]],HIDE,9)
	for y in [-.715,-.194,.175,.555,.733,.805,.853]:
		_lathe([[y-.023,.034,.034],[y,.044,.044],[y+.02,.033,.033]],GOLD,9)
	for s in [-1,1]:
		var branch := [Vector3.UP*.807,Vector3(s*.134,.925,0),Vector3(s*.231,1.066,0),Vector3(s*.181,1.194,0),Vector3(s*.08,1.31,0)]
		for i in 4:
			_rod(branch[i],branch[i+1],.036-i*.006,.031-i*.009,BRASS,7)
		_bead(branch[2],.048,GOLD)
		_bead(branch[2]+Vector3.FORWARD*.042,.017,RIME)
	_bead(Vector3.UP*1.085,.073,RIME,10)

func _astrolabe() -> void:
	for j in 2:
		var axis := Basis(Vector3.UP,j*PI*.5)
		var r := .155-.042*j
		for i in 24:
			var a := TAU*i/24.0
			var b := TAU*(i+1)/24.0
			var p := axis*Vector3(cos(a),sin(a),0)*r
			var q := axis*Vector3(cos(b),sin(b),0)*r
			_rod(p,q,.008,.008,RIME if j else GOLD,4)
			if i%6 == 0:
				_bead(p,.025,GOLD,5)

# Solve the thigh and shin together. Foot targets stay on the ground as
# the waist dips and twists, except for the advancing half of each stride.
func _plant(i: int,s: float,stride: float,stroke: float,fallen: float) -> void:
	var lift := maxf(.0,cos(_step)*s)*_motion
	var step_z := .137*s*(1.0-_motion)-.345*stride*s
	var target := Vector3((.238-.079*_motion)*s,.097+.139*lift,step_z-.205*stroke*(1.-s)*.5)
	var ankle := _pelvis.transform.affine_inverse()*target - _hips[i].position
	var length := clampf(ankle.length(),.285,.8379)
	var bend := acos(clampf((length*length-.427*.427-.411*.411)/(2.*.427*.411),-1.,1.))
	var flex := atan2(-ankle.z,Vector2(ankle.x,ankle.y).length()) + atan2(.411*sin(bend),.427+.411*cos(bend))
	var roll := atan2(ankle.x,-ankle.y)
	var at_rest := Basis(Vector3.BACK,s*.207)*Basis(Vector3.RIGHT,-.087)
	var hip_pose := Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,flex)
	_hips[i].basis = hip_pose.slerp(at_rest,fallen)
	_knees[i].rotation.x = -bend*(1.-fallen)
	var flat := Basis(Vector3.UP,-s*(.249-.182*_motion))*Basis(Vector3.RIGHT,-.233*lift)
	var orientation := _pelvis.basis*_hips[i].basis*_knees[i].basis
	_feet[i].basis = (orientation.transposed()*flat).slerp(Basis.IDENTITY,fallen)

# Attack anticipation, contact at .62, then a visibly slower recovery.
func pose(dt: float, speed: float, action: String, t: float) -> void:
	if not is_node_ready():
		return
	_phase += dt
	_step += dt*clampf(4.46*absf(speed)/_height,4.9,13.2)
	_motion = move_toward(_motion,clampf(absf(speed)/2.8,0.0,1.0),dt*6.5)
	var stride := _motion*sin(_step)
	var breath := sin(_phase*2.87)
	var fallen := smoothstep(.015,.779,t) if action=="dead" else 0.0
	var dazed := sin(sqrt(clampf(t,0,1))*PI) if action=="stun" else 0.0
	var swing := action=="attack" or action=="slam"
	var heavy := action=="slam"
	var wind := smoothstep(.0,.392,t)*(1.0-smoothstep(.432,.628,t)) if swing else .0
	var stroke := smoothstep(.45,.652,t)*(1.0-smoothstep(.703,1.0,t)) if swing else .0
	var after := smoothstep(.617,.727,t)*(1.0-smoothstep(.727,1.0,t)) if swing else .0
	var focus := smoothstep(.0,.452,t)*(1.0-smoothstep(.59,.87,t)) if action=="cast" else .0
	var release := smoothstep(.505,.642,t)*(1.0-smoothstep(.72,1.0,t)) if action=="cast" else .0
	var float_y := .043*sin(_phase*2.19) if _mage else .0
	var good := (1.0-fallen)*(1.0-dazed*.62)
	var dip := .093*stroke+.068*after+.131*dazed
	var y := (.966 if _mage else .934)+.009*breath+float_y-.054*stride*stride-.54*dip
	_pelvis.position = Vector3(.033*stride,lerpf(y,.185,fallen),.19*fallen-.147*stroke)
	_pelvis.rotation = Vector3(1.442*fallen, .083*stride+.133*stroke,.142*fallen)
	var twist := (-.748*wind+.909*stroke+.613*after) if not heavy else .194*stroke
	var lean := -.067-.091*_motion+.211*wind-.251*stroke-.152*after+.221*dazed
	_chest.rotation = Vector3(lean+.012*breath,.074*stride+twist-.148*focus+.282*release,.04*stride+.079*wind-.126*stroke)
	_skull.rotation = Vector3(-lean*.47+.029*breath-.091+.299*dazed-.227*fallen,-twist*.608,.063*sin(_phase*1.2)-.34*dazed)
	_train.rotation = Vector3(-lean-.161*_motion-.074*stroke+.049*breath+.278*fallen,-twist*.39,.049*sin(_phase*1.78))
	for i in 2:
		var s := 2.0*i-1.0
		if not _mage:
			_plant(i,s,stride,stroke,fallen)
		var pitch := .148-.248*s*stride
		var flex := .482+.078*breath
		var spread := .192
		var wrist := -.901
		var yaw := -.159*s
		var roll := .067
		if i==1:
			if _mage:
				pitch += .12
				flex += .34+.115*breath
				wrist = -pitch-flex+.067-.416*release
				spread += .182
				roll -= .536-.233*release
			else:
				pitch += wind*2.193+stroke*1.052-after*.231
				flex += .361*wind-.276*stroke
				wrist += -.248*wind-.416*stroke+.202*after+.271*stride+.137*_motion
				yaw += .111*wind-.687*stroke+.347*after if not heavy else .102
				roll += 1.343*wind+1.354*stroke if not heavy else -.12
				spread += .517*wind-.151*stroke if not heavy else -.094*stroke
			pitch += .864*focus+.634*release
			wrist -= .624*focus+1.026*release
		else:
			pitch += .426 if not _king else .084
			flex += .472
			spread += .179*wind+.496*stroke+.174*focus
			pitch += -.508*stroke+.639*focus+1.043*release
			flex += -.552*release
			wrist = -pitch-flex+.021
			yaw = -.302+.387*stroke
			if _mage:
				pitch -= .357
				wrist += .4
		_upper[i].rotation = Vector3(pitch*good-.493*dazed-.18*fallen,yaw*good,s*(spread+.417*dazed+.462*fallen))
		_elbow[i].rotation = Vector3(flex*good,0,0)
		_palm[i].rotation = Vector3(wrist*good-.498*fallen,0,roll*good)
	if _mage:
		_halo.rotation = Vector3(.533*sin(_phase),_phase*(2.19)+t*focus*3.22,.242*sin(_phase*1.413))
		_halo.scale = Vector3.ONE*(1.0+.176*focus-.307*release)
