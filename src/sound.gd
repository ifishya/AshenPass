extends Node
## Procedural soundtrack for Ashen Pass. Sample rendering runs once on a
## worker. The game thread only schedules notes and reuses a pool of voices.

const RATE := 24000
const D4 := 293.66477
const CUES := ["step","step2","swing","hit","heavy","dodge","hurt","parry","warn","magic","heal","cast","rest","death","win"]
const GAIN := {
	"swing":-9.0,"heavy":-6.5,"hit":-6.5,"hurt":-6.0,"parry":-7.5,"dodge":-11.5,
	"magic":-8.0,"heal":-10.0,"rest":-9.5,"death":-7.0,"win":-8.0,"step":-17.0,
	"cast":-10.0,"warn":-10.0
}
# Each event plays a note, then waits the indicated number of seconds.
# Gaps are part of the phrase. The low register and melody drift in and out.
const PHRASE := [
	["bow",-12, -21,3.6],["string",7, -20,1.09],["string",5, -23,1.26],
	["string",0,-19,3.97],["bell",12,-28,5.33],["bow",-5,-24,1.64],
	["string",-2,-22,1.12],["string",0,-20,1.02],["string",3,-22,1.17],
	["string",7,-19,4.68],["bow",-12,-22,3.44],["bell",10,-26,6.88],
	["string",12,-22,.79],["string",10,-23,.74],["string",7,-20,2.62],
	["bow",-9,-23,1.6],["string",5,-22,1.35],["string",3,-24,3.63],
	["bow",-12,-21,2.64],["string",0,-20,1.06],["string",-5,-22,4.97],
	["bell",-12,-24,7.52],["bow",-5,-25,4.63],["string",7,-24,1.31],
	["string",10,-25,.93],["string",12,-22,3.28],["bow",-12,-24,1.42],
	["string",7,-23,.83],["string",3,-22,.84],["string",0,-20,7.66]
]

var muted := false:
	set(value):
		muted = value
		if _air:
			_air.stream_paused = value
		if value:
			for player in _voices:
				player.stop()

var _air: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _clips: Dictionary = {}
var _worker := Thread.new()
var _ready_clips := false
var _cursor := 0
var _note := 0
var _wait := .35
var _rng := RandomNumberGenerator.new()
var _steps := 0

func _ready() -> void:
	_rng.seed = 913381
	for i in 17:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_voices.append(player)
	_air = AudioStreamPlayer.new()
	add_child(_air)
	if _worker.start(_render,Thread.PRIORITY_LOW) != OK:
		_install(_render())

func _exit_tree() -> void:
	_air.stop()
	for player in _voices:
		player.stop()
	if _worker.is_started():
		_worker.wait_to_finish()

func _process(dt: float) -> void:
	if not _ready_clips:
		if _worker.is_started() and not _worker.is_alive():
			_install(_worker.wait_to_finish())
		return
	if muted:
		return
	_wait -= dt
	if _wait <= .0:
		var event: Array = PHRASE[_note]
		var pitch := pow(2.0,event[1]/12.0)
		_voice(event[0],event[2]+_rng.randf_range(-1.3,.6),pitch)
		_wait = event[3]*_rng.randf_range(.95,1.06)
		_note = (_note+1)%PHRASE.size()

func _install(bank: Dictionary) -> void:
	_clips = bank
	_ready_clips = true
	_air.stream = _clips.wind
	_air.volume_db = -21.5
	_air.play()
	_air.stream_paused = muted

func _voice(id: String, gain: float, pitch: float) -> void:
	var player := _voices[_cursor]
	_cursor = (_cursor+1)%_voices.size()
	player.stream = _clips[id]
	player.pitch_scale = pitch
	player.volume_db = gain
	player.play()

func cue(id: String) -> void:
	if muted or not GAIN.has(id) or not _clips.has(id):
		return
	var variation := .058 if id in ["swing","hit","hurt","heavy","parry","dodge"] else .008
	var pitch := _rng.randf_range(1.0-variation,1.0+variation)
	var gain: float = GAIN[id]
	if id == "step":
		_steps += 1
		id = "step" if _steps%2 or not _clips.has("step2") else "step2"
		pitch = _rng.randf_range(.895,1.142)
		gain += _rng.randf_range(-2.0,1.0)
	if id in ["rest","death","win"]:
		_wait = 6.2
	_voice(id, gain, pitch)

func _early_cue(id: String, clip: AudioStreamWAV) -> void:
	if not _ready_clips:
		_clips[id] = clip

# Publish short cues as they complete, without touching the scene or shared
# random state on the worker thread.
func _render() -> Dictionary:
	var bank := {}
	for id in CUES + ["bell","bow","string","wind"]:
		bank[id] = _bake(id)
		if id in CUES:
			_early_cue.call_deferred(id,bank[id])
	return bank

func _blank(seconds: float) -> PackedFloat32Array:
	var buffer := PackedFloat32Array()
	buffer.resize(int(seconds*RATE))
	return buffer

# Damped sinusoidal mode with a short exponential pitch glide.
func _mode(buf: PackedFloat32Array, hz: float, gain: float, decay: float, at := 0.0, rise := .002, glide := .0, fall := .045) -> void:
	var start := int(at*RATE)
	var end := mini(start + int((rise+6.8*decay)*RATE),buf.size())
	var inc := TAU*hz/RATE
	var phase := 0.0
	var bend := TAU*glide/RATE
	var drop := exp(-1.0/(RATE*fall))
	var k := exp(-1.0/(RATE*decay))
	var attack := maxi(1,int(rise*RATE))
	var a := gain
	for i in range(start,end):
		var sample := sin(phase)*a
		if i<start+attack:
			sample *= float(i-start)/attack
		else:
			a *= k
		buf[i] += sample
		phase += inc+bend
		bend *= drop

# Two low-pass outputs subtracted to make a sweeping noise band.
func _breath(buf: PackedFloat32Array, start_hz: float, end_hz: float, gain: float, decay: float, at := .0, rise := .008, seed0 := 1) -> void:
	var start := int(at*RATE)
	var end := mini(start+int((rise+decay*5.5)*RATE),buf.size())
	var a := gain
	var k := exp(-1.0/(RATE*decay))
	var attack := maxi(1,int(rise*RATE))
	var lp := .0
	var base := .0
	var state := seed0+107
	var center := 1.0-exp(-TAU*start_hz/RATE)
	var target := 1.0-exp(-TAU*end_hz/RATE)
	var rate := 1.0-exp(-2.2/(RATE*(rise+decay)))
	for i in range(start,end):
		state = (state*48271)%2147483647
		lp += (state*.000000000931322575-1.0-lp)*center
		base += (lp-base)*center*.23
		var sample := (lp-base)*a
		if i<start+attack:
			sample *= float(i-start)/attack
		else:
			a *= k
		buf[i] += sample
		center += (target-center)*rate

func _chime(buf: PackedFloat32Array, hz: float, gain: float, tail: float, at := .0) -> void:
	_mode(buf,hz,gain,tail,at,.009)
	_mode(buf,hz*1.0038,gain*.53,tail*.846,at,.022)
	_mode(buf,hz*2.008,gain*.42,tail*.59,at,.004)
	_mode(buf,hz*2.713,gain*.224,tail*.31,at)
	_mode(buf,hz*4.15,gain*.131,tail*.22,at)
	_mode(buf,hz*5.44,gain*.094,tail*.101,at)
	_breath(buf,2940,785,gain*.12,.034,at)

func _pluck(buf: PackedFloat32Array,hz: float,gain: float,at := .0) -> void:
	_mode(buf,hz,gain,.73,at,.003,1.98,.137)
	_mode(buf,hz*.9962,gain*.36,.586,at,.017,.6)
	_mode(buf,hz*2.004,gain*.556,.407,at,.004,3.72)
	_mode(buf,hz*3.016,gain*.276,.316,at,.003,4.53)
	_mode(buf,hz*4.021,gain*.241,.141,at)
	_mode(buf,hz*6.063,gain*.125,.113,at)
	_breath(buf,3365,1007,.29*gain,.034,at,.002)

func _bake(id: String) -> AudioStreamWAV:
	var b: PackedFloat32Array
	var echo := .0
	match id:
		"wind":
			return _wind()
		"bow":
			b = _blank(5.45)
			for i in b.size():
				var t := float(i)/RATE
				var x := TAU*D4*t+.159*sin(25.6*t)+.683*sin(2.86*t)
				var y := x*1.0036+.156*sin(26.319*t)
				var v := sin(x)+.63*sin(y)+.34*sin(2.0*x)+.22*sin(3.*y)+.127*sin(5.*x)+.10*sin(7.*y)
				var amp := smoothstep(0,.984,t)*(1.0-smoothstep(1.197,5.39,t))
				b[i] = v*amp*(.867+.053*sin(14.218*t)+.122*sin(5.2*t))
			_breath(b,1300,790,.31,1.496,.0,.714)
			echo = .219
		"bell":
			b = _blank(5.17)
			_chime(b,D4,1.0,1.434)
			echo = .247
		"string":
			b = _blank(4.73)
			_pluck(b,D4,1.0)
			echo = .34
		"step","step2":
			b = _blank(.29)
			var offset := 51 if id=="step" else 135
			_breath(b,690,116,.84,.03,0,.006,offset)
			_breath(b,2594,447,.173,.05,.046,.014,offset+63)
			_mode(b,73,.22,.03,.0,.007,32.)
			for j in 7:
				_breath(b,6711,402,.118,.007,.011+.017*j,.001,j*41+offset)
		"swing":
			b = _blank(.461)
			_breath(b,905,5991,.221,.058,.0,.069)
			_breath(b,140,1323,.91,.043,.011,.071)
			_breath(b,2911,403,.484,.054,.07,.017)
			_mode(b,241,.131,.048,.054,.021,537.,.043)
			_mode(b,1990,.034,.089,.083,.006,43.)
		"heavy":
			b = _blank(.86)
			_breath(b,88,601,2.12,.12,.0,.142)
			_breath(b,4719,553,.847,.093,.101,.053)
			_mode(b,52,.35,.128,.126,.019,158.,.048)
			_mode(b,145,.137,.115,.081,.067,253.,.091)
			_mode(b,994,.044,.176,.151)
			echo = .115
		"hit":
			b = _blank(.473)
			_breath(b,7905,402,1.,.041,.0,.001)
			_breath(b,1884,178,1.177,.049,.02,.003)
			_mode(b,58,.923,.057,.0,.002,179.,.015)
			_mode(b,191,.282,.061,.003,.003,91.,.014)
			_mode(b,769,.137,.046,.006)
			_mode(b,1354,.127,.108,.01)
			_mode(b,3139,.143,.067)
			echo = .095
		"hurt":
			b = _blank(.734)
			_mode(b,55,.753,.10,.0,.006,217.,.021)
			_mode(b,95,.246,.137,.01,.029,29.,.049)
			_mode(b,48,.413,.081,.187,.018,44.,.023)
			_breath(b,1412,296,1.1,.079,.005,.005)
			_breath(b,4776,188,.455,.087,.016,.003)
			echo = .128
		"parry":
			b = _blank(1.623)
			_breath(b,8187,1170,.972,.02,.0,.001)
			_mode(b,107,.716,.047,.0,.002,224.,.013)
			for h in [782.,1673.,2365.,3496.,4571.,6224.]:
				_mode(b,h,.317*sqrt(782./h),.376*sqrt(782./h),.0,.001,17.)
				_mode(b,h*1.009,.195*sqrt(782./h),.233*sqrt(782./h),.004,.002)
			echo = .185
		"dodge":
			b = _blank(.487)
			_breath(b,1333,255,.97,.066,0.,.057)
			_breath(b,2404,163,.313,.072,.093,.031)
			_breath(b,923,225,.616,.041,.198,.013)
		"magic","heal","cast":
			b = _blank(2.219)
			var heal := id=="heal"
			var incantation := id=="cast"
			var base := 220. if heal else (146.8324 if incantation else D4)
			_breath(b,103,4752,.484,.138,0.,.291 if incantation else .083)
			_mode(b,base*.5,.439,.259,.02,.056,(-57. if heal else 151.),.164)
			if not heal:
				_breath(b,2275,172,.914,.088,.216 if incantation else .077,.015)
				_mode(b,58,.682,.119,.058,.013,139.,.034)
			for j in 5:
				var interval := float([1.,1.5,2.,3.,4.][j])
				var at := .116*j if heal else (.061*j if incantation else .034*j)
				_mode(b,base*interval,.239-.021*j,.446,at,.033,-28. if heal else 57.,.026)
				_mode(b,base*interval*2.003,.111,.317,at,.012)
			echo = .31
		"rest","win":
			b = _blank(5.6)
			_chime(b,D4*.5,1.,1.261)
			_mode(b,D4*.25,.576,1.217,.0,.022)
			if id=="win":
				for j in 5:
					var note := float([.5,.75,1.,1.5,2.][j])
					_pluck(b,D4*note,.642,.127*j+.11)
				_chime(b,440.,.536,.83,.891)
			else:
				_chime(b,D4*1.5,.322,.88,.614)
			echo = .285
		"death","warn":
			var doom := id=="death"
			b = _blank(4.239 if doom else 1.034)
			var tail := 1.06 if doom else .19
			var hz := 55. if doom else 98.
			_mode(b,hz,.916,tail,.0,.015,147.,.064)
			_mode(b,hz*1.007,.427,tail,.0,.096,37.,.192)
			_mode(b,hz*2.016,.487,tail*.8,.0,.046,98.,.099)
			_mode(b,hz*3.021,.284,tail*.76,.038,.085,77.,.197)
			_mode(b,hz*4.22,.161,tail*.53,.052,.041,33.,.113)
			_breath(b,990,167,1.239,tail*.482,0.,.034)
			if doom:
				_chime(b,D4*.5,.423,.876,.329)
			echo = .269
	return _encode(b,echo)

func _stream(data: PackedByteArray, stereo: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = stereo
	wav.mix_rate = RATE
	wav.data = data
	return wav

func _encode(b: PackedFloat32Array, echo: float) -> AudioStreamWAV:
	if echo>0:
		var wet := 0.0
		for i in range(4753,b.size()):
			wet += (b[i-4753]+b[i-3101]*.72+b[i-1793]*.67-wet)*.56
			b[i] += wet*echo
	var peak := .001
	for x in b:
		peak = maxf(peak,absf(x))
	var scale := 28600.0/peak
	var data := PackedByteArray()
	data.resize(b.size()*2)
	for i in b.size():
		var ramp := minf(1.0,(b.size()-i)/1392.)
		data.encode_s16(i*2,int(b[i]*scale*ramp))
	return _stream(data,false)

func _wind() -> AudioStreamWAV:
	var frames := int(RATE*13.8)
	var seam := int(RATE*.68)
	var data := PackedByteArray()
	data.resize(frames*4)
	for c in 2:
		var airflow := PackedFloat32Array()
		airflow.resize(frames+seam)
		var low := 0.0
		var mid := 0.0
		var high := 0.0
		var rumble := 0.0
		var seed0 := 2017+47*c
		for i in airflow.size():
			var t := float(i)/RATE
			var swell := .51+.164*sin(.823*t+.3*c)+.109*sin(1.71*t)+.096*cos(2.26*t+.71*c)
			seed0 = (seed0*48271)%2147483647
			var noise := seed0*.000000000931322575-1.0
			low += (noise-low)*.075
			rumble += (low-rumble)*.017
			mid += (noise-mid)*(.18+swell*.31)
			high += (noise-high)*.85
			var leaves := (high-mid)*(.019+.18*swell*swell)
			airflow[i] = ((low-rumble)*1.32+(mid-low)*.206+leaves)*swell
		for i in frames:
			var x := airflow[i+seam]
			if i>=frames-seam:
				var j := i-frames+seam
				x = lerpf(x,airflow[j],smoothstep(0.,seam,j))
			data.encode_s16(i*4+2*c,clampi(int(x*30200),-32767,32767))
	var wav := _stream(data,true)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = frames
	return wav

