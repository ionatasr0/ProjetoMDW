extends Node
## Caixa-preta: anota em user://caixa_preta.txt o que o jogo estava fazendo e grava na hora. Se a sessão anterior
## fechou sozinha, o menu mostra o fim do registro (dá para copiar) e o jogo liga o MODO SEGURO: sem vibração,
## número de dano, pausa no impacto, brilho e bordas suavizadas. Fica só no aparelho; nada é enviado.

const PATH := "user://caixa_preta.txt"
const FLAG := "user://sessao_aberta"

class Ouvido extends Logger:
	var dono: Node
	var _dentro := false

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, _type: int, _bt: Array[ScriptBacktrace]) -> void:
		if _dentro or dono == null:
			return
		_dentro = true
		dono.call_deferred("marca", "ERRO %s:%d %s %s %s" % [file.get_file(), line, function, code.left(90), rationale.left(120)])
		_dentro = false

var ultimo_relatorio: String = ""        ## fim do registro da sessão que caiu ("" = fechou normal)
var modo_seguro: bool = false
var _f: FileAccess
var _t: float = 0.0
var _erros: int = 0
var _ouvido: Ouvido


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless" and not OS.get_cmdline_user_args().has("--caixa"):
		return
	if FileAccess.file_exists(FLAG) and FileAccess.file_exists(PATH):
		var linhas := FileAccess.get_file_as_string(PATH).split("\n", false)
		ultimo_relatorio = "\n".join(linhas.slice(0, 3)) + "\n…\n" + "\n".join(linhas.slice(maxi(3, linhas.size() - 14)))
		modo_seguro = true
	_f = FileAccess.open(PATH, FileAccess.WRITE)
	_abre(true)
	marca("MDW %s | %s | Android/OS %s | %s" % [ProjectSettings.get_setting("application/config/version"), OS.get_model_name(), OS.get_version(), OS.get_processor_name()])
	marca("GPU %s | %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	marca("modo seguro: %s" % ("SIM" if modo_seguro else "não"))
	_ouvido = Ouvido.new()
	_ouvido.dono = self
	OS.add_logger(_ouvido)


func _abre(sim: bool) -> void:
	if sim:
		var a := FileAccess.open(FLAG, FileAccess.WRITE)
		if a:
			a.store_string("1")
	elif FileAccess.file_exists(FLAG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FLAG))


## Uma linha, gravada no disco na hora (sobrevive ao fechamento forçado).
func marca(texto: String) -> void:
	if _f == null:
		return
	if texto.begins_with("ERRO"):
		_erros += 1
		if _erros > 60:
			return
	if _f.get_length() > 400000:
		return
	_f.store_line("%.2f %s" % [Time.get_ticks_msec() / 1000.0, texto])
	_f.flush()


func _process(delta: float) -> void:
	if _f == null:
		return
	_t += delta / maxf(Engine.time_scale, 0.05)
	if _t >= 3.0:
		_t = 0.0
		marca("pulso fps=%d video=%dMB ram=%dMB nos=%d inimigos=%d" % [Engine.get_frames_per_second(),
			int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), int(OS.get_static_memory_usage() / 1048576.0),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), get_tree().get_nodes_in_group("inimigo").size()])


func _notification(what: int) -> void:
	if _f == null:
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST:
			marca("saiu/minimizou")
			_abre(false)
		NOTIFICATION_APPLICATION_RESUMED:
			marca("voltou")
			_abre(true)
		NOTIFICATION_PREDELETE:
			_abre(false)


func _exit_tree() -> void:
	if _f:
		marca("fechou normal")
		_abre(false)
	if _ouvido:
		OS.remove_logger(_ouvido)
