## Minimal HTTP/1.1 file server for real-socket tests (T-027b vehicle library): serves `routes`
## (path -> bytes) on `127.0.0.1:<port>`, 404 otherwise, one request per connection.
## Public: `start() -> int` (bound port, 0 on failure), `stop()`, `routes`, `served` (paths hit).
class_name TinyHttpServer
extends Node

var routes: Dictionary = {}
var served: PackedStringArray = PackedStringArray()

var _server: TCPServer = TCPServer.new()
var _peers: Array[StreamPeerTCP] = []
var _buffers: Dictionary = {}


func start() -> int:
	for port: int in range(48100, 48200):
		if _server.listen(port, "127.0.0.1") == OK:
			return port
	return 0


func stop() -> void:
	for peer: StreamPeerTCP in _peers:
		peer.disconnect_from_host()
	_peers.clear()
	_server.stop()


func _process(_delta: float) -> void:
	while _server.is_connection_available():
		var peer: StreamPeerTCP = _server.take_connection()
		_peers.append(peer)
		_buffers[peer] = ""
	for peer: StreamPeerTCP in _peers.duplicate():
		peer.poll()
		var avail: int = peer.get_available_bytes()
		if avail > 0:
			_buffers[peer] = str(_buffers[peer]) + peer.get_utf8_string(avail)
		var text: String = str(_buffers[peer])
		if text.contains("\r\n\r\n"):
			_respond(peer, text.get_slice(" ", 1))
			_peers.erase(peer)
			_buffers.erase(peer)


func _respond(peer: StreamPeerTCP, path: String) -> void:
	served.append(path)
	var body: PackedByteArray = routes.get(path, PackedByteArray())
	var status: String = "200 OK" if routes.has(path) else "404 Not Found"
	var head: String = "HTTP/1.1 %s\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [status, body.size()]
	peer.put_data(head.to_utf8_buffer())
	peer.put_data(body)
	peer.disconnect_from_host()
