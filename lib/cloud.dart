import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'config.dart';

class Resp {
  final int status;
  final dynamic body;
  Resp(this.status, this.body);
  bool get ok => status >= 200 && status < 300;
  String get error {
    final b = body;
    if (b is Map) {
      final m = b['message'] ?? b['msg'] ?? b['error_description'] ?? b['error'];
      if (m != null) return m.toString();
    }
    return b?.toString() ?? 'error $status';
  }
}

class Cloud {
  Cloud(this.prefs) {
    access = prefs.getString('s_access');
    refresh = prefs.getString('s_refresh');
    uid = prefs.getString('s_uid');
  }
  final SharedPreferences prefs;
  String? access, refresh, uid;

  bool get hasSession => refresh != null && uid != null;

  static String emailFor(String code, String user) =>
      '${code.trim().toLowerCase()}.${user.trim().toLowerCase()}@meters.app';

  Future<void> _save(Map j) async {
    access = j['access_token'];
    refresh = j['refresh_token'];
    uid = (j['user'] as Map?)?['id'] ?? uid;
    await prefs.setString('s_access', access!);
    await prefs.setString('s_refresh', refresh!);
    if (uid != null) await prefs.setString('s_uid', uid!);
  }

  Future<void> clear() async {
    access = refresh = uid = null;
    for (final k in ['s_access', 's_refresh', 's_uid']) {
      await prefs.remove(k);
    }
  }

  Map<String, String> _h([Map<String, String>? extra]) => {
        'apikey': supabaseAnonKey,
        'Authorization': 'Bearer ${access ?? supabaseAnonKey}',
        ...?extra,
      };

  Future<String?> login(String code, String user, String pass) async {
    try {
      final r = await http
          .post(Uri.parse('$supabaseUrl/auth/v1/token?grant_type=password'),
              headers: {'apikey': supabaseAnonKey, 'Content-Type': 'application/json'},
              body: jsonEncode({'email': emailFor(code, user), 'password': pass}))
          .timeout(const Duration(seconds: 25));
      final j = jsonDecode(r.body);
      if (r.statusCode == 200) {
        await _save(j);
        return null;
      }
      return r.statusCode == 400 ? 'bad_login' : 'net';
    } catch (_) {
      return 'net';
    }
  }

  Future<bool> _refresh() async {
    if (refresh == null) return false;
    try {
      final r = await http
          .post(Uri.parse('$supabaseUrl/auth/v1/token?grant_type=refresh_token'),
              headers: {'apikey': supabaseAnonKey, 'Content-Type': 'application/json'},
              body: jsonEncode({'refresh_token': refresh}))
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) {
        await _save(jsonDecode(r.body));
        return true;
      }
      if (r.statusCode == 400 || r.statusCode == 401) await clear();
    } catch (_) {}
    return false;
  }

  Future<Resp> _send(String method, String path,
      {Object? body, Map<String, String>? headers, Uint8List? bytes}) async {
    Future<http.Response> go() async {
      final req = http.Request(method, Uri.parse('$supabaseUrl$path'));
      req.headers.addAll(_h({
        if (body != null) 'Content-Type': 'application/json',
        ...?headers,
      }));
      if (bytes != null) {
        req.bodyBytes = bytes;
      } else if (body != null) {
        req.body = jsonEncode(body);
      }
      final s = await req.send().timeout(const Duration(seconds: 30));
      return http.Response.fromStream(s);
    }

    try {
      var r = await go();
      if (r.statusCode == 401 && await _refresh()) r = await go();
      dynamic b;
      try {
        b = r.body.isEmpty ? null : jsonDecode(utf8.decode(r.bodyBytes));
      } catch (_) {
        b = r.body;
      }
      return Resp(r.statusCode, b);
    } catch (e) {
      return Resp(0, 'net');
    }
  }

  Future<Resp> get(String path) => _send('GET', path);
  Future<Resp> post(String path, Object body, {bool merge = false, bool ignore = false}) => _send('POST', path,
      body: body, headers: {'Prefer': ignore ? 'resolution=ignore-duplicates,return=minimal' : merge ? 'resolution=merge-duplicates,return=minimal' : 'return=minimal'});
  Future<Resp> patch(String path, Object body) =>
      _send('PATCH', path, body: body, headers: {'Prefer': 'return=minimal'});
  Future<Resp> delete(String path) => _send('DELETE', path);
  Future<Resp> rpc(String fn, Map<String, dynamic> args) => _send('POST', '/rest/v1/rpc/$fn', body: args);

  Future<bool> upload(String path, Uint8List bytes) async {
    final r = await _send('POST', '/storage/v1/object/meter-photos/$path',
        bytes: bytes, headers: {'Content-Type': 'image/jpeg', 'x-upsert': 'true'});
    return r.ok;
  }
}
