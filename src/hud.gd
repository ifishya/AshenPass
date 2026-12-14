extends Control
## Ashen Pass · The HUD reads game state only. Input belongs to the director.
const GOLD = Color("dfbd80")
const AMBER = Color("ffdf9c")
const JADE = Color("92d9b1")
const SCARLET = Color("d54b37")
const PAPER = Color("fff5de")
const MUTE = Color("bdbcb5")
const INK = Color("07121a")
const DARK = Color("071018")
const SHADOW = Color("03070a")
var game
var brush := SystemFont.new()
var text_font := SystemFont.new()
var roman := SystemFont.new()
var clock := 0.0
var w := 1600.0
var h := 900.0
var center := Vector2.ZERO
var map_origin: Vector2
var map_scale := 1.0
var damage_memory := 0.0
var last_state := ""
var shown := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	brush.font_names = PackedStringArray(["KaiTi","SimSun","Microsoft YaHei"])
	text_font.font_names = PackedStringArray(["Microsoft YaHei","SimSun"])
	roman.font_names = PackedStringArray(["Georgia","Times New Roman"])
	for f in [brush,text_font,roman]:
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY

func _process(dt: float) -> void:
	clock += dt
	if game != null:
		if last_state!=game.state:
			last_state=game.state
			shown=0
		shown+=dt
		if last_state=="play":
			damage_memory=move_toward(maxf(damage_memory,game.hp),game.hp,dt*game.maxhp*.34)
	queue_redraw()

func _draw() -> void:
	if game == null:
		return
	w = size.x
	h = size.y
	center = size*.5
	match game.state:
		"title":
			_menu(false)
		"pause":
			_menu(true)
		"dead","win":
			_fate(game.state=="win")
		"play":
			_field()
		"map":
			_atlas()

func _fade(c: Color, alpha: float) -> Color:
	return Color(c,clampf(alpha,0,1))

func _wash(x: float, y: float, width: float, height: float, a: Color, b: Color, horizontal := true) -> void:
	if width<.1 or height<.1:
		return
	var points := PackedVector2Array([Vector2(x,y),Vector2(x+width,y),Vector2(x+width,y+height),Vector2(x,y+height)])
	var colors := PackedColorArray([a,b,b,a] if horizontal else [a,a,b,b])
	draw_polygon(points,colors)

func _veil(x: float, y: float, width: float, height: float, c: Color) -> void:
	var clear := _fade(c,0)
	_wash(x-width*.5,y-height*.5,width*.25,height,clear,c)
	draw_rect(Rect2(x-width*.25,y-height*.5,width*.5,height),c)
	_wash(x+width*.25,y-height*.5,width*.25,height,c,clear)

func _text(p: Vector2, msg: String, px: int, c: Color = PAPER, f: Font = null, align := 0, shade := true) -> void:
	if msg.is_empty():
		return
	if f==null:
		f=text_font
	var b := f.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	var pt := p + Vector2(-(align+1)*b.x*.5,(f.get_ascent(px)-f.get_descent(px))*.5)
	pt = pt.round()
	if shade:
		draw_string_outline(f,pt + Vector2(0,1),msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px,3,_fade(SHADOW,.68*c.a))
	draw_string(f,pt,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _line(a: Vector2, b: Vector2, col: Color, width := 1.0) -> void:
	draw_line(a,b,col,width,true)

func _diamond(p: Vector2, r: float, col: Color, solid := false, width := 1.0) -> void:
	var q := PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)])
	if solid:
		draw_colored_polygon(q,col)
	else:
		q.append(q[0])
		draw_polyline(q,col,width,true)

func _crest(p: Vector2, r: float, col: Color) -> void:
	for i in 4:
		_diamond(p+Vector2.from_angle(i*PI*.5)*r,r*.85,col,true)

func _ray(p: Vector2, span: float, c: Color, thickness := 1.0) -> void:
	_wash(p.x-span,p.y,span,thickness,_fade(c,0),c)
	_wash(p.x,p.y,span,thickness,c,_fade(c,0))

func _flourish(p: Vector2, length: float, c: Color) -> void:
	_ray(p,length,c)
	_diamond(p,7,INK,true)
	_diamond(p,6,c)
	_diamond(p,2.6,c,true)
	for s in [-1,1]:
		_diamond(p+Vector2(17*s,0),2.5,c,true)
		_line(p+Vector2(24*s,-3),p+Vector2(51*s,-3),_fade(c,.42))

func _seal(p: Vector2, glyph: String) -> void:
	draw_rect(Rect2(p-Vector2(18,20),Vector2(36,40)),Color("b53323"))
	draw_rect(Rect2(p-Vector2(15,17),Vector2(30,34)),_fade(PAPER,.73),false,1.25)
	_text(p,glyph,25,PAPER,brush,0,false)

func _ink_ring(p: Vector2, radius: float, col: Color) -> void:
	# Broken brush circle behind the title, tapered at the opening.
	for i in 9:
		var path := PackedVector2Array()
		var start := -.6+i*.071
		var finish := 5.52-i*.093
		for j in 125:
			var t := j/124.0
			var a := lerpf(start,finish,t)
			var rad := radius+(i-4)*(1.4+1.9*sin(t*PI))+.6*sin(14*a+i)+.95*sin(7*a+2)
			path.append(p+Vector2.from_angle(a)*rad)
		draw_polyline(path,_fade(col,col.a*(.4+.3*sin(i*4.31))),2.9,true)
	draw_arc(p,radius+21,-1.45,3.87,96,_fade(col,col.a*.82),1.1,true)
	for i in 3:
		_diamond(p+Vector2.from_angle(-1.5-i*.067)*(radius+21),4-i,col,true)

func _menu(pause: bool) -> void:
	var x := w*.205
	var y := h*.47
	_wash(0,0,x*1.24,h,_fade(DARK,.98),_fade(INK,.89))
	_wash(x*1.24,0,w*.36,h,_fade(INK,.89),_fade(INK,0))
	_wash(0,h-148,w,148,_fade(DARK,0),_fade(DARK,.91),false)
	if pause:
		draw_rect(Rect2(0,0,w,h),_fade(DARK,.19))
		_ink_ring(Vector2(x,y-168),110,_fade(GOLD,.21))
		_text(Vector2(x,y-177),"暂   歇",71,PAPER,brush)
		_text(Vector2(x,y-102),"第 一 章    ·    失 钟 谷",18,GOLD)
		_manual()
	else:
		_ink_ring(Vector2(x,y-158),149,_fade(GOLD,.23))
		for i in 35:
			var a := i*3.4
			var pt := Vector2(x+sin(a)*230+9*cos(clock*.31+a),y+90-fposmod(192*i+clock*(3+i%6),430.0))
			draw_circle(pt,.8+fposmod(i*.728,1.35),_fade(AMBER,.18+.16*sin(clock+a)))
		_text(Vector2(x,y-287),"第  一  章      ·      失  钟  谷",17,GOLD)
		_text(Vector2(x-98,y-177),"烬",151,PAPER,brush)
		_text(Vector2(x+68,y-177),"渡",151,PAPER,brush)
		_seal(Vector2(x+161,y-136),"仁")
		_text(Vector2(x,y-60),"A  S  H  E  N      P  A  S  S",21,AMBER,roman)
	_flourish(Vector2(x,y+5),205,_fade(GOLD,.72))
	var labels := ["继续","返回标题","退出游戏"] if pause else ["继续旅途" if game.has_save else "踏入异境","操作与设置","退出游戏"]
	for i in 3:
		var cy := y+71+68*i
		var on: bool = game.choice==i
		if on:
			_veil(x,cy,382,54,_fade(Color("d5af71"),.105+.023*sin(clock*2.7)))
			for s in [-1,1]:
				_ray(Vector2(x,cy+27*s),190,_fade(GOLD,.63))
				var mark := Vector2(x+s*(108+3*sin(clock*2.7)),cy)
				_diamond(mark,6.5,AMBER)
				_diamond(mark,3,AMBER,true)
				_line(mark+Vector2(7*s,0),mark+Vector2(20*s,0),GOLD)
		_text(Vector2(x,cy),labels[i],34 if on else 28,AMBER if on else MUTE,brush)
	_text(Vector2(x,y+286),"W / S   或   ↑ ↓    选择         Enter    确认",16,MUTE)
	_ray(Vector2(w*.5,h-78),w*.49,_fade(GOLD,.36))
	var opts := ["流畅","均衡","精致"]
	_text(Vector2(62,h-40),"F2    画质   "+str(opts[clampi(game.quality,0,2)])+"          F11    全屏          M    声音   "+("关闭" if game.sound.muted else "开启"),17,PAPER,null,-1)
	_text(Vector2(w-62,h-40),"Esc    返回" if pause else "A S H E N   P A S S     /     I",17,GOLD,text_font if pause else roman,1)

func _manual() -> void:
	var x := w*.65
	var y := h*.47
	_veil(x,y,974,604,_fade(DARK,.81))
	for s in [-1,1]:
		_ray(Vector2(x,y+s*302),480,_fade(GOLD,.64))
	_text(Vector2(x,y-245),"行  旅  手  记",36,AMBER,brush)
	_flourish(Vector2(x,y-202),285,_fade(GOLD,.61))
	var keys := ["W A S D","鼠标","Shift","空格","Ctrl","1","X","Tab","左键 / J","右键 / K","Q / 中键","F","E","R","F3","Esc"]
	var moves := ["移动","转动视角","疾跑","闪避","跳跃","饮药","交互","地图","三连击","重斩","锁定目标","弹反","瞬斩   ·   25 剑意","剑雨   ·   60 剑意","显示帧数","暂停 / 返回"]
	for i in keys.size():
		var p := Vector2(x-246+int(i/8)*322,y-149+(i%8)*50)
		_text(p,keys[i],19,GOLD,null,1)
		_diamond(p+Vector2(23,0),2,_fade(GOLD,.62),true)
		_text(p+Vector2(48,0),moves[i],20,PAPER,null,-1)
	_line(Vector2(x-21,y-158),Vector2(x-21,y+219),_fade(GOLD,.25))
	_text(Vector2(x,y+260),"滚轮  调整视距       T  篝火切换时辰       F12  截图",17,GOLD)

func _fate(won: bool) -> void:
	var col := GOLD if won else SCARLET
	var f := smoothstep(.0,.65,shown)
	draw_rect(Rect2(0,0,w,h),_fade(DARK,.28+.24*f))
	_wash(0,center.y-215,w,215,_fade(INK,0),_fade(INK,.69*f),false)
	_wash(0,center.y,w,215,_fade(INK,.69*f),_fade(INK,0),false)
	_ink_ring(center,172,_fade(col,.31*f))
	_text(center-Vector2(0,106),"第 一 章    ·    失 钟 谷",19,_fade(GOLD,f))
	_text(center-Vector2(0,15),"钟 声 再 起" if won else "身   殁",98,_fade(AMBER if won else Color("ef5340"),f),brush)
	_flourish(center+Vector2(0,69),308,_fade(col,.83*f))
	_text(center+Vector2(0,119),"Enter    继续探索" if won else "魂归篝火",23,_fade(PAPER,f))


func _bar(p: Vector2, length: float, thick: float, f: float, col: Color, delayed := 0.0) -> void:
	draw_rect(Rect2(p-Vector2(2,2),Vector2(length+4,thick+4)),_fade(SHADOW,.87))
	_line(p-Vector2(2,2),p+Vector2(length+2,-2),_fade(GOLD,.55))
	_line(p+Vector2(-2,thick+2),p+Vector2(length+2,thick+2),_fade(GOLD,.45))
	if delayed>f:
		draw_rect(Rect2(p,Vector2(length*clampf(delayed,0,1),thick)),_fade(AMBER,.7))
	var filled := length*clampf(f,0,1)
	if filled>.5:
		_wash(p.x,p.y,filled,thick,col.darkened(.24),col,false)
		_line(p,p+Vector2(filled,0),col.lightened(.29))
		_line(p+Vector2(filled,0),p+Vector2(filled,thick),_fade(PAPER,.85),1.25)

func _status() -> void:
	_wash(0,0,w,164,_fade(DARK,.62),_fade(DARK,0),false)
	var crest := Vector2(70,68)
	_bar(Vector2(100,40),276,13,game.hp/float(game.maxhp),Color("d54135"),damage_memory/float(game.maxhp))
	_bar(Vector2(100,63),242,9,game.sp/100.,Color("69c095"))
	_bar(Vector2(100,82),212,8,game.focus/100.,Color("e6b95c"))
	for mark in [.25,.60]:
		var x: float = 100+mark*212
		_line(Vector2(x,82),Vector2(x,91),INK,2)
		_diamond(Vector2(x,92),2.9,GOLD,true)
	_diamond(crest,43,_fade(INK,.92),true)
	_diamond(crest,43,GOLD)
	_diamond(crest,37,_fade(GOLD,.48))
	_crest(crest,13,AMBER)
	_text(Vector2(394,46),"%d / %d"%[maxi(ceili(game.hp),0),game.maxhp],18,PAPER,roman,-1)
	_text(Vector2(72,125),"Lv. %d"%game.level,19,AMBER,roman)

	_ember(Vector2(w-193,53),10,AMBER)
	_text(Vector2(w-172,53),"余烬",17,MUTE,null,-1)
	_text(Vector2(w-47,53),str(game.money),23,PAPER,roman,1)
	if game.fps_show:
		_text(Vector2(w-47,101),str(roundi(Engine.get_frames_per_second()))+" FPS",17,JADE,roman,1)

func _ember(p: Vector2, r: float, col: Color) -> void:
	var a := PackedVector2Array([p+Vector2(.18,-1.53)*r,p+Vector2(.29,-.67)*r,p+Vector2(.84,.08)*r,p+Vector2(.56,.85)*r,p+Vector2(-.16,1.13)*r,p+Vector2(-.76,.59)*r,p+Vector2(-.89,-.29)*r,p+Vector2(-.39,-.12)*r])
	draw_colored_polygon(a,col)
	_diamond(p+Vector2(0,.41*r),r*.45,DARK,true)

func _skills() -> void:
	_wash(0,h-154,w,154,_fade(DARK,0),_fade(DARK,.55),false)
	for i in 3:
		var p := Vector2(70+i*94,h-91)
		var ok: bool = [game.flasks>0,game.focus>=25,game.focus>=60][i]
		var c := JADE if i==0 else AMBER
		if not ok:
			c = Color("999b99")
		_diamond(p,38,_fade(DARK,.86),true)
		_diamond(p,38,c)
		_diamond(p,33,_fade(c,.34))
		match i:
			0:
				draw_circle(p+Vector2(0,6),10,c,true,-1,true)
				draw_circle(p+Vector2(0,-5),6.5,c,true,-1,true)
				_line(p+Vector2(-4,-14),p+Vector2(4,-14),c,4)
				_line(p+Vector2(-7,-1),p+Vector2(7,-1),DARK,2)
				_diamond(p+Vector2(0,7),4,DARK)
				_text(p+Vector2(27,19),str(game.flasks),20,PAPER,roman)
			1:
				draw_arc(p,14,-.51,3.04,32,c,2,true)
				draw_arc(p,13,2.79,4.95,24,c,1,true)
				draw_colored_polygon(PackedVector2Array([p+Vector2(-18,14),p+Vector2(4,-7),p+Vector2(19,-14),p+Vector2(-3,6)]),c)
			2:
				for j in [-1,0,1]:
					var q := p+Vector2(9*j,-4*absf(j))
					_line(q-Vector2(0,13),q+Vector2(0,11),c,2)
					_line(q-Vector2(3,7),q+Vector2(3,-7),c,1.6)
					_diamond(q+Vector2(0,10),3.8,c,true)
		_text(p+Vector2(0,54),["1  饮药","E  瞬斩","R  剑雨"][i],17,PAPER if ok else MUTE)

func _target() -> Vector2:
	var hero := Vector2(game.p.x,game.p.z)
	if game.seals==3:
		return Vector2(0,-52)
	if game.seals==1 or (game.seals==0 and hero.x>0):
		return Vector2(50,0)
	return Vector2(-50,0)

func _compass() -> void:
	var at := Vector2(center.x,50)
	var reach := 206.0
	var span := deg_to_rad(63)
	var bearing := -float(game.yaw)

	_ray(at,reach+52,_fade(GOLD,.82))
	for i in 36:
		var d := wrapf(deg_to_rad(i*10)-bearing,-PI,PI)
		if absf(d)>span:
			continue
		var q := at+Vector2(d/span*reach,0)
		var c := _fade(PAPER,1-.61*absf(d/span))
		_line(q,q-Vector2(0,9 if i%3==0 else 5),c)
		if i%9==0:
			_text(q+Vector2(0,17),["N","E","S","W"][int(i/9)],16,c,roman)
	_diamond(at,5,PAPER,true)
	if game.won:
		return
	var target := _target()
	var off := target-Vector2(game.p.x,game.p.z)
	var d := wrapf(atan2(off.x,-off.y)-bearing,-PI,PI)
	var side := clampf(d/span,-1,1)
	var goal := at+Vector2(side*reach,0)
	_diamond(goal,11,INK,true)
	_diamond(goal,10,GOLD)
	_diamond(goal,5.5,AMBER,true)
	if absf(d)>span:
		var edge := goal+Vector2(side*15,0)
		_line(edge-Vector2(0,5),edge+Vector2(7*side,0),AMBER,2)
		_line(edge+Vector2(0,5),edge+Vector2(7*side,0),AMBER,2)
	var name_goal := "王城" if game.seals==3 else ("西钟印" if target.x<0 else "东钟印")
	_text(goal-Vector2(0,25),name_goal+"  "+str(roundi(off.length()))+" m",17,AMBER)

func _enemies() -> void:
	var camera: Camera3D = game.camera
	if camera==null or not camera.is_inside_tree():
		return
	for i in game.enemies.size():
		var e = game.enemies[i]
		if e.hp<=0 or e.act=="dead":
			continue
		var locked: bool = i==game.locked
		var boss: bool = e.kind==2
		if boss and game.boss_active:
			var length := minf(w*.45,755)
			var base := Vector2((w-length)*.5,h-71)
			_veil(center.x,base.y-30,length*.91,44,_fade(DARK,.36))
			_text(base+Vector2(length*.5,-31),"灰  冠  王",31,PAPER,brush)
			_bar(base,length,12,e.hp/float(e.maxhp),Color("bb3528"))
			for s in [0,1]:
				var edge := base+Vector2(length*s,6)
				_diamond(edge,10,INK,true)
				_diamond(edge,9,GOLD)
				_diamond(edge,4.5,AMBER,true)
		var dist: float = game.p.distance_to(e.p)
		if not locked and dist>14:
			continue
		if camera.is_position_behind(e.p):
			continue
		var at := camera.unproject_position(e.p+Vector3.UP*(3.52 if boss else 2.33))
		if not boss and (locked or dist<=9 or e.hp<e.maxhp):
			_bar(at-Vector2(44,0),88,5,e.hp/float(e.maxhp),Color("d84e40"))
		if e.act in ["attack","cast","slam"] and e.t<.62 and e.t>.18:
			var pc := SCARLET if e.act=="slam" else GOLD
			var q := at+Vector2(0,27)
			draw_arc(q,15,0,TAU,36,_fade(INK,.83),4,true)
			draw_arc(q,15,-PI/2,-PI/2+TAU*clampf((e.t-.18)/.44,0,1),36,pc,3,true)
			_diamond(q,6,pc,true)
			if e.act=="slam":
				_text(q+Vector2(0,34),"震地  ·  跳跃",17,AMBER)
		if e.act=="stun":
			_text(at-Vector2(0,17),"破绽",16,AMBER)
		if locked:
			var aim := camera.unproject_position(e.p+Vector3.UP*(1.7 if boss else 1.2))
			var r := 10+sin(clock*3)
			_diamond(aim,r,_fade(INK,.91),false,3)
			_diamond(aim,r,PAPER,false,1.5)
			draw_circle(aim,2.5,PAPER,true,-1,true)

func _field() -> void:
	if game.flash>0:
		var hot := _fade(Color("971314"),.58*game.flash)
		var clear := _fade(hot,0)
		_wash(0,0,w,.35*h,hot,clear,false)
		_wash(0,.65*h,w,.35*h,clear,hot,false)
		_wash(0,0,w*.22,h,hot,clear)
		_wash(w*.78,0,w*.22,h,clear,hot)
	_status()
	_skills()
	if not game.boss_active:
		_compass()
	_enemies()
	if game.prompt!="":
		var yy := h-181 if game.boss_active else h-120
		var length := maxf(340,text_font.get_string_size(game.prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x+130)
		_veil(center.x,yy,length,46,_fade(INK,.8))
		for s in [-1,1]:
			_ray(Vector2(center.x,yy+23*s),length*.46,_fade(GOLD,.69))
		_text(Vector2(center.x,yy),game.prompt,21,PAPER)
	if game.toast_time>0 and game.toast!="":
		var a := minf(1,game.toast_time*2.4)
		var length := maxf(360,text_font.get_string_size(game.toast,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+185)
		_veil(center.x,143,length,45,_fade(INK,.64*a))
		_text(Vector2(center.x,143),game.toast,20,_fade(AMBER,a))


func _map_pt(x: float, z: float) -> Vector2:
	return map_origin+Vector2(x,z)*map_scale

func _road(points: PackedVector2Array) -> void:
	draw_polyline(points,_fade(INK,.9),9,true)
	draw_polyline(points,_fade(GOLD,.61),4,true)

func _cartography() -> void:
	# Terrain contours, the lake shore and the winding forks of the actual road.
	for hill in [Vector2(-60,-38),Vector2(58,-28),Vector2(52,53),Vector2(-39,76),Vector2(5,-19),Vector2(16,13)]:
		var radius := 22.0 if absf(hill.x)>30 else 14.0
		if hill.y>70:
			radius=15
		for ring in 7:
			var path := PackedVector2Array()
			for j in 101:
				var a := j*TAU/100
				var dist := radius*(.24+ring*.123)*(1+.17*cos(a*3+hill.y)+.1*sin(a*6)+.06*cos(a*11+hill.x))
				var pt: Vector2 = hill + Vector2.from_angle(a)*dist
				path.append(_map_pt(pt.x,pt.y))
			draw_polyline(path,_fade(Color("8fa795"),.13+.017*ring),1,true)
	for i in 36:
		var x := fmod(i*41.237,156)-78
		var z := fmod(i*77.736,146)-61
		if absf(x)<27 or Vector2(x,z).distance_to(Vector2(-51,39))<22:
			continue
		var peak := _map_pt(x,z)
		var c := _fade(Color("a6b29a"),.43)
		var a := 7.0+i%7
		_line(peak-Vector2(a,-a),peak-Vector2(0,a),c)
		_line(peak-Vector2(0,a),peak+Vector2(a,a),c)
		for j in 4:
			_line(peak+Vector2(j,2*j-a+5),peak+Vector2(j-2,2*j-a+9),c)
	var lake := PackedVector2Array()
	for i in 96:
		var a := TAU*i/95.0
		var d := 14+cos(a*4)*1.2+sin(a*7)*.8
		lake.append(_map_pt(-51+d*cos(a),39+d*sin(a)))
	draw_colored_polygon(lake,Color("24505c"))
	draw_polyline(lake,_fade(JADE,.6),1.7,true)
	for i in 5:
		var q := _map_pt(-51+2.1*cos(34*i),34+i*2.6)
		_line(q-Vector2(11,0),q+Vector2(11,0),_fade(JADE,.43))
	var road := PackedVector2Array()
	for z in range(-52,89):
		road.append(_map_pt(sin(z*.085)*3*(1-smoothstep(16,39,abs(z))),z))
	_road(road)
	road.clear()
	for x in range(-50,51):
		road.append(_map_pt(x,19-abs(x)*.38-sin(x*.18)*2))
	_road(road)
	for a in [Vector2(11,62),Vector2(-10,57),Vector2(10,50),Vector2(-12,45),Vector2(20,58),Vector2(-20,51)]:
		var v := _map_pt(a.x,a.y)
		draw_rect(Rect2(v-Vector2(11,9),Vector2(22,18)),Color("7e6b51"))
		draw_rect(Rect2(v-Vector2(11,9),Vector2(22,18)),GOLD,false,1)
	_text(_map_pt(0,55)+Vector2(0,-51),"村 庄",22,PAPER,brush)
	var castle := _map_pt(0,-52)
	for j in 3:
		var pos := castle+Vector2((j-1)*16,4-8*(j%2))
		draw_rect(Rect2(pos-Vector2(7,14),Vector2(14,26)),GOLD)
		draw_rect(Rect2(pos-Vector2(2,7),Vector2(4,9)),INK)
		for i in [-1,1]:
			draw_rect(Rect2(pos+Vector2(5*i-2,-18),Vector2(4,6)),GOLD)
	_text(castle+Vector2(0,32),"王 城",24,PAPER,brush)

func _atlas() -> void:
	draw_rect(Rect2(0,0,w,h),_fade(DARK,.87))
	map_scale = minf(h*.00446,w*.0028)
	var mid := Vector2(w*.622,center.y)
	map_origin = mid-Vector2(0,12.5)*map_scale
	var bounds := Rect2(_map_pt(-91,-69),Vector2(182,163)*map_scale)
	draw_rect(bounds.grow(15),_fade(Color("192e31"),.84))
	draw_rect(bounds.grow(15),_fade(GOLD,.7),false,1)
	draw_rect(bounds.grow(8),_fade(GOLD,.32),false,1)
	for i in [-1,1]:
		for j in [-1,1]:
			var pt := mid+Vector2(i,j)*(bounds.size*.5+Vector2.ONE*15)
			_diamond(pt,7,GOLD,true)
			_diamond(pt,3,DARK,true)
	for i in range(-80,81,20):
		_line(_map_pt(i,-69),_map_pt(i,94),_fade(GOLD,.08))
	for i in range(-60,91,20):
		_line(_map_pt(-91,i),_map_pt(91,i),_fade(GOLD,.08))
	_cartography()
	var north := _map_pt(79,-50)
	draw_arc(north,21,0,TAU,48,_fade(GOLD,.6),1,true)
	for i in 4:
		var dir := Vector2.from_angle(i*PI*.5-PI*.5)
		var cross := dir.orthogonal()*5
		draw_colored_polygon(PackedVector2Array([north+cross,north+dir*(31 if i%2==0 else 23),north-cross]),GOLD if i==0 else _fade(GOLD,.56))
	_text(north-Vector2(0,46),"N",18,GOLD,roman)
	for s in [-1,1]:
		var at := _map_pt(50*s,0)
		var done: bool = (game.seals & (1 if s<0 else 2))!=0
		var col := JADE if done else AMBER
		_diamond(at,18,DARK,true)
		_diamond(at,18,col)
		_crest(at,6.7,col)
		_text(at-Vector2(0,41),("西钟印" if s<0 else "东钟印")+(" · 已取" if done else ""),20,col)
	for pos in game.fires:
		var pt := _map_pt(pos.x,pos.z)
		if pt.distance_to(_map_pt(game.p.x,game.p.z))<28:
			pt.x += 22.0
		draw_circle(pt,14,INK,true,-1,true)
		_ember(pt,8,Color("ff9261"))
	if game.ghost != null:
		var pt := _map_pt(game.ghost.x,game.ghost.z)
		if pt.distance_to(_map_pt(game.p.x,game.p.z))<28:
			pt.x -= 22.0
		_diamond(pt,16,INK,true)
		_diamond(pt,15,SCARLET)
		_ember(pt,8,SCARLET)
	var hero := _map_pt(game.p.x,game.p.z)
	var dir := Vector2.UP.rotated(-game.yaw)
	var cross := dir.orthogonal()*9
	draw_arc(hero,16+sin(clock*3)*3,0,TAU,40,_fade(JADE,.9),2,true)
	draw_circle(hero,12,DARK,true,-1,true)
	draw_colored_polygon(PackedVector2Array([hero-cross-dir*7,hero+dir*15,hero+cross-dir*7,hero-dir*3]),JADE)
	var x := w*.183
	var y := center.y
	_ink_ring(Vector2(x,y-211),92,_fade(GOLD,.22))
	_text(Vector2(x,y-269),"第  一  章",18,GOLD)
	_text(Vector2(x,y-203),"失 钟 谷",58,PAPER,brush)
	_flourish(Vector2(x,y-99),181,_fade(GOLD,.65))
	var lead := "击败灰冠王" if game.seals==3 else "收集东西两枚钟印"
	if game.won:
		lead="钟声再起，继续探索"
	_text(Vector2(x,y-41),lead,23,PAPER)
	for i in 2:
		var active: bool = (game.seals & (1<<i))!=0
		_diamond(Vector2(x-25+i*50,y+12),11,GOLD,active)
	_flourish(Vector2(x,y+63),181,_fade(GOLD,.65))
	for i in 4:
		var u := Vector2(x-95+(i%2)*142,y+130+57*int(i/2))
		match i:
			0: _diamond(u,9,JADE,true)
			1: _crest(u,6,AMBER)
			2: _ember(u,9,Color("ff9261"))
			3: _ember(u,9,SCARLET)
		_text(u+Vector2(25,0),["仁","钟印","篝火","遗落余烬"][i],18,MUTE,null,-1)
	_text(Vector2(x,y+282),"Tab    /    Esc      返回",18,GOLD)



