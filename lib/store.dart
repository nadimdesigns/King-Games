import 'dart:io';

import 'package:flutter/foundation.dart';

import 'backend/repo.dart';
import 'student.dart';

/// All student state. Changes show on screen at once (optimistic); a failed save reloads the truth from the repo.
class StudentStore extends ChangeNotifier {
  StudentStore(this._repo);
  final StudentRepo _repo;

  List<Student> _all = const [];
  bool loading = true;
  String? error;

  List<Student> get active => _all.where((s) => s.deletedAt == null).toList();
  List<Student> get trash => _all.where((s) => s.deletedAt != null).toList()..sort((a, b) => b.deletedAt!.compareTo(a.deletedAt!));
  Student? byId(String id) {
    for (final s in _all) {
      if (s.id == id) return s;
    }
    return null;
  }

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      _all = await _repo.loadAll();
    } catch (e) {
      error = '$e';
    }
    loading = false;
    notifyListeners();
  }

  Future<void> _write(Student next) async {
    final i = _all.indexWhere((s) => s.id == next.id);
    if (i < 0) return;
    _all = List.of(_all)..[i] = next;
    notifyListeners();
    try {
      await _repo.update(next);
    } catch (e) {
      error = '$e';
      await load();
    }
  }

  Future<void> save(Student s) => _write(s);
  Future<void> softDelete(Student s) => _write(s.copyWith(deletedAt: DateTime.now()));
  Future<void> restore(Student s) => _write(s.copyWith(deletedAt: null));

  Future<void> purge(Student s) async {
    _all = _all.where((x) => x.id != s.id).toList();
    notifyListeners();
    try {
      await _repo.purge(s);
    } catch (e) {
      error = '$e';
      await load();
    }
  }

  Future<void> setPhoto(Student s, File photo) async {
    try {
      final url = await _repo.saveAvatar(s, photo);
      await _write((byId(s.id) ?? s).copyWith(avatarUrl: url));
    } catch (e) {
      error = '$e';
      notifyListeners();
    }
  }
}
