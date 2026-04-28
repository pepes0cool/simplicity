import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:web_socket_channel/io.dart';

/// Narrow interface around the pose-detection WebSocket so tests can inject a
/// fake instead of opening a real network connection.
abstract class PoseWsClient {
  /// Open (or re-open) a connection. Safe to call multiple times — closes the
  /// previous connection first.
  Future<void> connect(String wsUrl, String authToken);

  /// Send a JPEG frame to the server. No-op when not connected.
  void send(Uint8List frame);

  /// JSON-decoded messages from the server. Stream completes on disconnect.
  Stream<Map<String, dynamic>> get messages;

  /// WS close code available after [messages] completes; null until then.
  int? get closeCode;

  /// Close the connection gracefully.
  Future<void> close();
}

// ---------------------------------------------------------------------------
// Live implementation
// ---------------------------------------------------------------------------

class LivePoseWsClient implements PoseWsClient {
  static const _logTag = 'AiCam';

  IOWebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  StreamController<Map<String, dynamic>>? _msgController;
  int? _closeCode;
  int _msgLogged = 0;

  @override
  int? get closeCode => _closeCode;

  @override
  Future<void> connect(String wsUrl, String authToken) async {
    await close();

    _closeCode = null;
    _msgLogged = 0;
    _msgController = StreamController<Map<String, dynamic>>();

    developer.log(
      'LivePoseWsClient connecting url=$wsUrl',
      name: _logTag,
    );

    final channel = IOWebSocketChannel.connect(
      Uri.parse(wsUrl),
      headers: {'Authorization': 'Bearer $authToken'},
      pingInterval: const Duration(seconds: 20),
    );
    _channel = channel;

    _subscription = channel.stream.listen(
      _onRawMessage,
      onDone: () {
        _closeCode = channel.closeCode;
        developer.log(
          'LivePoseWsClient onDone code=$_closeCode',
          name: _logTag,
        );
        _msgController?.close();
      },
      onError: (Object e, StackTrace s) {
        developer.log(
          'LivePoseWsClient onError error=$e',
          name: _logTag,
          error: e,
          stackTrace: s,
        );
        _msgController?.addError(e, s);
      },
      cancelOnError: true,
    );
  }

  void _onRawMessage(dynamic data) {
    // Log the first 20 raw payloads to help diagnose malformed JSON on device.
    if (_msgLogged < 20) {
      final raw = data is String
          ? data
          : data is List<int>
          ? utf8.decode(data, allowMalformed: true)
          : data.toString();
      final head = raw.length > 200 ? raw.substring(0, 200) : raw;
      developer.log('ws recv#$_msgLogged head=$head', name: _logTag);
      _msgLogged++;
    }

    try {
      final decoded = data is String
          ? jsonDecode(data)
          : data is List<int>
          ? jsonDecode(utf8.decode(data))
          : null;
      if (decoded is Map<String, dynamic>) {
        _msgController?.add(decoded);
      }
    } catch (_) {
      // Ignore malformed frames; server will send a good frame next.
    }
  }

  @override
  void send(Uint8List frame) {
    _channel?.sink.add(frame);
  }

  @override
  Stream<Map<String, dynamic>> get messages =>
      _msgController?.stream ?? const Stream.empty();

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    final ctrl = _msgController;
    _msgController = null;
    if (ctrl != null && !ctrl.isClosed) await ctrl.close();
  }
}

// ---------------------------------------------------------------------------
// Test double
// ---------------------------------------------------------------------------

/// In-memory WS client. Tests push scripted server replies via [pushMessage]
/// and simulate disconnects via [simulateDisconnect].
class FakePoseWsClient implements PoseWsClient {
  StreamController<Map<String, dynamic>>? _controller;
  int? _closeCode;

  /// Every JPEG frame passed to [send] is recorded here.
  final List<Uint8List> sentFrames = [];

  @override
  int? get closeCode => _closeCode;

  @override
  Future<void> connect(String wsUrl, String authToken) async {
    // Close old controller cleanly (subscription already cancelled by caller).
    if (_controller != null && !_controller!.isClosed) {
      await _controller!.close();
    }
    _controller = StreamController<Map<String, dynamic>>();
    _closeCode = null;
  }

  @override
  void send(Uint8List frame) {
    sentFrames.add(frame);
  }

  @override
  Stream<Map<String, dynamic>> get messages =>
      _controller?.stream ?? const Stream.empty();

  @override
  Future<void> close() async {
    if (_controller != null && !_controller!.isClosed) {
      await _controller!.close();
    }
  }

  /// Inject a server response into the messages stream.
  void pushMessage(Map<String, dynamic> msg) {
    _controller?.add(msg);
  }

  /// Close the stream as if the server dropped the connection.
  void simulateDisconnect({int? closeCode}) {
    _closeCode = closeCode;
    if (_controller != null && !_controller!.isClosed) {
      _controller!.close();
    }
  }
}
