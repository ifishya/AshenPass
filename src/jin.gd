extends Node3D
## 仁 · Character rig, in metres. Geometry lives in joint space, up is +Y.

const SKIN = Color("c7937d")
const SHADE = Color("915346")
const INK = Color("252940")
const FOLD = Color("15182b")
const EDGE = Color("494b67")
const CREST = Color("d9d8be")
const LACQUER = Color("191525")
const BRASS = Color("ddae61")
const CORD = Color("a4312d")
const HAIR = Color("14131c")
const GLEAM = Color("2b2a3a")
const EYE = Color("291c24")
var pelvis: Node3D
var spine: Node3D
var head: Node3D
var locks: Array[Node3D] = []
var thighs: Array[Node3D] = []
var calves: Array[Node3D] = []
var feet: Array[Node3D] = []
var knees: Array[Skeleton3D] = []
var forearm: Skeleton3D
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var ribbons: Array[Node3D] = []
var sword: Node3D
var tip: Node3D
var guard: Node3D
var sheath: Node3D
var time := 0.0
var stride := 0.0
var gait := 0.0
var drag := Vector3.ZERO
var drag_rate := Vector3.ZERO
var cloth := StandardMaterial3D.new()
var steel := StandardMaterial3D.new()
var verts := PackedVector3Array()
var normals := PackedVector3Array()
var shades := PackedColorArray()
var indices := PackedInt32Array()

func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.position = at
	return n

func _skin(parent: Node3D, offset: float, span: float) -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	parent.add_child(skeleton)
	skeleton.add_bone("Upper")
	skeleton.add_bone("Lower")
	skeleton.set_bone_parent(1,0)
	skeleton.set_bone_rest(1,Transform3D(Basis.IDENTITY,Vector3.DOWN*offset))
	skeleton.reset_bone_poses()
	_finish(skeleton,false,offset,span)
	return skeleton

func _finish(parent: Node3D, polished := false, offset := 0.0, span := 0.0) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = shades
	arrays[Mesh.ARRAY_INDEX] = indices
	if parent is Skeleton3D:
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for v in verts:
			var w := smoothstep(offset-span,offset+span,-v.y)
			bones.append_array(PackedInt32Array([0,1,0,0]))
			weights.append_array(PackedFloat32Array([1-w,w,0,0]))
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, steel if polished else cloth)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	if parent is Skeleton3D:
		node.skeleton = NodePath("..")
		node.skin = parent.create_skin_from_rest_transforms()
	parent.add_child(node)
	verts.clear()
	normals.clear()
	shades.clear()
	indices.clear()

# A strip of parallel contours. Compute smooth vertex normals at the seam as well.
func _surface(rows: Array, tint: Color, loop := true, values: Array = []) -> void:
	var base := verts.size()
	var n: int = rows[0].size()
	for j in rows.size():
		for i in n:
			var prev := (i + n - 1) % n if loop else maxi(0, i - 1)
			var next := (i + 1) % n if loop else mini(n - 1, i + 1)
			var side: Vector3 = rows[j][next] - rows[j][prev]
			var up: Vector3 = rows[mini(j+1, rows.size()-1)][i] - rows[maxi(j-1,0)][i]
			verts.append(rows[j][i])
			normals.append(up.cross(side).normalized())
			shades.append(tint if values.is_empty() else tint * float(values[j][i]))
			if j == 0 or (not loop and i == n-1):
				continue
			var a := base + (j-1) * n + i
			var b := a + next - i
			indices.append_array(PackedInt32Array([a, b, a+n, b, b+n, a+n]))

# [elevation, radius X, radius Z, centre Z, centre X, ambient occlusion]
func _loft(p: Array, tint: Color, count := 22, folds := 0, width := 0.0) -> void:
	var rows := []
	var shade := []
	for j in p.size():
		var r: Array = p[j]
		var row := PackedVector3Array()
		var lum := PackedFloat32Array()
		for k in count:
			var a := TAU * k / count
			var wave := 1.0
			if folds > 0:
				var phase := folds*(a + float(r[0])*.17)
				wave = .5 + .4*cos(phase) + .1*sin(2*phase)
			var f := (wave-.5)*width
			var z: float = r[3] if r.size()>3 else 0.0
			var x: float = r[4] if r.size()>4 else 0.0
			var ao: float = r[5] if r.size()>5 else 1.0
			row.append(Vector3(x + (r[1]+f)*sin(a), r[0], z - (r[2]+f)*cos(a)))
			lum.append(ao * (.69 + wave*.31))
		rows.append(row)
		shade.append(lum)
	_surface(rows,tint,true,shade)

func _ell(at: Vector3, extent: Vector3, tint: Color, count := 14) -> void:
	var p := []
	for i in 9:
		var a := (i/8.0-.5) * 3.13
		p.append([at.y+sin(a)*extent.y,extent.x*cos(a),extent.z*cos(a),at.z,at.x])
	_loft(p,tint,count)

func _line(path: Array, radius: Array, tint: Color, flat := 1.0, axis := Vector3.FORWARD, count := 7) -> void:
	var rows := []
	var guide := axis
	for i in path.size():
		var dir: Vector3 = (path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		if absf(dir.dot(guide))>.99:
			guide = Vector3.RIGHT if absf(dir.x)<.99 else Vector3.UP
		var side := guide.cross(dir).normalized()
		guide = dir.cross(side).normalized()
		var ring := PackedVector3Array()
		for j in count:
			var a := j*TAU/count
			ring.append(path[i] + (guide * (cos(a)*flat) + side * sin(a)) * radius[i])
		rows.append(ring)
	_surface(rows,tint)

func _wire(path: Array, r: float, c: Color) -> void:
	var sizes := []
	sizes.resize(path.size())
	sizes.fill(r)
	_line(path,sizes,c,1.0,Vector3.FORWARD,6)

func _crest(center: Vector3, x: Vector3, y: Vector3, c: Color = CREST) -> void:
	for off in [x,y,-x,-y]:
		var p: Vector3 = center + off
		_surface([[p-y*.89,p+x*.89],[p-x*.89,p+y*.89]], c, false)

func _ready() -> void:
	for m in [cloth,steel]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
	cloth.roughness = .76
	steel.metallic = .66
	steel.roughness = .26
	pelvis = _joint(self,Vector3.UP*.978)
	spine = _joint(pelvis,Vector3.ZERO)
	_body()
	_face()
	_hair()
	for side in [-1,1]:
		_leg(side)
		_arm(side)
	_belt()
	_blade()
	pose(0,0,"",0)

func _body() -> void:
	var form := [
		[-.065,.139,.108],[.075,.134,.099],[.134,.147,.103],[.202,.153,.111],
		[.258,.169,.116],[.293,.179,.116],[.31,.182,.118],[.32,.184,.119],[.337,.188,.12],[.352,.19,.12],[.38,.196,.122],[.41,.201,.124],
		[.466,.218,.112],[.49,.218,.104],[.505,.206,.096],[.543,.149,.079],
		[.565,.09,.069],[.593,.057,.06],[.68,.053,.058,-.012,0,.78],
		[.69,.015,.02,-.012]]
	# Sculpt both planes of the chest inside a single continuous surface.
	var planes := []
	var occlusion := []
	for r in form:
		var row := []
		var ao := []
		for i in 56:
			var a := TAU*i/56.0
			var front := maxf(0,cos(a))
			var y: float = r[0]
			var x: float = sin(a)*r[1]
			var h := y-absf(x)*.21
			var rib := smoothstep(.286,.316,h)*(1-smoothstep(.355,.463,h))
			var pectoral := .025*pow(front,1.5)*smoothstep(0,.065,absf(x))*rib
			var ridge := maxf(0,1-absf(y-.493+maxf(0,.055-absf(x))*.65)*58)
			var z: float = (r[3] if r.size()>3 else 0)-cos(a)*r[2] - pectoral-.007*ridge*front
			row.append(Vector3(x,y,z))
			ao.append(1-.09*front*maxf(0,1-absf(h-.302)*42)-.1*smoothstep(.565,.65,y))
		planes.append(row)
		occlusion.append(ao)
	_surface(planes,SKIN,true,occlusion)
	# A wrap made of unequal front and back panels meeting at the left shoulder.
	var wrap := [
		[-.11,.171,.144,1.32,1.90],[-.02,.164,.141,.95,1.4],
		[.091,.154,.122,.48,.84],[.146,.16,.124,.2,.46],
		[.186,.178,.133,.07,.25],[.24,.179,.13,-.105,.11],
		[.326,.208,.154,-.235,-.02],[.424,.227,.157,-.312,-.21],
		[.49,.25,.131,-.344,-.32],[.531,.24,.104,-.35,-.36],
		[.555,.21,.083,-.37,-.4],[.569,.169,.065,-.43,-.45],
		[.575,.112,.062,-.64,-.72],[.573,.08,.049,-1.34,-1.6]]
	var rows := []
	var lums := []
	var edge_f := []
	var edge_b := []
	var trim := []
	for j in wrap.size():
		var r: Array = wrap[j]
		var row := []
		var lum := []
		for i in 41:
			var a := lerpf(-PI-r[4],r[3],i/40.0)
			var f := .005*sin(a*9+j*.67)+.002*cos(a*14-j*.65)
			var pt := Vector3((r[1]+f)*sin(a),r[0]+.007*cos(a*2.0-j*.27),(r[2]+f)*-cos(a))
			row.append(pt)
			lum.append(.95+f*23)
		rows.append(row)
		lums.append(lum)
		edge_f.append(row[-1])
		edge_b.append(row[0])
		trim.append(row[-2])
	_surface(rows,INK,false,lums)
	_wire(edge_f,.009,FOLD)
	_wire(edge_b,.009,FOLD)
	_wire(trim,.002,EDGE)
	_crest(Vector3(-.121,.398,-.137),Vector3(.019,0,-.008),Vector3(0,.021,0))
	_crest(Vector3(-.136,.392,.12),Vector3(-.024,0,.012),Vector3(0,.026,0))
	_finish(spine)

func _face() -> void:
	head = _joint(spine,Vector3(0,.618,-.016))
	var face := [[.005,.009,.012,-.079],[.013,.027,.03,-.059],[.032,.047,.055,-.033],
		[.052,.065,.073,-.017],[.068,.074,.081,-.009,.002],[.074,.076,.084,-.007,.009],[.079,.078,.087,-.005,.017],[.084,.08,.088,-.004,.019],[.094,.082,.09,-.003,.012],[.102,.085,.092,-.001,.009],
		[.121,.087,.093,.003,.005],[.142,.089,.098,.003],[.171,.091,.099,.005],
		[.204,.089,.095,.009],[.231,.074,.084,.012],[.254,.042,.054,.012],
		[.263,.005,.009,.014]]
	var contour := []
	for r in face:
		var row := []
		for j in 84:
			var a := j*TAU/84.0
			var x: float = r[1]*sin(a)
			var nose: float = (r[4] if r.size()>4 else 0.0)*maxf(0,cos(a))*pow(maxf(0,1-absf(x)/.017),1.6)
			row.append(Vector3(x,r[0],r[3]-r[2]*cos(a)-nose))
		contour.append(row)
	_surface(contour,SKIN)
	for s in [-1,1]:
		_ell(Vector3(.087*s,.091,.001),Vector3(.013,.029,.016),SKIN)
		_ell(Vector3(.096*s,.091,-.005),Vector3(.005,.018,.009),SHADE)
		_ell(Vector3(.095*s,.066,-.005),Vector3(.004,.006,.004),BRASS)
		# Half-shut almond eyes under arched brows
		var cr := Vector3(.017*s,.108,-.092)
		var mid := Vector3(.037*s,.112,-.086)
		var tip_eye := Vector3(.061*s,.119,-.069)
		_line([cr,mid,tip_eye],[.0001,.0045,.0002],Color("efdcd0"),.5)
		_ell(mid+Vector3(0,0,-.0035),Vector3(.005,.0043,.0019),EYE)
		_line([cr,mid+Vector3(0,.0032,-.002),tip_eye,Vector3(.068*s,.123,-.062)],[.0003,.0025,.0023,.0001],HAIR)
		_line([cr+Vector3(0,.013,-.001),Vector3(.031*s,.127,-.088),Vector3(.055*s,.134,-.075),
			Vector3(.069*s,.135,-.059)],[.002,.004,.003,.0002],HAIR)
		_line([Vector3(.002*s,.071,-.097),Vector3(.008*s,.073,-.096),
			Vector3(.013*s,.076,-.092)],[.0003,.0015,.0001],SHADE)
	_line([Vector3(-.027,.05,-.087),Vector3(-.01,.052,-.091),Vector3(.01,.052,-.091),
		Vector3(.025,.051,-.087)],[.0001,.0016,.0016,.0001],Color("713b34"))
	_line([Vector3(-.013,.042,-.089),Vector3(0,.041,-.09),
		Vector3(.013,.042,-.089)],[.0001,.0014,.0001],SHADE)
	_finish(head)

func _strand(path: Array, radii: Array, tint: Color, flat: float, axis := Vector3.FORWARD, count := 7) -> void:
	var curve := []
	var radius := []
	for i in range(path.size()-1):
		for step in 4:
			var t := step*.25
			curve.append(path[i].cubic_interpolate(path[i+1],path[maxi(i-1,0)],path[mini(i+2,path.size()-1)],t))
			radius.append(lerpf(radii[i],radii[i+1],t))
	curve.append(path[-1])
	radius.append(radii[-1])
	_line(curve,radius,tint,flat,axis,count)

func _hair() -> void:
	var rows := []
	for j in 20:
		var row := []
		var w := 1.0-pow(1.0-j/19.0,1.65)
		for i in 64:
			var a := i*TAU/64.0
			var hairline := .188-.183*smoothstep(.64,1.96,minf(a,TAU-a)) + .004*cos(11*a)
			var y := lerpf(hairline,.281,w)
			var q := sqrt(1-pow(clampf((y-.166)/.115,0,.999999),2))
			row.append(Vector3(sin(a)*.104*q,y,-cos(a)*.12*q+.01+w*.02))
		rows.append(row)
	_surface(rows,HAIR)
	# Combed ridges converge at the crown.
	for i in 16:
		var a := i*TAU/16.0
		var silk := []
		for j in 7:
			var theta := j*.255
			var phi := a+.19*cos(theta*2)+.14
			silk.append(Vector3(.101*sin(phi)*sin(theta),.166+.116*cos(theta),.024-.115*cos(phi)*sin(theta)))
		_strand(silk,[.002,.008,.013,.015,.013,.012,.0002],HAIR.lerp(GLEAM,.1+.07*sin(3.4*i)),.58,Vector3.UP)
	for s in [-1,1]:
		for i in 5:
			var x: float = s * (.057+i*.009)
			var c := HAIR.lerp(GLEAM, .14*i)
			_strand([Vector3(x*.34,.258,.024),Vector3(x*.54,.254,-.038+i*.007),Vector3(x*.74,.232,-.068+i*.009),
				Vector3(x,.19,-.09+i*.009),Vector3(x*(1.02+.19*sin(i*1.9)),.132,-.088+i*.009),
				Vector3(x*1.16+s*.022*sin(i*3.7),.042+.016*i,-.085+i*.012)],
				[.001,.014,.019,.016,.01,.0001],c,.48)
		_strand([Vector3(.035*s,.238,.023),Vector3(.103*s,.179,-.005),
			Vector3(.11*s,.075,.016),Vector3(.135*s,.008,.002),
			Vector3(.161*s,-.071,-.073)],[.007,.04,.027,.017,.0002],HAIR,.72)
		_strand([Vector3(.064*s,.235,-.02),Vector3(.087*s,.176,-.053),
			Vector3(.094*s,.089,-.04),Vector3(.075*s,.013,-.062)],
			[.015,.018,.011,.0001],HAIR,.46)
	_strand([Vector3(.069,.25,-.038),Vector3(.052,.215,-.098),Vector3(.038,.171,-.117),
		Vector3(.022,.114,-.119),Vector3(.013,.08,-.109)],[.012,.014,.009,.003,.0001],HAIR,.47)
	_strand([Vector3(-.012,.233,-.072),Vector3(-.038,.195,-.101),Vector3(-.051,.147,-.099),
		Vector3(-.056,.108,-.094)],[.008,.007,.004,.0002],GLEAM.darkened(.3),.44)
	_finish(head)
	# Off-axis clumps fan out over the back. Each layer trails with a different phase.
	for layer in 3:
		var lock := _joint(head,Vector3(0,.169,.065))
		locks.append(lock)
		for j in 9:
			var u := (j-4.0)/4.0
			var curve := sin(j*4.782+layer*2.353)
			var v := cos(j*8.97+layer*3.23)
			var spread := u*(.113+layer*.016)
			var depth := layer*.022 + .014*v
			var fall := .662 - absf(u)*.106 + curve*.059 - layer*.046
			var path := [Vector3(u*.035,.069,-.054),Vector3(u*.074,.033,depth+.004),
				Vector3(u*.097,-.078,depth+.045),Vector3(spread-.014,-.185,depth+.081),
				Vector3(spread-.032,-fall*.579,depth+.114),
				Vector3(spread-.062+v*.033,-fall*.8,depth+.124),
				Vector3(spread-.1+curve*.065,-fall,depth+.126+v*.072)]
			var col := HAIR.lerp(GLEAM, .24+.22*v)
			_strand(path,[.014,.026,.029,.036,.029,.018,.0002],col,.42,Vector3.BACK,8)
			if layer==2:
				var shine := []
				for i in range(1,6):
					shine.append(path[i]+Vector3(.007,0,.012))
				_strand(shine,[.001,.003,.002,.002,.0002],GLEAM,.27,Vector3.BACK)
		_finish(lock)

func _leg(side: int) -> void:
	var thigh := _joint(pelvis,Vector3(side*.087,0,0))
	var shin := _joint(thigh,Vector3(0,-.443,0))
	var foot := _joint(shin,Vector3(0,-.435,0))
	thighs.append(thigh)
	calves.append(shin)
	feet.append(foot)
	# One continuous hakama shell, skinned across the knee.
	_loft([[-.805,.103,.123,0,0,.4],[-.799,.151,.165],[-.768,.147,.162],
		[-.72,.142,.158],[-.645,.139,.155],[-.565,.134,.148],
		[-.516,.13,.143],[-.487,.13,.142],[-.468,.128,.143],
		[-.447,.127,.144],[-.418,.125,.144],[-.385,.126,.145],
		[-.36,.128,.146],[-.307,.129,.147,-.007],[-.242,.133,.148,-.009],
		[-.19,.129,.147],[-.111,.124,.144],[-.058,.112,.145],
		[.012,.099,.131],[.043,.083,.107],[.066,.039,.07]],INK,72,10,.029)
	_loft([[-.8,.153,.167],[-.787,.152,.166]],FOLD,72,10,.03)
	_loft([[-.785,.151,.165],[-.782,.151,.165]],EDGE,72,10,.03)
	_loft([[-.761,.15,.165],[-.755,.15,.165]],FOLD,72,10,.029)
	knees.append(_skin(thigh,.443,.118))
	_loft([[-.437,.042,.044],[-.36,.04,.044],[-.288,.052,.075,.015],
		[-.169,.066,.078,.019],[-.113,.064,.065],[-.052,.001,.006]],FOLD)
	for i in 7:
		var y := -.425+.021*i
		var r := .043+.002*i
		_loft([[y,r,.047+i*.003],[y+.009,r+.002,.052+i*.003],[y+.013,r,.049+i*.003]],EDGE)
	_finish(shin)
	_loft([[-.078,.05,.132,-.061],[-.069,.056,.141,-.065],[-.053,.059,.137,-.063],
		[-.047,.051,.135,-.06]],Color("8f704c"))
	_loft([[-.05,.051,.132,-.061],[-.022,.055,.136,-.061],
		[.004,.051,.103,-.038],[.044,.043,.057],[.077,.04,.044]],FOLD)
	for s in [-1,1]:
		_line([Vector3(0,-.023,-.18),Vector3(.024*s,.003,-.129),Vector3(.044*s,.008,-.085),
			Vector3(.053*s,-.049,-.062)],[.007,.01,.012,.009],Color("ae8252"))
	_finish(foot)

func _arm(side: int) -> void:
	var arm := _joint(spine,Vector3(.201*side,.435,.001))
	var elbow := _joint(arm,Vector3(0,-.303,0))
	arms.append(arm)
	elbows.append(elbow)
	if side == 1:
		_loft([[-.566,.029,.036],[-.527,.031,.039],[-.474,.037,.044],
			[-.414,.048,.055,-.006],[-.376,.05,.058,-.003],[-.338,.049,.051,.004],
			[-.319,.044,.049,.006],[-.305,.042,.047,.009],[-.291,.042,.049,.009],
			[-.248,.045,.05],[-.203,.055,.071,-.002],[-.142,.06,.069],
			[-.082,.062,.065],[-.045,.071,.079],[-.006,.08,.088],
			[.031,.077,.081],[.066,.055,.062,0,-.014],[.081,.031,.042,0,-.033],
			[.087,.001,.001,0,-.042]],SKIN)
		_line([Vector3(.06,.003,-.046),Vector3(.047,-.063,-.042),Vector3(.022,-.104,-.058)],
			[.001,.003,.0001],SKIN.darkened(.12))
	else:
		_loft([[-.384,.086,.087],[-.368,.141,.137],[-.322,.123,.138],
			[-.258,.101,.12],[-.21,.117,.128],[-.158,.103,.116],
			[-.089,.111,.126],[-.026,.108,.124],[.033,.098,.117],
			[.076,.074,.103,0,.018],[.098,.052,.071,0,.049],[.108,.001,.001,0,.058]],INK,40,8,.019)
		_loft([[-.372,.144,.144],[-.362,.144,.144],[-.347,.139,.145]],EDGE,40,8,.018)
		_crest(Vector3(-.119,-.118,.011),Vector3(0,0,-.035),Vector3(0,.036,0))
		_crest(Vector3(-.034,-.115,.126),Vector3(-.029,0,-.008),Vector3(0,.032,0))
	if side==1:
		forearm = _skin(arm,.303,.059)
	else:
		_finish(arm)
		_loft([[-.264,.028,.036],[-.221,.032,.04],[-.173,.037,.044],[-.112,.05,.057]],SKIN)
		_loft([[-.212,.064,.085],[-.197,.109,.123],[-.146,.107,.119],
			[-.057,.114,.123],[.017,.105,.124],[.106,.081,.079]],INK,48,9,.018)
		_loft([[-.21,.081,.091],[-.197,.111,.126],[-.173,.111,.125]],FOLD,48,9,.018)
		_loft([[-.193,.112,.127],[-.189,.112,.127]],EDGE,48,9,.018)
	_loft([[-.267,.032,.04],[-.243,.036,.043],[-.19,.04,.046],[-.179,.041,.047]],LACQUER)
	for i in 4:
		var y := -.26+i*.022
		_loft([[y,.035+.003*i,.043+.002*i],[y+.008,.036+.003*i,.045+.002*i]],CORD if i==1 else EDGE)
	_ell(Vector3(.006*side,-.3,0),Vector3(.039,.051,.04),SKIN)
	for i in 4:
		_ell(Vector3(-.017*side,-.323+absf(i-1.5)*.004,(i-1.5)*.022),Vector3(.028,.023,.012),SKIN)
	_ell(Vector3(-.027*side,-.294,-.028),Vector3(.023,.023,.029),SKIN)
	_finish(elbow)

func _belt() -> void:
	_loft([[-.158,.09,.103],[-.125,.175,.142],[-.088,.2,.158],[-.031,.196,.158],
		[.047,.18,.147],[.113,.164,.13],[.131,.15,.124]],FOLD,56,11,.017)
	_loft([[-.041,.205,.166],[-.022,.205,.166],[.008,.202,.167],
		[.045,.192,.156],[.078,.189,.15],[.096,.182,.147],[.104,.17,.14]],LACQUER)
	for strand in 4:
		var path := []
		for j in 49:
			var a := TAU*j/48.0
			var b := .018*sin(a*2.0+strand)+.007*sin(a*3.0)-.005
			path.append(Vector3(.211*sin(a),.027+b+strand*.008,-.174*cos(a)))
		_wire(path,.005,BRASS.darkened(.15) if strand==2 else CORD)
	for s in [-1,1]:
		_ell(Vector3(.084+s*.025,.021,.164),Vector3(.032,.022,.02),CORD)
		_ell(Vector3(.085+s*.017,.011,.178),Vector3(.009,.018,.009),BRASS)
	_finish(pelvis)
	for side in [-1,1]:
		var ribbon := _joint(pelvis,Vector3(.084,.019,.17))
		ribbons.append(ribbon)
		var rows := []
		for j in 13:
			var u := j/12.0
			var pt := Vector3(side*(.014+.046*u)+sin(u*6)*.017,-u*(.464+.091*side),.046*sin(u*3)+.044*u)
			var edge := Vector3(.019,0,.013*sin(u*8))
			rows.append([pt-edge,pt,pt+edge])
		_surface(rows,CORD if side==-1 else Color("742235"),false)
		_surface([rows[-3],rows[-2]],BRASS,false)
		_finish(ribbon)
	sheath = _joint(pelvis,Vector3(-.224,.038,-.244))
	sheath.rotation = Vector3(.29,-.082,0)
	_line([Vector3.ZERO,Vector3(0,0,.01),Vector3(0,.01,.49),Vector3(0,.046,.956),
		Vector3(0,.048,.96)],[.026,.033,.031,.026,.001],LACQUER,.72,Vector3.RIGHT,12)
	for z in [0,.106,.122,.16,.88,.93]:
		var at := Vector3(0,z*z*.05,z)
		_line([at,at+Vector3.BACK*.014],[.034,.034],BRASS if z!=.16 else CORD,.75,Vector3.RIGHT,12)
	_finish(sheath)

func _blade() -> void:
	sword = _joint(elbows[1],Vector3(0,-.312,0))
	guard = _joint(sword,Vector3(0,0,-.138))
	tip = _joint(sword,Vector3(0,.052,-1.16))
	_line([Vector3(0,0,.154),Vector3(0,0,.144),guard.position],[.001,.021,.021],LACQUER,.78,Vector3.RIGHT,12)
	for k in 11:
		var z := .135-.024*k
		for s in [-1,1]:
			_wire([Vector3(0,.02,z),Vector3(.016*s,.009,z-.006),Vector3(.016*s,-.009,z-.018),
				Vector3(0,-.02,z-.024)],.0033,Color("84584b"))
	_finish(sword)
	for z in [.145,-.123,-.158]:
		_line([Vector3(0,0,z+.008),Vector3(0,0,z-.008)],[.023,.023],BRASS,.86,Vector3.RIGHT,12)
	_line([Vector3(0,0,-.132),Vector3(0,0,-.138),Vector3(0,0,-.143),
		Vector3(0,0,-.148)],[.023,.073,.073,.022],BRASS,.92,Vector3.UP,24)
	var edge := []
	var ridge := []
	for j in 21:
		var u := j/20.0
		var p := Vector3(0,u*u*.052,-.154-1.006*u)
		var width := .027-.007*u
		if j == 20:
			width = .0008
		var a := p+Vector3.UP*width*.65
		var b := p+Vector3.DOWN*width*.84
		var c := p+Vector3.RIGHT*.005
		var d := p+Vector3.LEFT*.005
		ridge.append([d,a,c])
		edge.append([c,b,d])
	_surface(ridge,Color("86a1be"),false)
	_surface(edge,Color("eaf8ff"),false)
	_finish(sword,true)

func pose(dt: float, speed: float, action: String, t: float) -> void:
	time += dt
	stride = fmod(stride+dt*(5.2+minf(speed,8.0)*1.37),TAU)
	var run := clampf(speed*.19,0,1)
	gait = move_toward(gait,run if action=="" else run*.29,dt*8)
	var step := sin(stride)*gait
	var breath := sin(time*2.48)
	var wave := sin(PI*t)
	var drop := .0
	var roll := .0
	var yaw := -.218 + .22*step
	var pitch := -.061-.23*gait+.016*breath
	var stance := .168-.068*gait
	var crouch := .12
	var lean := .127*(1-gait)
	var push := .0
	var guard_up := Vector3(.266,-1,.086+.49*step+.39*gait)
	var guard_lo := Vector3(.04,-.93,-.38-.45*gait+.39*step)
	var free_up := Vector3(-.345,-1,.07-.62*step)
	var free_lo := Vector3(.14,-.96,-.52-.64*gait-.61*step)
	var aim := Vector3(.83-.1*gait,-.46+.17*gait,.69+.32*gait)
	var spin := .0
	var blade_turn := .0
	var head_tilt := .0
	var fade := smoothstep(0,.19,t)*(1.0-smoothstep(.68,1.0,t))
	var cut := smoothstep(.236,.604,t)
	var weight := 0.0
	var right_a := guard_up
	var right_b := guard_lo
	var left_a := free_up
	var left_b := free_lo
	var tip_dir := aim
	var dead := .0
	match action:
		"light1","light2","light3","heavy","blink","storm":
			var dir := -1.0 if action=="light2" else 1.0
			var arc := (1-2*cut)*dir
			var z := -sin(PI*cut)
			weight = fade
			yaw += fade*(-.65*arc+.271)
			pitch -= .21*wave
			roll = -.15*arc*wave
			crouch += .43*wave
			lean = .41*wave*dir
			stance += .3*wave
			push = .17*wave
			right_a = Vector3(.71*arc-.31,-.08+.18*arc,z-.64)
			right_b = Vector3(.93*arc-.19,.05+.26*arc,z-.62)
			left_a = Vector3(-.68,-.64,.56+z*.08)
			left_b = Vector3(.12,-.61,.55)
			tip_dir = Vector3(1.22*arc,.065+arc*.42,z+.07)
			blade_turn = arc*.9
			if action=="heavy":
				var lift := (1-2*cut)
				yaw = -.39*lift*fade
				pitch += fade*(lift*.25+.08)
				right_a = Vector3(-.15,maxf(-.32,lift*.8),-.47)
				right_b = Vector3(-.18,maxf(-.33,lift-.1),-.74)
				left_a = Vector3(.33,maxf(-.38,lift*.67),-.58)
				left_b = Vector3(.34,maxf(-.31,lift*.84),-.63)
				tip_dir = Vector3(.18*lift,.32+lift*.77,z+.65*lift-.27)
			if action=="light3" or action=="storm":
				spin = TAU*(.76*smoothstep(.015,.38,t)+.24*smoothstep(.32,.48,t))+.68*(2*cut-1)*fade
				yaw = .54*fade - .218*(1-fade)
				pitch -= .125*fade
				right_a = Vector3(.34,.047,-.93)
				right_b = Vector3(.1,.06,-1)
				tip_dir = Vector3(-.19,.11,-1)
				lean *= .3
				stance += .12*fade
			if action=="blink":
				pitch = -.5*fade
				crouch += .3*wave
				yaw += .17*wave
				tip_dir = Vector3(.86*arc+.26,.43,z)
		"parry":
			weight = fade
			right_a = Vector3(.17,-.64,-.66)
			right_b = Vector3(-.45,.63,-.62)
			left_a = Vector3(.41,-.65,-.62)
			left_b = Vector3(.56,.44,-.61)
			tip_dir = Vector3(-.81,.78,-.11)
			yaw += .5*fade
			pitch -= .12*fade
			crouch += .28*fade
			stance += .16*fade
			lean = -.26*fade
		"dodge":
			weight = fade
			pitch -= .68*wave
			yaw -= .37*wave
			roll += .3*wave
			crouch += .84*wave
			stance += .28*wave
			lean = .54*wave
			right_a = Vector3(.6,-.24,.83)
			right_b = Vector3(.41,-.26,.68)
			left_a = Vector3(-.68,-.38,-.47)
			left_b = Vector3(-.15,.1,-.92)
			tip_dir = Vector3(.66,-.42,.86)
		"jump":
			weight = wave
			crouch += wave*.83
			pitch -= wave*.14
			lean += wave*.53
			right_a = Vector3(.9,-.47,.33)
			right_b = Vector3(.86,-.26,.18)
			left_a = Vector3(-1,-.7,-.1)
			left_b = Vector3(-.4,-.44,-.5)
			tip_dir = Vector3(.76,-.22,.53)
		"heal":
			weight = fade
			pitch += .12*wave
			head_tilt = .3*fade
			left_a = Vector3(-.03,-.78,-.56)
			left_b = Vector3(.51,.81,.14)
		"hurt":
			weight = wave
			pitch += .58*wave
			roll += .28*wave
			head_tilt = .2*wave
			crouch += .39*wave
			right_a = Vector3(.88,-.56,-.37)
			left_a = Vector3(-.83,-.43,-.57)
		"dead":
			dead = smoothstep(0,.86,t)
			weight = dead
			pitch = .06*dead
			head_tilt = -.23*dead
			yaw = lerpf(yaw,-.085,dead)
			lean *= 1.0-dead
			crouch += .18*dead
			right_a = Vector3(.8,-.66,-.18)
			right_b = Vector3(.82,-.6,.06)
			left_a = Vector3(-.48,-.8,.01)
			tip_dir = Vector3(.89,.24,-.01)
	drop = (1.0-cos(crouch)*cos(stance)*cos(lean))*.77
	if action=="jump":
		drop = .048*wave
	var altitude := .952 - drop + .003*breath + gait*(.079*cos(stride*2)-.081)
	pelvis.position = Vector3(.04*step+.046*roll,lerpf(altitude,.16,dead),-push)
	pelvis.rotation = Vector3(dead*1.55,spin+yaw*.38,roll*.4)
	spine.rotation = Vector3(pitch,yaw*.62,roll*.6)
	head.rotation = Vector3(-pitch*.63+head_tilt-.05,-yaw*.67,-roll*.66)
	for i in 2:
		var sign_side := i*2-1
		var lift := maxf(0,-sign_side*cos(stride))*gait
		var hip := crouch + sign_side*(lean+.61*step) + .2*lift
		var knee := -2*crouch-.92*lift
		thighs[i].rotation = Vector3(hip,.09*sign_side-yaw*.21,stance*sign_side)
		calves[i].rotation.x = knee
		knees[i].set_bone_pose_rotation(1,calves[i].quaternion)
		feet[i].rotation = Vector3(-hip-knee-.42*lift,.11*sign_side,-stance*sign_side)
	# Settle the lowest foot on the contact plane throughout the stride.
	if action!="jump":
		var low := 10.0
		for i in 2:
			var foot_xform := pelvis.transform*thighs[i].transform*calves[i].transform*feet[i].transform
			for z in [-.16,.035]:
				low = minf(low,(foot_xform*Vector3(0,-.076,z)).y)
		pelvis.position.y += .088*dead-low
	# Critical damping smooths movement between independent poses.
	var target_drag := Vector3(-.42*gait-.29*weight, -.37*yaw, .09*yaw+.08*step-.44*sin(spin*.48))
	var h := minf(dt,.05)
	var temp := (drag_rate+(drag-target_drag)*13.0)*h
	var k := exp(-13.0*h)
	drag_rate = (drag_rate-13.0*temp)*k
	drag = target_drag+(drag-target_drag+temp)*k
	for i in 2:
		ribbons[i].rotation.x = lerpf(-.24-.05*sin(time*3+i)+drag.x*1.25-.51*maxf(0,step),.14,dead)
		ribbons[i].rotation.z = .12*sin(time*3.2+i)-drag.y
	sheath.rotation.x = lerpf(.24+gait*.047*cos(2*stride),-1.31,dead)
	sheath.rotation.y = -.082-.42*dead
	for j in locks.size():
		var drift := time*2.18+j*.77
		locks[j].rotation = Vector3(lerpf(-.095+drag.x+.043*cos(drift)+drag_rate.x*.01*j,.25+.03*j,dead),
			.087*cos(drift)+drag.y,.102*sin(drift)+drag.z+.009*drag_rate.z*j)
	_pose_arm(0,free_up.lerp(left_a,weight),free_lo.lerp(left_b,weight))
	_pose_arm(1,guard_up.lerp(right_a,weight),guard_lo.lerp(right_b,weight))
	forearm.set_bone_pose_rotation(1,elbows[1].quaternion)
	var direction := aim.normalized().slerp(tip_dir.normalized(),weight)
	# Blend the end of broad cuts into a horizontal recovery above the ground.
	var body := pelvis.transform*spine.transform
	var grip := body*arms[1].transform*elbows[1].transform*sword.position
	var blade_dir := body.basis*direction
	var ymin := clampf((.07-grip.y)/1.16,-1.0,.05)
	if blade_dir.y<ymin:
		var flat := Vector3(blade_dir.x,0,blade_dir.z).normalized()
		blade_dir = flat*sqrt(1.0-ymin*ymin)+Vector3.UP*ymin
		direction = body.basis.inverse()*blade_dir
	var vertical := Vector3.UP if absf(direction.y)<.986 else Vector3.BACK
	var facing := Basis.looking_at(direction,vertical)*Basis(Vector3.FORWARD,blade_turn)
	sword.basis = elbows[1].basis.inverse()*arms[1].basis.inverse()*facing

func _pose_arm(i: int, upper: Vector3, lower: Vector3) -> void:
	arms[i].basis = Basis(Quaternion(Vector3.DOWN,upper.normalized()))
	elbows[i].basis = arms[i].basis.inverse()*Basis(Quaternion(Vector3.DOWN,lower.normalized()))
