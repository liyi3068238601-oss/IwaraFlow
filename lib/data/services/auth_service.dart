import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:iwara_flow/core/network/exceptions.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/core/storage/settings_store.dart';
import 'package:iwara_flow/data/models/auth_session.dart';
import 'package:iwara_flow/data/models/user_profile.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/services/user_library_service.dart';

class AuthService extends ChangeNotifier {
  AuthService({
    required IwaraApiClient apiClient,
    required SettingsStore settings,
    UserLibraryService? userLibrary,
  }) : _api = apiClient,
       _settings = settings,
       _library = userLibrary;
  final IwaraApiClient _api;
  final SettingsStore _settings;
  final UserLibraryService? _library;
  Future<String?>? _refreshInFlight;
  int _generation = 0;
  bool _disposed = false;
  IwaraUser? _user;
  IwaraUser? get currentUser => _user;
  UserProfile? _profile;
  UserProfile? get currentProfile => _profile;
  bool get isLoggedIn =>
      _user != null &&
      (_settings.authAccessToken.isNotEmpty ||
          _settings.authRefreshToken.isNotEmpty);
  bool _busy = false, _syncing = false;
  bool get isBusy => _busy;
  bool get isSyncingFollowing => _syncing;
  String? _error;
  String? get lastError => _error;
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> init() async {
    _api.configureAuth(
      accessTokenProvider: () => _settings.authAccessToken,
      tokenRefresher: () => ensureValidAccessToken(forceRefresh: true),
    );
    if (_settings.authUserJson.isNotEmpty) {
      try {
        final user = IwaraUser.fromJson(
          jsonDecode(_settings.authUserJson) as Map<String, dynamic>,
        );
        if (user.id.isNotEmpty) _user = user;
      } catch (_) {
        _user = null;
      }
    }
    if (_settings.authProfileJson.isNotEmpty) {
      try {
        final profile = UserProfile.fromJson(
          jsonDecode(_settings.authProfileJson) as Map<String, dynamic>,
        );
        if (profile.user.id.isNotEmpty) _profile = profile;
      } catch (_) {
        _profile = null;
      }
    }
    _notify();
    try {
      final access = await ensureValidAccessToken();
      if (access != null && (_user == null || _profile == null)) {
        await refreshProfile();
      }
    } catch (_) {
      /* Keep the cached profile available offline. */
    }
  }

  Future<String?> ensureValidAccessToken({bool forceRefresh = false}) async {
    final access = _settings.authAccessToken;
    if (!forceRefresh && !isJwtExpired(access)) return access;
    if (_settings.authRefreshToken.isEmpty) {
      if (access.isNotEmpty) await logout();
      return null;
    }
    return _refreshInFlight ??= _refresh(
      _generation,
    ).whenComplete(() => _refreshInFlight = null);
  }

  Future<String?> _refresh(int generation) async {
    try {
      final token = await _api.refreshAccessToken(_settings.authRefreshToken);
      if (generation != _generation) return null;
      await _settings.setAuthAccessToken(token);
      return generation == _generation ? token : null;
    } on CloudflareChallengeException {
      rethrow;
    } on IwaraApiException catch (e) {
      if (e.statusCode != 401) rethrow;
      if (generation == _generation) await logout();
      return null;
    }
  }

  Future<bool> loginWithPassword({
    required String email,
    required String password,
  }) => _login(() async {
    final refresh = await _api.loginWithCredentials(
      email: email.trim(),
      password: password,
    );
    return (refresh, await _api.refreshAccessToken(refresh));
  });
  Future<bool> loginWithToken({
    required String token,
    bool isAccessToken = false,
  }) => _login(() async {
    final value = token.trim();
    if (value.isEmpty) throw IwaraApiException('未检测到登录令牌');
    if (!isAccessToken) {
      try {
        return (value, await _api.refreshAccessToken(value));
      } on CloudflareChallengeException {
        rethrow;
      } on IwaraApiException {
        /* Validate as a possible access token below. */
      }
    }
    return ('', value);
  });

  IwaraUser _mergeUserWithProfile(IwaraUser base, UserProfile? profile) {
    if (profile == null) return base;
    final pUser = profile.user;
    return base.copyWith(
      name: base.name.trim().isNotEmpty ? base.name : pUser.name,
      username: base.username.trim().isNotEmpty
          ? base.username
          : pUser.username,
      avatar: base.avatar ?? pUser.avatar,
      role: base.role.isNotEmpty ? base.role : pUser.role,
      premium: base.premium || pUser.premium,
      createdAt: base.createdAt ?? pUser.createdAt ?? profile.createdAt,
      seenAt: base.seenAt ?? pUser.seenAt ?? profile.seenAt,
    );
  }

  Future<UserProfile?> _loadProfileQuietly(
    IwaraUser user, {
    String? accessTokenOverride,
  }) async {
    final handle = user.username.trim();
    if (handle.isEmpty) return null;
    try {
      return await _api.fetchUserProfile(
        handle,
        accessTokenOverride: accessTokenOverride,
        site: _settings.site,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> _login(Future<(String, String)> Function() exchange) async {
    if (_busy) return false;
    _busy = true;
    _error = null;
    final generation = ++_generation;
    _notify();
    try {
      final (refresh, access) = await exchange();
      final fetchedUser = await _api.fetchCurrentUser(
        accessTokenOverride: access,
      );
      if (generation != _generation) return false;
      final profile = await _loadProfileQuietly(
        fetchedUser,
        accessTokenOverride: access,
      );
      if (generation != _generation) return false;
      final user = _mergeUserWithProfile(fetchedUser, profile);
      await Future.wait([
        _settings.setAuthRefreshToken(refresh),
        _settings.setAuthAccessToken(access),
        _settings.setAuthUserJson(jsonEncode(user.toJson())),
        if (profile != null)
          _settings.setAuthProfileJson(
            jsonEncode(profile.copyWith(user: user).toJson()),
          ),
      ]);
      if (generation != _generation) return false;
      _user = user;
      _profile = profile?.copyWith(user: user);
      _notify();
      await syncCloudFollowing();
      return isLoggedIn;
    } on CloudflareChallengeException catch (e) {
      _error = e.message;
    } on IwaraApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = '登录失败，请检查网络后重试';
    } finally {
      _busy = false;
      _notify();
    }
    return false;
  }

  Future<int> syncCloudFollowing() async {
    final user = _user;
    if (user == null || _syncing || _library == null) return 0;
    final generation = _generation;
    final site = _settings.site;
    _syncing = true;
    _error = null;
    _notify();
    final authors = <String, IwaraUser>{};
    try {
      for (var page = 0; page < 5; page++) {
        final result = await _api.fetchFollowing(
          user.id,
          page: page,
          site: site,
        );
        if (generation != _generation) return 0;
        for (final author in result.results) {
          authors[author.id] = author;
        }
        if (!result.hasMore || result.results.isEmpty) break;
      }
      await _library.mergeFollowedAuthors(authors.values.toList(), site);
      return authors.length;
    } on CloudflareChallengeException catch (e) {
      _error = e.message;
    } on IwaraApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = '同步关注失败，请稍后重试';
    } finally {
      _syncing = false;
      _notify();
    }
    return 0;
  }

  Future<void> refreshProfile() async {
    if (_busy) return;
    final generation = _generation;
    _busy = true;
    _error = null;
    _notify();
    try {
      final fetchedUser = await _api.fetchCurrentUser();
      if (generation != _generation) return;
      final profile = await _loadProfileQuietly(fetchedUser);
      if (generation != _generation) return;
      final user = _mergeUserWithProfile(fetchedUser, profile);
      _user = user;
      _profile = profile?.copyWith(user: user);
      await Future.wait([
        _settings.setAuthUserJson(jsonEncode(user.toJson())),
        if (_profile != null)
          _settings.setAuthProfileJson(jsonEncode(_profile!.toJson())),
      ]);
    } on CloudflareChallengeException catch (e) {
      _error = e.message;
    } on IwaraApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = '刷新账号失败，请稍后重试';
    } finally {
      _busy = false;
      _notify();
    }
  }

  /// 更新当前登录账号昵称与简介并刷新资料缓存。
  Future<bool> updateAccountProfile({String? name, String? body}) async {
    final current = _user;
    if (current == null || _busy) return false;
    final generation = _generation;
    _busy = true;
    _error = null;
    _notify();
    try {
      final updated = await _api.updateUserProfile(
        userId: current.id,
        name: name,
        body: body,
        site: _settings.site,
      );
      if (generation != _generation) return false;
      final mergedUser = (updated ?? current).copyWith(
        name: name?.trim().isNotEmpty == true ? name!.trim() : null,
      );
      final refreshedProfile = await _loadProfileQuietly(mergedUser);
      if (generation != _generation) return false;
      final finalUser = _mergeUserWithProfile(mergedUser, refreshedProfile);
      final finalProfile = (refreshedProfile ?? _profile)?.copyWith(
        user: finalUser,
        body: body?.trim(),
      );
      _user = finalUser;
      _profile = finalProfile;
      await Future.wait([
        _settings.setAuthUserJson(jsonEncode(finalUser.toJson())),
        if (finalProfile != null)
          _settings.setAuthProfileJson(jsonEncode(finalProfile.toJson())),
      ]);
      return true;
    } on CloudflareChallengeException catch (e) {
      _error = e.message;
      return false;
    } on IwaraApiException catch (e) {
      _error = e.message;
      return false;
    } catch (_) {
      _error = '更新账号资料失败，请稍后重试';
      return false;
    } finally {
      _busy = false;
      _notify();
    }
  }

  Future<void> logout() async {
    _generation++;
    _user = null;
    _profile = null;
    _error = null;
    await _settings.clearAuthData();
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _api.configureAuth();
    super.dispose();
  }
}
