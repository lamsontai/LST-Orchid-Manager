import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

class GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _inner = http.Client();

  GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
  }
}

class GoogleAuthService {
  // Sử dụng quyền tối thiểu drive.file: chỉ truy cập tệp/thư mục do chính ứng dụng tạo ra
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: <String>[
      'email',
      'https://www.googleapis.com/auth/drive.file',
    ],
  );

  GoogleSignInAccount? _currentUser;
  GoogleSignInAccount? get currentUser => _currentUser;

  bool get isSignedIn => _currentUser != null;

  Future<GoogleSignInAccount?> signInSilently() async {
    try {
      _currentUser = await _googleSignIn.signInSilently();
      return _currentUser;
    } catch (_) {
      return null;
    }
  }

  Future<GoogleSignInAccount?> signIn() async {
    _currentUser = await _googleSignIn.signIn();
    return _currentUser;
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    _currentUser = null;
  }

  Future<void> disconnect() async {
    await _googleSignIn.disconnect();
    _currentUser = null;
  }

  /// Lấy authenticated HTTP client; tự động làm mới token nếu hết hạn
  Future<GoogleAuthClient?> getAuthenticatedClient() async {
    _currentUser ??= await _googleSignIn.signInSilently();
    if (_currentUser == null) return null;
    try {
      final headers = await _currentUser!.authHeaders;
      return GoogleAuthClient(headers);
    } catch (_) {
      // Token hết hạn hoặc bị thu hồi -> thử làm mới
      try {
        _currentUser = await _googleSignIn.signInSilently(suppressErrors: false);
        if (_currentUser == null) return null;
        final headers = await _currentUser!.authHeaders;
        return GoogleAuthClient(headers);
      } catch (_) {
        return null;
      }
    }
  }
}
