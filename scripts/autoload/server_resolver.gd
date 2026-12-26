## ServerResolver (autoload): convierte un codigo corto (ej: BRK-4821) en el
## endpoint del relay/proxy protegido + token de sesion. El jugador NUNCA ve
## ni comparte la IP publica del host (anti-DDoS; pensado para servidores
## pagos mensuales en la store).
##
## Modos de operacion:
##  1. Relay real:   resolver_url configurado (env SERVER_RESOLVER_URL o cfg).
##  2. Mock local:   resolver_url vacio -> BRK-XXXX resuelve a 127.0.0.1:7777.
##  3. Directo:      se puede escribir una IP/LAN (ej: 192.168.1.5:7777)
##                   en el mismo campo, para pruebas en red local.
extends Node

const DEFAULT_CFG := "res://config/resolver_default.cfg"
const USER_CFG := "user://resolver.cfg"

var resolver_url := ""
var timeout_seconds := 6.0
var mock_address := "127.0.0.1"
var mock_port := 7777


func _ready() -> void:
	_load_config()


func _load_config() -> void:
	var cfg := ConfigFile.new()
	var loaded := false
	if cfg.load(USER_CFG) == OK:
		loaded = true
	elif cfg.load(DEFAULT_CFG) == OK:
		loaded = true
	if loaded:
		resolver_url = str(cfg.get_value("resolver", "resolver_url", ""))
		timeout_seconds = float(cfg.get_value("resolver", "timeout_seconds", 6.0))
		mock_address = str(cfg.get_value("resolver", "mock_address", "127.0.0.1"))
		mock_port = int(cfg.get_value("resolver", "mock_port", 7777))
	# La variable de entorno tiene prioridad maxima (deploys / CI).
	var env_url := OS.get_environment("SERVER_RESOLVER_URL")
	if not env_url.is_empty():
		resolver_url = env_url
	print("[ServerResolver] endpoint='%s' (vacio = modo mock local)" % resolver_url)


func _err(error_key: String) -> Dictionary:
	return {"ok": false, "error": error_key, "address": "", "port": 0, "token": "", "region": "", "mock": false}


## Resuelve un codigo o direccion. Es una corrutina: usar con await.
func resolve(code: String) -> Dictionary:
	var clean := code.strip_edges().to_upper()
	if clean.is_empty():
		return _err("JOIN_ERR_EMPTY")
	# 3) Direccion directa (LAN / pruebas): admite "192.168.1.5" o "192.168.1.5:7777".
	if _looks_like_address(clean):
		var parsed := _parse_address(clean)
		if parsed.is_empty():
			return _err("JOIN_ERR_RESOLVE")
		return {
			"ok": true, "error": "",
			"address": parsed[0], "port": parsed[1],
			"token": "", "region": "lan", "mock": true,
		}
	# 2) Mock local: sin backend relay, todo codigo resuelve a 127.0.0.1:7777.
	if resolver_url.is_empty():
		print("[ServerResolver] MOCK: '%s' -> %s:%d" % [clean, mock_address, mock_port])
		return {
			"ok": true, "error": "",
			"address": mock_address, "port": mock_port,
			"token": "mock-" + clean, "region": "local", "mock": true,
		}
	# 1) Relay real: consulta HTTP y parsea JSON.
	return await _request_relay(clean)


func _request_relay(code: String) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = timeout_seconds
	add_child(http)
	var sep := "&" if resolver_url.contains("?") else "?"
	var url := resolver_url + sep + "code=" + code.uri_encode()
	var err := http.request(url, [], HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		return _err("JOIN_ERR_RESOLVE")
	var result: Array = await http.request_completed
	http.queue_free()
	var http_result: int = result[0]
	var response_code: int = result[1]
	var body: PackedByteArray = result[3]
	if http_result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		print("[ServerResolver] Falha HTTP: result=%d code=%d" % [http_result, response_code])
		return _err("JOIN_ERR_RESOLVE")
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY or not bool(data.get("ok", false)):
		return _err("JOIN_ERR_RESOLVE")
	return {
		"ok": true, "error": "",
		"address": str(data.get("address", "")),
		"port": int(data.get("port", 7777)),
		"token": str(data.get("token", "")),
		"region": str(data.get("region", "")),
		"mock": false,
	}


func _looks_like_address(text: String) -> bool:
	var host := text.split(":")[0]
	if host == "localhost":
		return true
	if host.begins_with("192.168.") or host.begins_with("10.") or host.begins_with("127."):
		return true
	# IPv4 generico
	var parts := host.split(".")
	if parts.size() == 4:
		var all_num := true
		for p in parts:
			if not p.is_valid_int():
				all_num = false
		return all_num
	return false


func _parse_address(text: String) -> Array:
	var host := text.split(":")[0]
	var port := 7777
	if text.contains(":"):
		var ps := text.split(":")
		if ps.size() >= 2 and ps[1].is_valid_int():
			port = int(ps[1])
	if host.is_empty():
		return []
	return [host, port]
