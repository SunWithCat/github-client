import 'dart:convert';

import 'package:ghclient/common/utils/app_log.dart';
import 'package:ghclient/models/my_user_model.dart';
import 'package:ghclient/models/repo.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive/hive.dart';

class StorageService {
  static final StorageService _instance = StorageService._internal();
  static const String _boxName = 'authBox';
  static const String _tokenKey = 'auth_token';

  static const String _userKey = 'user_info';
  static const String _reposKey = 'user_repos';
  static const String _starredKey = 'user_starred';
  static const String _readmeKey = 'user_readme';
  static const String _themeModeKey = 'theme_mode';
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  // 获取盒子的实例
  Box? _box;

  factory StorageService() {
    return _instance;
  }

  StorageService._internal();

  Box? _resolveBox() {
    if (_box != null && _box!.isOpen) return _box;
    if (Hive.isBoxOpen(_boxName)) {
      _box = Hive.box(_boxName);
      return _box;
    }
    _box = null;
    AppLog.w('authBox 未打开');
    return null;
  }

  // 初始化方法
  Future<void> init() async {
    _resolveBox();
  }

  // 保存 token
  Future<void> saveToken(String token) async {
    await _secureStorage.write(key: _tokenKey, value: token);
  }

  // 获取 token
  Future<String?> getToken() async {
    String? secureToken;
    try {
      secureToken = await _secureStorage.read(key: _tokenKey);
    } catch (e, s) {
      AppLog.e('读取安全存储 Token 失败，正在清理损坏条目', e, s);
      await _secureStorage.delete(key: _tokenKey);
    }
    if (secureToken != null) return secureToken;

    final box = _resolveBox();
    if (box == null) return null;
    final legacyToken = box.get(_tokenKey) as String?;
    if (legacyToken != null) {
      await _secureStorage.write(key: _tokenKey, value: legacyToken);
      await box.delete(_tokenKey);
    }
    return legacyToken;
  }

  // 保存用户信息
  Future<void> saveUser(User user) async {
    final box = _resolveBox();
    if (box == null) return;
    await box.put(_userKey, jsonEncode(user.toJson()));
  }

  // 获取用户信息
  Future<User?> getUser() async {
    final box = _resolveBox();
    if (box == null) return null;
    final String? data = box.get(_userKey);
    if (data == null) return null;
    try {
      return User.fromJson(jsonDecode(data));
    } catch (e, s) {
      AppLog.e('读取缓存 User 失败😅', e, s);
      return null;
    }
  }

  // 保存仓库列表
  Future<void> saveRepos(List<Repo> repos) async {
    final box = _resolveBox();
    if (box == null) return;
    final String data = jsonEncode(repos.map((e) => e.toJson()).toList());
    await box.put(_reposKey, data);
  }

  // 获取仓库列表
  Future<List<Repo>> getRepos() async {
    final box = _resolveBox();
    if (box == null) return [];
    final String? data = box.get(_reposKey);
    if (data == null) return [];
    try {
      final List<dynamic> list = jsonDecode(data);
      return list.map((e) => Repo.fromJson(e)).toList();
    } catch (e, s) {
      AppLog.e('读取缓存 Repos 失败😅', e, s);
      return [];
    }
  }

  // ⭐ 保存 Star 仓库列表
  Future<void> saveStarredRepos(List<Repo> repos) async {
    final box = _resolveBox();
    if (box == null) return;
    final String data = jsonEncode(repos.map((e) => e.toJson()).toList());
    await box.put(_starredKey, data);
  }

  // 🌟 获取 Star 仓库列表
  Future<List<Repo>> getStarredRepos() async {
    final box = _resolveBox();
    if (box == null) return [];
    final String? data = box.get(_starredKey);
    if (data == null) return [];
    try {
      final List<dynamic> list = jsonDecode(data);
      return list.map((e) => Repo.fromJson(e)).toList();
    } catch (e, s) {
      AppLog.e('读取缓存 Starred Repos 失败😅', e, s);
      return [];
    }
  }

  // 📝 保存 README
  Future<void> saveReadme(String content) async {
    final box = _resolveBox();
    if (box == null) return;
    await box.put(_readmeKey, content);
  }

  // 📜 获取 README
  Future<String?> getReadme() async {
    final box = _resolveBox();
    if (box == null) return null;
    return box.get(_readmeKey);
  }

  // 读取本地保存的主题配置
  String? getThemeMode() {
    final box = _resolveBox();
    if (box == null) return null;
    final value = box.get(_themeModeKey);
    return value is String ? value : null;
  }

  // 保存主题配置
  Future<void> saveThemeMode(String mode) async {
    final box = _resolveBox();
    if (box == null) return;
    await box.put(_themeModeKey, mode);
  }

  // 清除 token
  Future<void> clearToken() async {
    await _secureStorage.delete(key: _tokenKey);
    final box = _resolveBox();
    if (box == null) return;
    await box.delete(_tokenKey);
    await box.delete(_userKey);
    await box.delete(_reposKey);
    await box.delete(_starredKey);
    await box.delete(_readmeKey);
    // 移除 _box.close() 调用，保持 Box 在应用生命周期内打开
    // Box 应该只在应用退出时关闭
  }
}
