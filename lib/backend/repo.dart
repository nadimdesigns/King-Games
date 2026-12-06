import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../student.dart';
import 'config.dart';

/// Where students live. Two implementations: in memory (no backend) and Supabase REST (PostgREST + Storage, plain `http`).
abstract class StudentRepo {
  Future<List<Student>> loadAll();
  Future<void> update(Student s);
  Future<void> purge(Student s);

  /// Stores a picked photo and returns what to keep in `avatarUrl`.
  Future<String> saveAvatar(Student s, File photo);
}

class LocalRepo implements StudentRepo {
  final List<Student> _rows = seedStudents();

  @override
  Future<List<Student>> loadAll() async => List.of(_rows);

  @override
  Future<void> update(Student s) async {
    final i = _rows.indexWhere((x) => x.id == s.id);
    if (i >= 0) _rows[i] = s;
  }

  @override
  Future<void> purge(Student s) async => _rows.removeWhere((x) => x.id == s.id);

  @override
  Future<String> saveAvatar(Student s, File photo) async => photo.path;
}

class RemoteRepo implements StudentRepo {
  final _h = {'apikey': supabaseKey, 'Authorization': 'Bearer $supabaseKey'};
  Uri _rest(String q) => Uri.parse('$supabaseUrl/rest/v1/${Uri.encodeComponent(tableName)}$q');

  void _ok(http.Response r) {
    if (r.statusCode >= 300) throw HttpException('HTTP ${r.statusCode}: ${r.body}');
  }

  @override
  Future<List<Student>> loadAll() async {
    final r = await http.get(_rest('?select=*&order=created_at.asc'), headers: _h);
    _ok(r);
    return (jsonDecode(utf8.decode(r.bodyBytes)) as List).map((e) => Student.fromRow(e as Map<String, dynamic>)).toList();
  }

  @override
  Future<void> update(Student s) async {
    final r = await http.patch(_rest('?id=eq.${s.id}'), headers: {..._h, 'Content-Type': 'application/json'}, body: jsonEncode(s.toRow()));
    _ok(r);
  }

  @override
  Future<void> purge(Student s) async {
    _ok(await http.delete(_rest('?id=eq.${s.id}'), headers: _h));
    // The photo goes with the row (best effort).
    try {
      await http.delete(Uri.parse('$supabaseUrl/storage/v1/object/$avatarBucket/${s.id}.jpg'), headers: _h);
    } catch (_) {}
  }

  @override
  Future<String> saveAvatar(Student s, File photo) async {
    final r = await http.post(
      Uri.parse('$supabaseUrl/storage/v1/object/$avatarBucket/${s.id}.jpg'),
      headers: {..._h, 'Content-Type': 'image/jpeg', 'x-upsert': 'true'},
      body: await photo.readAsBytes(),
    );
    _ok(r);
    return '$supabaseUrl/storage/v1/object/public/$avatarBucket/${s.id}.jpg?v=${DateTime.now().millisecondsSinceEpoch}';
  }
}

StudentRepo createRepo() => backendConfigured ? RemoteRepo() : LocalRepo();
