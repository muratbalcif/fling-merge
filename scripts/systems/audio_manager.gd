## Autoload "Audio": one call per sound event, throttled, with volume/mute saved in GameState.
## Placeholder sounds are synthesized at startup (no audio assets yet); swap SOUNDS
## entries for AudioStream resources when real sounds exist.
extends Node

## event -> [start Hz, end Hz, seconds, noise?]
const SOUNDS := {
	"launch": [300.0, 700.0, 0.12, false],
	"collide": [160.0, 110.0, 0.05, false],
	"merge": [520.0, 880.0, 0.14, false],
	"special": [200.0, 60.0, 0.35, true],      # bomb explosion etc.
	"powerup": [660.0, 1320.0, 0.2, false],
	"bumper": [900.0, 500.0, 0.08, false],
	"break": [400.0, 100.0, 0.25, true],
	"game_over": [440.0, 110.0, 0.6, false],
	"challenge_complete": [523.0, 1046.0, 0.5, false],
	"warning": [1000.0, 1000.0, 0.1, false],
}
const MIN_GAP_MS := 60          # same event can't retrigger faster than this
const COLLIDE_GAP_MS := 120     # collisions are frequent; throttle harder
const POOL_SIZE := 6
const MIX_RATE := 22050

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _last_ms := {}
var _next_player := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for ev in SOUNDS:
		var s: Array = SOUNDS[ev]
		_streams[ev] = _synth(s[0], s[1], s[2], s[3])
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	apply_settings()

func play(event: String) -> void:
	if not _streams.has(event):
		push_warning("unknown sound event: " + event)
		return
	var now := Time.get_ticks_msec()
	var gap := COLLIDE_GAP_MS if event == "collide" else MIN_GAP_MS
	if now - int(_last_ms.get(event, -100000)) < gap:
		return
	_last_ms[event] = now
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	p.stream = _streams[event]
	p.play()

func set_volume(v: float) -> void:
	GameState.volume = clampf(v, 0.0, 1.0)
	apply_settings()
	GameState.save_stats()

func set_muted(m: bool) -> void:
	GameState.muted = m
	apply_settings()
	GameState.save_stats()

func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(GameState.volume, 0.0001)))
	AudioServer.set_bus_mute(0, GameState.muted or GameState.volume <= 0.0)

func _synth(f0: float, f1: float, dur: float, noise: bool) -> AudioStreamWAV:
	var n := int(MIX_RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += TAU * lerpf(f0, f1, t) / MIX_RATE
		var s := randf_range(-1.0, 1.0) * 0.6 + sin(phase) * 0.4 if noise else sin(phase)
		var env := (1.0 - t) * minf(1.0, i / 150.0)  # short attack, linear decay
		data.encode_s16(i * 2, int(s * env * 0.45 * 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.data = data
	return w
