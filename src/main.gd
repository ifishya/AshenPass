extends Node3D
var SAVE="user://pilgrim.cfg"
var story=preload("res://src/story.gd").new()
const UP=Vector3.UP
const LIGHT=[.42,.41,.62]
const FORM={"heavy":.87,"dodge":.45,"parry":.53,"blink":.4,"storm":.9,"heal":1.,"hurt":.38,"jump":.66,"dead":1.75}
const COST={"light":14.,"heavy":27.,"parry":10.,"dodge":20.,"jump":8.}
const MOBS=[[0,0,38],[0,-12,16],[1,17,14],[0,-43,2],[1,-53,-2],[0,46,3],[1,54,0],[0,-3,-12],[1,12,-24],[0,27,-32],[0,-27,-35],[2,0,-53]]
var world=preload("res://src/world.gd").new()
var jin=preload("res://src/jin.gd").new()
var fx=preload("res://src/fx.gd").new()
var sound=preload("res://src/sound.gd").new()
var camera=Camera3D.new()
var hud
var state="title"
var from_title=false
var has_save=false
var choice=0
var quality=1
var fps_show=false
var hp=120.
var maxhp=120.
var sp=100.
var focus=55.
var flasks=3
var money=0
var level=1
var seals=0
var won=false
var ghost=null
var ghost_mark
var dropped=0
var prompt=""
var toast=""
var toast_time=0.
var flash=0.
var shake=0.
var enemies=[]
var shots=[]
var locked=-1
var boss_active=false
var fires=[]
var shrines=[]
var checkpoint=0
var pitch=-.185
var yaw=0.
var zoom=4.75
var p=Vector3.ZERO
var direction=Vector3.FORWARD
var velocity=Vector3.ZERO
var action=""
var progress=0.
var duration=1.
var combo=0
var chain_timer=0.
var buffer=""
var buffer_time=0.
var iframe=0.
var regen=0.
var step=0.
var time=0.
var hitstop=0.
var fury=false
var demo=false
var started=false
var closing=false
var ward:Node3D

func _ready():
 DisplayServer.window_set_title("烬渡   /   ASHEN PASS     ·     失钟谷")
 demo="--tour" in OS.get_cmdline_user_args()
 if demo:
  var sandbox=OS.get_environment("ASHEN_TEST_PATH")
  if sandbox.is_empty():sandbox="user://"
  SAVE=sandbox.path_join("playtest.cfg")
  if FileAccess.file_exists(SAVE):SAVE=SAVE+"."+str(Time.get_ticks_usec())
 add_child(sound)
 add_child(world)
 world.setup()
 add_child(story)
 add_child(jin)
 add_child(fx)
 add_child(camera)
 camera.current=true
 camera.near=.045
 camera.far=480.
 for i in [Vector2(2.7,76),Vector2(-3.2,23),Vector2(3,-25)]:
  fires.append(ground(i.x,i.y))
  fx.shrine(fires.back(),0)
 for x in [-50.,50.]:
  shrines.append(fx.shrine(ground(x,0),1))
 ghost_mark=fx.shrine(Vector3.ZERO,2)
 ghost_mark.hide()
 for spec in MOBS:
  var n=preload("res://src/foe.gd").new()
  n.kind=spec[0]
  add_child(n)
  var a=world.solve(ground(spec[1],spec[2]),.58)
  var life=[92.,68.,610.][spec[0]]
  enemies.append({"kind":spec[0],"home":a,"p":a,"model":n,"maxhp":life,"hp":life,"act":"","t":0.,"duration":1.,"cool":.4,"aggro":false,"turn":0,"dir":Vector3.BACK,"breaks":0.})
 story.setup(self)
 ward=fx.barrier(enemies.back().home)
 read_save()
 story.refresh()
 var canvas=CanvasLayer.new()
 add_child(canvas)
 hud=load("res://src/hud.gd").new()
 hud.game=self
 canvas.add_child(hud)
 set_quality()
 title()
 started=true
 get_tree().auto_accept_quit=false
 if demo:tour()

func ground(x,z):
 return Vector3(x,world.h(x,z),z)

func read_save():
 var cfg=ConfigFile.new()
 if cfg.load(SAVE)!=OK:return
 has_save=cfg.has_section_key("road","checkpoint")
 level=clampi(cfg.get_value("road","level",1),1,20)
 maxhp=120.+(level-1)*10.
 checkpoint=clampi(cfg.get_value("road","checkpoint",0),0,2)
 seals=clampi(cfg.get_value("road","seals",0),0,3)
 money=cfg.get_value("road","money",0)
 won=cfg.get_value("road","won",false)
 ghost=cfg.get_value("road","ghost") if cfg.has_section_key("road","ghost") else null
 dropped=cfg.get_value("road","dropped",0)
 quality=clampi(cfg.get_value("settings","quality",1),0,2)
 story.found=cfg.get_value("road","notes",0)
 story.dusk=cfg.get_value("road","sunset",false)
 sound.muted=cfg.get_value("settings","muted",false)

func save_game():
 if not started:return
 var cfg=ConfigFile.new()
 if has_save:
  for k in ["level","checkpoint","seals","money","won","ghost","dropped"]:
   cfg.set_value("road",k,get(k))
 cfg.set_value("road","notes",story.found)
 cfg.set_value("road","sunset",story.dusk)
 cfg.set_value("settings","quality",quality)
 cfg.set_value("settings","muted",sound.muted)
 if cfg.save(SAVE+".tmp")==OK:
  var err=DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE+".tmp"),ProjectSettings.globalize_path(SAVE))
  if err==OK:return
 notice("存档写入失败，请检查磁盘空间")

func set_quality():
 get_viewport().scaling_3d_scale=[.67,.86,1.][quality]
 get_viewport().scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR if quality<2 else Viewport.SCALING_3D_MODE_BILINEAR
 world.env.ssao_enabled=quality>0
 world.sun.directional_shadow_max_distance=[48.,76.,104.][quality]
 world.sun.light_angular_distance=.42 if quality==2 else 0.
 for node in world.grass_cells:
  node.multimesh.visible_instance_count=int(node.multimesh.instance_count*[.46,.8,1.][quality])
 Engine.max_fps=90

func change(to):
 state=to
 choice=0
 if not demo:
  Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if state=="play" else Input.MOUSE_MODE_VISIBLE

func title():
 change("title")
 p=ground(0,80)
 jin.position=p
 jin.rotation.y=PI-.37
 action=""
 locked=-1
 boss_active=false
 for e in enemies:e.model.hide()
 for b in shots:b.node.queue_free()
 shots.clear()
 fx.path.clear()
 camera.fov=39
 camera.attributes=CameraAttributesPractical.new()
 camera.attributes.dof_blur_far_enabled=true
 camera.attributes.dof_blur_far_distance=2.5
 camera.attributes.dof_blur_far_transition=3.
 camera.attributes.dof_blur_amount=.12
 show_portrait()

func show_portrait():
 camera.position=p+Vector3(.08+sin(time*.22)*.07,1.52,2.02)
 camera.look_at(p+Vector3(-.48,1.32,0))

func restore():
 change("play")
 camera.attributes=null
 camera.fov=63.
 camera.rotation=Vector3(-.18,0,0)
 yaw=0.
 pitch=-.18
 action=""
 hitstop=0.
 velocity=Vector3.ZERO
 direction=Vector3.FORWARD
 buffer=""
 combo=0
 flash=0.
 shake=0.
 p=ground(0.,fires[checkpoint].z+1.7)
 jin.position=p
 jin.rotation.y=0
 respawn()
 update_camera(1.)
 if not has_save:notice("失钟谷　·　寻回东西两枚钟印，破除王城结界",5.)
 else:notice("复归　·　"+["村口","双岔道","王城外"][checkpoint])
 has_save=true
 save_game()

func respawn():
 hp=maxhp
 sp=100.
 flasks=4 if story.found==7 else 3
 focus=55.
 iframe=1.
 locked=-1
 fury=false
 boss_active=false
 for b in shots:b.node.queue_free()
 shots.clear()
 ward.visible=seals!=3
 for i in 2:shrines[i].visible=not (seals&(1<<i))
 ghost_mark.visible=ghost!=null
 if ghost!=null:ghost_mark.position=ghost
 for e in enemies:
  e.hp=e.maxhp
  e.p=e.home
  e.model.position=e.p
  e.model.rotation.y=PI
  e.model.visible=e.kind!=2 or not won
  e.t=0.
  e.act=""
  e.aggro=false
  e.cool=.46
  e.turn=0
  e.breaks=0.
  if e.kind==2 and won:e.hp=0.
  e.model.pose(.01,0.,"",0.)

func notice(s,seconds=2.7):
 toast=s
 toast_time=seconds

func _notification(what):
 if not started or closing:return
 if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and state=="play" and not demo:
  from_title=false
  change("pause")
 if what==NOTIFICATION_WM_CLOSE_REQUEST:shutdown()

func shutdown():
 if closing:return
 closing=true
 save_game()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 set_process(false)
 set_process_input(false)
 hud.queue_free()
 sound.queue_free()
 await get_tree().create_timer(.12).timeout
 get_tree().quit()

func _input(ev):
 if not started or demo or closing:return
 if state in ["title","pause"] and (ev is InputEventMouseMotion or ev is InputEventMouseButton):
  var pos=ev.position
  var row=(pos.y-hud.size.y*.47-71.)/68.
  if abs(pos.x-hud.size.x*.205)<182. and row>=-.43 and row<=2.43:
   choice=roundi(row)
   if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
    var press=InputEventKey.new()
    press.keycode=KEY_ENTER
    press.pressed=true
    _input(press)
  return
 if ev is InputEventMouseMotion and state=="play" and locked<0:
  yaw-=ev.relative.x*.003
  pitch=clamp(pitch-ev.relative.y*.0026,-.99,.51)
 if ev is InputEventMouseButton and ev.pressed and state=="play":
  match ev.button_index:
   MOUSE_BUTTON_LEFT:queue_action("light")
   MOUSE_BUTTON_RIGHT:queue_action("heavy")
   MOUSE_BUTTON_MIDDLE:lock_target()
   MOUSE_BUTTON_WHEEL_UP:zoom=max(2.7,zoom-.35)
   MOUSE_BUTTON_WHEEL_DOWN:zoom=min(7.,zoom+.35)
 if not (ev is InputEventKey and ev.pressed and not ev.echo):return
 var key=ev.keycode
 if key==KEY_F11:
  var full=DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
  DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
 if key==KEY_F2:
  quality=(quality+1)%3
  set_quality()
  notice(["流畅","均衡","精致"][quality])
  save_game()
 if key==KEY_F3:fps_show=not fps_show
 if key==KEY_M:
  sound.muted=not sound.muted
  save_game()
 if key==KEY_F12:
  var dir=OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
  var path=dir+"/AshenPass_"+str(Time.get_unix_time_from_system())+".png"
  if get_viewport().get_texture().get_image().save_png(path)==OK:notice("已保存至图片文件夹")
 if state=="map":
  if key in [KEY_ESCAPE,KEY_TAB]:change("play")
  return
 if state=="win":
  if key in [KEY_ENTER,KEY_SPACE,KEY_ESCAPE]:change("play")
  return
 if state=="dead":return
 if state in ["title","pause"]:
  if key in [KEY_UP,KEY_W]:choice=(choice+2)%3
  if key in [KEY_DOWN,KEY_S]:choice=(choice+1)%3
  if key==KEY_ESCAPE and state=="pause":
   if from_title:title()
   else:change("play")
  if key==KEY_ENTER or key==KEY_KP_ENTER:
   if choice==2:
    shutdown()
   elif state=="title":
    if choice==0:restore()
    else:
     from_title=true
     change("pause")
   elif choice==0:
    if from_title:restore()
    else:change("play")
   else:
    save_game()
    title()
  return
 if key==KEY_ESCAPE:
  from_title=false
  change("pause")
 if key==KEY_TAB:change("map")
 if key==KEY_Q:lock_target()
 if key==KEY_X and action=="":interact(true)
 if key==KEY_T and action=="":
  for camp in fires:
   if p.distance_to(camp)<3.45:
    story.dusk=not story.dusk
    story.refresh()
    sound.cue("rest")
    notice("日暮　·　孤灯照野" if story.dusk else "清昼　·　山风渡谷")
    save_game()
    break
 if key==KEY_N and won and action=="" and p.distance_to(fires[2])<3.45:
  won=false
  respawn()
  notice("灰冠王重临　·　双印仍在")
  save_game()
 var keys={KEY_SPACE:"dodge",KEY_F:"parry",KEY_E:"blink",KEY_R:"storm",KEY_1:"heal",KEY_CTRL:"jump",KEY_J:"light",KEY_K:"heavy"}
 if keys.has(key):queue_action(keys[key])

func interact(use):
 prompt=""
 if ghost!=null and p.distance_to(ghost)<2.7:
  prompt="X　取回 %d 余烬"%dropped
  if use:
   money+=dropped
   dropped=0
   ghost=null
   ghost_mark.hide()
   sound.cue("heal")
   save_game()
  return
 for i in 2:
  if not shrines[i].visible or p.distance_to(shrines[i].position)>3.:continue
  for e in enemies:
   if e.hp>0. and e.home.distance_to(shrines[i].position)<11.:
    prompt="击败钟印的两名守卫"
    return
  prompt="X　收取"+["西","东"][i]+"钟印"
  if use:
   seals|=1<<i
   ward.visible=seals!=3
   shrines[i].hide()
   focus=100.
   money+=35
   fx.wave(p,5.,fx.ICE)
   sound.cue("rest")
   notice("双印合鸣　·　北方的王城已解除封印" if seals==3 else "钟印归位　·　尚缺一枚",4.)
   save_game()
  return
 if story.read_note(use):return
 for i in fires.size():
  if p.distance_to(fires[i])>3.45:continue
  var price=level*50
  prompt="X　歇息并记录　·　%d 余烬升阶　　 T　切换时辰"%price
  if won and i==2:prompt+="　　 N　再战灰冠王"
  if use:
   checkpoint=i
   if money>=price and level<20:
    money-=price
    level+=1
    maxhp+=10.
    notice("剑心升至 %d 阶　·　气血与伤害提升"%level)
   else:notice("已歇息　·　药瓶补满，敌人重生")
   respawn()
   fx.wave(p,3.,fx.AMBER)
   sound.cue("rest")
   save_game()
  return

func flat(v):
 return Vector3(v.x,0,v.z)

func forward():
 return Vector3.FORWARD.rotated(UP,yaw)

func movement():
 var dx=float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
 var dz=float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))
 return Vector3(dx,0,dz).normalized().rotated(UP,yaw)

func closest(reach,screen=false):
 var best=-1
 var score=reach+4.
 for i in enemies.size():
  var e=enemies[i]
  if e.hp<=0 or (e.kind==2 and seals!=3):continue
  var delta=e.p-p
  var align=flat(delta).normalized().dot(forward())
  if delta.length()>reach or (screen and align<.24):continue
  var value=delta.length()+(1.-align)*2.
  if score>value:
   score=value
   best=i
 return best

func lock_target():
 if locked>=0:locked=-1
 else:
  locked=closest(25.,true)
  if locked==-1:locked=closest(8.)

func queue_action(a):
 buffer=a
 buffer_time=.26

func begin(a,d):
 action=a
 duration=d
 progress=0.

func consume(move):
 if buffer=="" or buffer_time<=0:return
 if action!="" and not (progress>.68 and action.begins_with("light") and buffer in ["light","dodge","parry","heavy"]):return
 var a=buffer
 buffer=""
 var need=COST.get(a,0.)
 var energy=25 if a=="blink" else (60 if a=="storm" else 0)
 if sp<need or focus<energy:
  notice("剑意不足" if focus<energy else "耐力不足",.7)
  return
 if a=="heal" and (flasks==0 or hp>=maxhp):return
 if need:regen=.62
 sp-=need
 focus-=energy
 var target=locked if locked>=0 else closest(11 if a=="blink" else 3.9)
 if a in ["dodge","jump"]:
  direction=move if move.length()>.1 else (-forward() if a=="dodge" else forward())
 elif target>=0:direction=flat(enemies[target].p-p).normalized()
 elif move.length()>.1:direction=move
 else:direction=forward()
 if a=="light":
  combo=(combo%3)+1 if chain_timer>0 else 1
  begin("light"+str(combo),LIGHT[combo-1])
  chain_timer=duration+.42
  sound.cue("swing")
 else:
  begin(a,FORM[a])
  if a=="dodge":
   iframe=.34
   sound.cue("dodge")
  if a=="heavy":sound.cue("heavy")
  if a=="storm":
   fx.constellation(p)
   iframe=.5
   sound.cue("magic")
  if a=="blink":
   fx.wave(p,1.7,fx.ICE,.28)
   iframe=.36
   sound.cue("magic")
   var last=p
   var length=clampf(p.distance_to(enemies[target].p)-1.4,0.,8.8) if target>=0 else 6.4
   for i in 24:p=world.solve(p+direction*length/24.)
   fx.ray(last+UP,p+UP,fx.ICE,.088,.33)
   fx.burst(p+UP,fx.ICE,17)

func tick_player(dt):
 var move=movement()
 iframe-=dt
 regen-=dt
 chain_timer-=dt
 buffer_time-=dt
 if locked>=0 and (enemies[locked].hp<=0 or enemies[locked].p.distance_to(p)>29.):locked=-1
 consume(move)
 var speed=0.
 var lift=0.
 if action=="":
  var sprint=Input.is_key_pressed(KEY_SHIFT) and sp>2. and move.length()>.1
  if sprint:
   sp=max(0.,sp-dt*10.)
   regen=.55
  var target=move*(8.6 if sprint else 4.7)
  if world.watercenter.distance_to(Vector2(p.x,p.z))<13.:target*=.6
  velocity=velocity.move_toward(target,dt*37.)
  p=world.solve(p+velocity*dt)
  speed=velocity.length()
  step-=speed*dt
  if speed>.3 and step<=0:
   sound.cue("step")
   step=1.68
  if locked>=0:direction=flat(enemies[locked].p-p).normalized()
  elif move.length()>.1:direction=move
 else:
  velocity=Vector3.ZERO
  var old=progress
  progress=min(1.,progress+dt/duration)
  var melee=action.begins_with("light") or action=="heavy"
  if action=="dodge":p=world.solve(p+direction*dt*(13.-10.*progress))
  if action=="jump":
   p=world.solve(p+direction*dt*5.65)
   lift=sin(progress*PI)*1.13
  if melee and progress<.44:p=world.solve(p+direction*dt*3.35)
  if old<.42 and progress>=.42:
   if action=="heal":
    hp=min(maxhp,hp+maxhp*.62)
    flasks-=1
    sound.cue("heal")
    fx.burst(p+UP,fx.AMBER,25,2.8)
   if melee or action in ["blink","storm"]:strike()
  if progress>=1.:action=""
 if regen<=0:sp=min(100.,sp+dt*26.)
 focus=min(100.,focus+dt*.82)
 for e in enemies:
  if e.hp<=0.:continue
  var d=flat(p-e.p)
  var r=1.37 if e.kind==2 else .86
  if d.length()<r:p=world.solve(p+d.normalized()*(r-d.length()))
 jin.position=p+UP*lift
 if direction.length()>.001:
  jin.rotation.y=lerp_angle(jin.rotation.y,atan2(-direction.x,-direction.z),min(1.,dt*(28. if action!="" else 17.)))
 jin.pose(dt,speed,action,progress)
 var cut=action.begins_with("light") or action in ["heavy","blink"]
 fx.trail(dt,jin,cut and progress>.18 and progress<.76)
 interact(false)
 if abs(p.x)>90 or p.z>93 or p.z< -68:
  prompt="王城深处尚未开放" if p.z< -68 else "前方已是失钟谷边界"
 if p.z< -36 and abs(p.x)<13. and seals<3:prompt="钟印未齐　·　王城被封锁"

func strike():
 var strong=action in ["heavy","light3","storm","blink"]
 var dmg={"heavy":51.,"light1":24.,"light2":26.,"light3":39.,"storm":64.,"blink":38.}[action]
 var reach=11. if action=="storm" else (3.45 if strong else 2.82)
 if action=="storm":
  fx.wave(p,10.,fx.ICE,.58)
  for i in 12:
   var a=Vector3.FORWARD.rotated(UP,i*TAU/12)
   fx.ray(p+a*1.3+UP*3.,p+a*6.+UP*.25,fx.ICE,.043,.35)
  shake=.15
 for i in enemies.size():
  var e=enemies[i]
  if e.hp<=0 or (e.kind==2 and seals!=3):continue
  var d=flat(e.p-p)
  if d.length()>reach+(.65 if e.kind==2 else 0.):continue
  if action!="storm" and direction.dot(d.normalized())<.14:continue
  if action=="storm" or action=="blink":
   for j in 5:
    var a=Vector3(randf_range(-1.4,1.4),randf_range(1.,2.),randf_range(-1.,1.))
    fx.ray(e.p+UP+a,e.p+UP-a,fx.ICE,.052,.28)
  else:focus=min(100.,focus+(17 if strong else 11))
  hurt_enemy(e,dmg*(1.+.09*(level-1)),strong)

func animate(e,a,d):
 e.act=a
 e.t=0.
 e.duration=d

func hurt_enemy(e,dmg,strong):
 var mult=1.28 if e.act=="stun" else 1.
 e.hp=max(0.,e.hp-dmg*mult)
 e.aggro=true
 e.breaks+=dmg
 fx.burst(e.p+UP*1.24,fx.AMBER,21 if strong else 12)
 sound.cue("hit")
 shake=.12 if strong else .064
 hitstop=.066 if strong else .033
 if e.hp<=0.:
  animate(e,"dead",1.25)
  if e.kind==2:
   for orb in shots:orb.node.queue_free()
   shots.clear()
   iframe=3.
  money+=[27,33,240][e.kind]
  if e.kind==2:
   won=true
   boss_active=false
   locked=-1
   sound.cue("win")
   fx.wave(e.p,14.,fx.AMBER,1.)
  save_game()
 elif e.breaks>=[64.,44.,184.][e.kind] or (strong and e.kind!=2):
  e.breaks=0.
  animate(e,"stun",.87 if e.kind==2 else .64)
  e.cool=.24

func take_damage(e,amount,parryable=true):
 if iframe>0 or state!="play":return
 if action=="parry" and progress<=.53 and parryable:
  if e.hp>0:
   animate(e,"stun",1.72)
   e.breaks=0.
  iframe=.43
  focus=min(100.,focus+36.)
  sp=min(100.,sp+24.)
  shake=.14
  hitstop=.095
  fx.wave(p,2.6,fx.ICE,.25)
  fx.burst(p+UP,fx.AMBER,43,6.)
  sound.cue("parry")
  notice("见切　·　破势",.86)
  action=""
  return
 hp=max(0.,hp-amount)
 shake=.23
 flash=.9
 iframe=.59
 sound.cue("hurt")
 fx.burst(p+UP,fx.CRIMSON)
 if hp<=0:
  begin("dead",1.75)
  ghost=p
  dropped=money
  if dropped==0:ghost=null
  money=0
  sound.cue("death")
  change("dead")
  save_game()
 else:
  begin("hurt",.37)
  p=world.solve(p+flat(p-e.p).normalized()*.43)

func missile(e):
 var from=e.p+UP*(2.3 if e.kind==2 else 1.56)
 var to=(p+UP-from).normalized()
 var count=3 if e.kind==2 else 1
 for i in count:
  var vel=to.rotated(UP,(i-(count-1)*.5)*.23)*(10. if e.kind==2 else 8.2)
  var obj=fx.sphere(from,.16,fx.CRIMSON if e.kind==2 else Color(.63,.13,1))
  shots.append({"node":obj,"v":vel,"life":3.,"caster":e})
 sound.cue("cast")

func update_shots(dt):
 for i in range(shots.size()-1,-1,-1):
  var b=shots[i]
  var pos=b.node.position
  b.node.position+=b.v*dt
  b.life-=dt
  if b.node.position.distance_to(jin.position+UP)<.82:
   take_damage(b.caster,23.)
   b.life=0.
  if b.life<=0 or b.node.position.y<world.h(pos.x,pos.z):
   fx.burst(pos,fx.CRIMSON,10)
   b.node.queue_free()
   shots.remove_at(i)

func tick_ai(dt):
 boss_active=false
 for e in enemies:
  if e.hp<=0 and e.act!="dead":continue
  var boss=e.kind==2
  var mage=e.kind==1
  var delta=flat(p-e.p)
  var dist=delta.length()
  if dist>49. and e.act!="dead" and not e.aggro:
   e.model.visible=false
   continue
  e.model.visible=true
  var speed=0.
  var wake=[10.,13.5,17.][e.kind]
  var reach=[2.97,2.35,4.47][e.kind]
  var to=delta.normalized()
  if e.act=="dead":
   e.t=min(1.,e.t+dt/e.duration)
   e.model.pose(dt,0.,e.act,e.t)
   if e.t>=1.:
    e.model.hide()
    e.act=""
    if boss:change("win")
   continue
  if boss and seals!=3:
   e.model.pose(dt,0.,"",0.)
   continue
  if dist<wake:e.aggro=true
  if e.home.distance_to(p)>(26. if boss else 21.):
   e.aggro=false
   e.hp=min(e.maxhp,e.hp+dt*30.)
  if boss and e.aggro:
   boss_active=true
   if not fury and e.hp<=e.maxhp*.5:
    fury=true
    fx.wave(e.p,6.,fx.CRIMSON)
    sound.cue("warn")
    notice("灰冠王　·　焚冕")
  e.cool-=dt
  e.breaks=max(0.,e.breaks-dt*8.)
  if e.act!="":
   var old=e.t
   e.t=min(1.,e.t+dt/e.duration)
   if e.t<.37 and e.act!="stun":e.dir=to
   if e.act=="attack" and e.t>.38 and e.t<.59 and dist>1.8:
    e.p=world.solve(e.p+e.dir*dt*4.1,.55)
   if old<.62 and e.t>=.62:
    if e.act=="cast":missile(e)
    if e.act=="attack":
     sound.cue("swing")
     if dist<reach and to.dot(e.dir)>.07:take_damage(e,34. if boss else 19.)
    if e.act=="slam":
     fx.wave(e.p,5.7,fx.CRIMSON,.41)
     sound.cue("heavy")
     if dist<5.7 and not (action=="jump" and sin(progress*PI)>.54):take_damage(e,39.,false)
   if e.t>=1.:
    e.act=""
    e.cool=.24 if boss and fury else .64
  elif e.aggro:
   e.dir=to
   var casting=(mage and dist>2.5) or (boss and (dist>7. or e.turn%5==4))
   if (casting or dist<reach*.79) and e.cool<=0:
    e.turn+=1
    var a="cast" if casting else ("slam" if boss and e.turn%3==0 else "attack")
    var period={"cast":1.75,"attack":1.24,"slam":1.79}[a]
    animate(e,a,period*(.81 if fury and boss else 1.))
    if a=="slam":fx.danger(e.p,e.duration*.62)
    if boss or dist<6.:sound.cue("warn")
   elif not casting and dist>reach*.57:
    speed=3.72 if boss else 2.62
    e.p=world.solve(e.p+to*dt*speed,.52)
  elif e.p.distance_to(e.home)>.28:
   e.dir=flat(e.home-e.p).normalized()
   speed=2.55
   e.p=world.solve(e.p+e.dir*dt*speed,.51)
  if dist<25.:
   for other in enemies:
    if other==e or other.hp<=0.:continue
    var offset=flat(e.p-other.p)
    if offset.length()<1.17:e.p=world.solve(e.p+offset.normalized()*dt*1.36,.47)
  e.model.position=e.p
  e.model.rotation.y=lerp_angle(e.model.rotation.y,atan2(-e.dir.x,-e.dir.z),min(dt*11.,1.))
  e.model.pose(dt,speed,e.act,e.t)

func update_camera(dt):
 if locked>=0:
  var d=flat(enemies[locked].p-p)
  yaw=lerp_angle(yaw,atan2(-d.x,-d.z),min(dt*10.,1.))
  pitch=lerp(pitch,clamp(-.48+d.length()*.031,-.45,-.17),min(dt*7.,1.))
 var center=jin.position+UP*1.44
 var dir=Vector3.BACK.rotated(Vector3.RIGHT,pitch).rotated(UP,yaw)
 var final=center
 var offset=Vector3.RIGHT.rotated(UP,yaw)*.34
 var distance=zoom+(.7 if boss_active else 0.)
 for i in range(1,23):
  var wanted=center+(offset+dir*distance)*(i/22.)
  var solved=world.solve(wanted,.18)
  if flat(solved-wanted).length()>.09 and i>4:break
  final=wanted
  final.y=max(final.y,solved.y+.61)
 if final.distance_to(center)<.1:final=center+dir*.52
 camera.position=final+Vector3(randf_range(-1,1),randf_range(-1,1),0)*shake
 camera.look_at(center+offset*.8)
 camera.fov=lerp(camera.fov,71. if velocity.length()>6. else 63.,min(1.,dt*4.))

func _process(delta):
 if not started or closing:return
 var dt=min(delta,.05)
 time+=dt
 if state=="title":
  show_portrait()
  jin.pose(dt,0.,"",0.)
  fx.tick(dt)
  return
 if state=="dead":
  progress+=dt/duration
  jin.pose(dt,0.,"dead",min(1.,progress))
  if progress>1.8:restore()
  return
 if state!="play":return
 toast_time=max(0.,toast_time-dt)
 shake=move_toward(shake,0,dt*.87)
 flash=move_toward(flash,0,dt*2.45)
 if hitstop>0.:
  hitstop-=dt
  dt*=.15
 story.tick(time)
 if ward.visible:ward.rotation.y=time*.21
 tick_player(dt)
 tick_ai(dt)
 update_shots(dt)
 fx.tick(dt)
 update_camera(dt)

func snap(label,frames=18):
 var start=Time.get_ticks_msec()
 for i in frames:await get_tree().process_frame
 var elapsed=Time.get_ticks_msec()-start
 var dest=OS.get_environment("ASHEN_TEST_PATH")
 if dest!="":
  get_viewport().get_texture().get_image().save_jpg(dest+"/"+label+".jpg",.96)
 print("QA ",label," fps=",snappedf(1000.*frames/max(1.,elapsed),.1)," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func tour():
 print("QA device ",RenderingServer.get_video_adapter_name())
 await snap("portrait",48)
 restore()
 await snap("village",50)
 await snap("path",180)
 story.dusk=true
 story.refresh()
 await snap("dusk",66)
 story.dusk=false
 story.refresh()
 change("pause")
 await snap("menu")
 change("map")
 await snap("map")
 change("play")
 p=ground(0,41)
 lock_target()
 await snap("duel",25)
 queue_action("heavy")
 await snap("cut",14)
 await snap("after",48)
 print("QA knight hp=",enemies[0].hp)
 locked=-1
 p=ground(-36,12)
 yaw=.95
 await snap("field",30)
 p=ground(-50,0)
 hurt_enemy(enemies[3],999.,true)
 hurt_enemy(enemies[4],999.,true)
 action=""
 interact(true)
 print("QA west seal=",seals)
 p=ground(50,0)
 hurt_enemy(enemies[5],999.,true)
 hurt_enemy(enemies[6],999.,true)
 interact(true)
 print("QA both seals=",seals)
 p=ground(0,-46)
 yaw=0.
 locked=enemies.size()-1
 await snap("boss",32)
 focus=100
 queue_action("storm")
 await snap("storm",36)
 await snap("battle",70)
 fx.danger(enemies.back().p,.61)
 await snap("warning",36)
 iframe=0.
 take_damage(enemies.back(),999.,false)
 await snap("death",45)
 await snap("return",355)
 print("QA return ",state," ",p," hp=",hp)
 if state!="play":push_error("Respawn failed")
 var lost=dropped
 if ghost!=null:
  p=ghost
  interact(true)
  if money!=lost:push_error("Recovery failed")
 print("QA recovered ",money)
 money=0
 seals=0
 read_save()
 print("QA reload=",money," seals=",seals," file=",FileAccess.file_exists(SAVE))
 if money!=lost or seals!=3 or lost<=0:push_error("Save roundtrip failed")
 p=ground(0,-49)
 begin("parry",.53)
 iframe=0
 take_damage(enemies.back(),40.)
 print("QA parry ",enemies.back().act," hp=",hp)
 hurt_enemy(enemies.back(),999.,true)
 await snap("win",190)
 if state!="win":push_error("Win failed")
 print("QA end ",state," screenshot ",get_viewport().get_texture().get_size())
 change("play")
 for item in story.points:
  p=item[0]
  story.read_note(true)
 money=85
 p=fires[1]
 interact(true)
 print("QA notes=",story.found," flask=",flasks," level=",level," checkpoint=",checkpoint)
 if level!=2 or flasks!=4 or checkpoint!=1:push_error("Rest or upgrades failed")
 quality=2
 set_quality()
 p=ground(0,61)
 yaw=0.
 await snap("high",135)
 quality=0
 set_quality()
 await snap("low",135)
 shutdown()
