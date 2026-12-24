/// Opt-in live cross-platform username OSINT correlation:
/// - Zero-key public checks: GitHub, GitLab, Reddit, Keybase, Hacker News
/// - Keyed optional check: X / Twitter API v2 (when `x_bearer_token` is stored)
library;

import 'dart:convert';

import 'package:fbi_intel/data/online/api_key_store.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/provider_catalog.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/core/result.dart';

class UsernameOsintService {
  UsernameOsintService({
    OnlineHttpClient? client,
    OnlineModeService? mode,
    ApiKeyStore? keyStore,
  })  : _client = client ?? DefaultOnlineHttpClient(),
        _mode = mode ?? OnlineModeService.instance,
        _keyStore = keyStore ?? ApiKeyStore.instance;

  static final UsernameOsintService instance = UsernameOsintService();

  static const Duration cacheTtl = Duration(hours: 12);
  static final RegExp _handlePattern = RegExp(r'^[A-Za-z0-9._-]{2,40}$');

  final OnlineHttpClient _client;
  final OnlineModeService _mode;
  final ApiKeyStore _keyStore;

  static String normalizeHandle(String raw) {
    final trimmed = raw.trim();
    return trimmed.startsWith('@') ? trimmed.substring(1) : trimmed;
  }

  Future<RepoResult<UsernameOsintReport>> correlate(
    String rawHandle, {
    bool forceRefresh = false,
  }) async {
    final handle = normalizeHandle(rawHandle);
    if (handle.isEmpty) {
      return const RepoFailure('Enter a username or handle first.');
    }
    if (!_handlePattern.hasMatch(handle)) {
      return const RepoFailure(
        'Invalid handle — use 2-40 letters, digits, dot, underscore or hyphen.',
      );
    }
    if (!await _mode.isEnabled()) {
      return const RepoFailure(
        'Online enrichment is disabled — enable it in Settings.',
      );
    }

    final xProvider = providerById('x_api');
    final xToken = xProvider == null ? null : await _keyStore.read(xProvider);
    final hasXToken = xToken != null && xToken.trim().isNotEmpty;
    final cacheKey = 'username:${handle.toLowerCase()}:${hasXToken ? 'x' : 'pub'}';

    if (!forceRefresh) {
      final cached = await _mode.cacheStore.read(cacheKey);
      if (cached != null) {
        try {
          final decoded = jsonDecode(cached.payloadJson);
          if (decoded is Map<String, dynamic>) {
            return RepoSuccess(
              UsernameOsintReport.fromJson(
                decoded,
                sourceOverride: cached.source,
                cachedAt: cached.cachedAt,
              ),
            );
          }
        } catch (_) {
          // Ignore broken cache.
        }
      }
    }

    final checks = await Future.wait<PlatformCheckResult>([
      _checkGitHub(handle),
      _checkGitLab(handle),
      _checkReddit(handle),
      _checkKeybase(handle),
      _checkHackerNews(handle),
      if (hasXToken)
        _checkXApi(handle, xToken.trim())
      else
        Future.value(
          PlatformCheckResult(
            platform: 'Twitter / X',
            handle: '@$handle',
            status: 'skipped',
            detail: 'Add x_bearer_token in Manage API Keys to enable live X API v2 check.',
            source: 'x_api_v2',
          ),
        ),
    ]);

    final now = DateTime.now();
    final report = UsernameOsintReport(
      handle: handle,
      results: checks,
      source: 'public_osint',
      cachedAt: now,
    );

    await _mode.cacheStore.write(
      OnlineCacheEntry(
        cacheKey: cacheKey,
        providerId: 'public_username_osint',
        queryValue: handle,
        payloadJson: jsonEncode(report.toJson()),
        source: 'public_osint',
        cachedAt: now,
        expiresAt: now.add(cacheTtl),
      ),
    );
    return RepoSuccess(report);
  }

  Future<PlatformCheckResult> _checkGitHub(String handle) async {
    try {
      final resp = await _client.get(
        Uri.parse('https://api.github.com/users/${Uri.encodeComponent(handle)}'),
      );
      return parseGitHubResponse(resp.statusCode, resp.body, handle: handle);
    } catch (error) {
      return PlatformCheckResult(
        platform: 'GitHub',
        handle: handle,
        status: 'error',
        detail: 'Request failed: $error',
        source: 'github_api',
      );
    }
  }

  Future<PlatformCheckResult> _checkGitLab(String handle) async {
    try {
      final resp = await _client.get(
        Uri.https('gitlab.com', '/api/v4/users', {'username': handle}),
      );
      return parseGitLabResponse(resp.statusCode, resp.body, handle: handle);
    } catch (error) {
      return PlatformCheckResult(
        platform: 'GitLab',
        handle: handle,
        status: 'error',
        detail: 'Request failed: $error',
        source: 'gitlab_api',
      );
    }
  }

  Future<PlatformCheckResult> _checkReddit(String handle) async {
    try {
      final resp = await _client.get(
        Uri.parse('https://www.reddit.com/user/${Uri.encodeComponent(handle)}/about.json'),
      );
      return parseRedditResponse(resp.statusCode, resp.body, handle: handle);
    } catch (error) {
      return PlatformCheckResult(
        platform: 'Reddit',
        handle: 'u/$handle',
        status: 'error',
        detail: 'Request failed: $error',
        source: 'reddit_api',
      );
    }
  }

  Future<PlatformCheckResult> _checkKeybase(String handle) async {
    try {
      final resp = await _client.get(
        Uri.https('keybase.io', '/_/api/1.0/user/lookup.json', {'usernames': handle}),
      );
      return parseKeybaseResponse(resp.statusCode, resp.body, handle: handle);
    } catch (error) {
      return PlatformCheckResult(
        platform: 'Keybase',
        handle: handle,
        status: 'error',
        detail: 'Request failed: $error',
        source: 'keybase_api',
      );
    }
  }

  Future<PlatformCheckResult> _checkHackerNews(String handle) async {
    try {
      final resp = await _client.get(
        Uri.parse('https://hacker-news.firebaseio.com/v0/user/${Uri.encodeComponent(handle)}.json'),
      );
      return parseHackerNewsResponse(resp.statusCode, resp.body, handle: handle);
    } catch (error) {
      return PlatformCheckResult(
        platform: 'Hacker News',
        handle: handle,
        status: 'error',
        detail: 'Request failed: $error',
        source: 'hn_firebase_api',
      );
    }
  }

  Future<PlatformCheckResult> _checkXApi(String handle, String bearerToken) async {
    try {
      final resp = await _client.get(
        Uri.https('api.x.com', '/2/users/by/username/$handle', {
          'user.fields': 'name,description,public_metrics,verified',
        }),
        headers: {'Authorization': 'Bearer $bearerToken'},
      );
      return parseXApiResponse(resp.statusCode, resp.body, handle: handle);
    } catch (error) {
      return PlatformCheckResult(
        platform: 'Twitter / X',
        handle: '@$handle',
        status: 'error',
        detail: 'X API request failed: $error',
        source: 'x_api_v2',
      );
    }
  }

  static PlatformCheckResult parseGitHubResponse(
    int statusCode,
    String body, {
    required String handle,
  }) {
    if (statusCode == 404) {
      return PlatformCheckResult(
        platform: 'GitHub',
        handle: handle,
        status: 'not_found',
        detail: 'HTTP 404',
        source: 'github_api',
      );
    }
    if (statusCode == 403 || statusCode == 429) {
      return PlatformCheckResult(
        platform: 'GitHub',
        handle: handle,
        status: 'rate_limited',
        detail: 'HTTP $statusCode rate limit',
        source: 'github_api',
      );
    }
    if (statusCode != 200) {
      return PlatformCheckResult(
        platform: 'GitHub',
        handle: handle,
        status: 'error',
        detail: 'HTTP $statusCode',
        source: 'github_api',
      );
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      return PlatformCheckResult(
        platform: 'GitHub',
        handle: handle,
        status: 'error',
        detail: 'Invalid JSON',
        source: 'github_api',
      );
    }
    final repos = (decoded['public_repos'] as num?)?.toInt() ?? 0;
    final followers = (decoded['followers'] as num?)?.toInt() ?? 0;
    return PlatformCheckResult(
      platform: 'GitHub',
      handle: decoded['login']?.toString() ?? handle,
      status: 'confirmed',
      profileUrl: decoded['html_url']?.toString() ?? '',
      displayName: decoded['name']?.toString() ?? '',
      bio: decoded['bio']?.toString() ?? '',
      followers: followers,
      detail: '$repos public repos · $followers followers',
      source: 'github_api',
    );
  }

  static PlatformCheckResult parseGitLabResponse(
    int statusCode,
    String body, {
    required String handle,
  }) {
    if (statusCode == 429) {
      return PlatformCheckResult(
        platform: 'GitLab',
        handle: handle,
        status: 'rate_limited',
        detail: 'HTTP 429',
        source: 'gitlab_api',
      );
    }
    if (statusCode != 200) {
      return PlatformCheckResult(
        platform: 'GitLab',
        handle: handle,
        status: 'error',
        detail: 'HTTP $statusCode',
        source: 'gitlab_api',
      );
    }
    final decoded = jsonDecode(body);
    if (decoded is! List || decoded.isEmpty || decoded.first is! Map<String, dynamic>) {
      return PlatformCheckResult(
        platform: 'GitLab',
        handle: handle,
        status: 'not_found',
        detail: 'No matching username',
        source: 'gitlab_api',
      );
    }
    final user = decoded.first as Map<String, dynamic>;
    return PlatformCheckResult(
      platform: 'GitLab',
      handle: user['username']?.toString() ?? handle,
      status: 'confirmed',
      profileUrl: user['web_url']?.toString() ?? '',
      displayName: user['name']?.toString() ?? '',
      detail: 'State: ${user['state']?.toString() ?? 'active'}',
      source: 'gitlab_api',
    );
  }

  static PlatformCheckResult parseRedditResponse(
    int statusCode,
    String body, {
    required String handle,
  }) {
    if (statusCode == 404) {
      return PlatformCheckResult(
        platform: 'Reddit',
        handle: 'u/$handle',
        status: 'not_found',
        detail: 'HTTP 404',
        source: 'reddit_api',
      );
    }
    if (statusCode == 429 || statusCode == 403) {
      return PlatformCheckResult(
        platform: 'Reddit',
        handle: 'u/$handle',
        status: 'rate_limited',
        detail: 'HTTP $statusCode',
        source: 'reddit_api',
      );
    }
    if (statusCode != 200) {
      return PlatformCheckResult(
        platform: 'Reddit',
        handle: 'u/$handle',
        status: 'error',
        detail: 'HTTP $statusCode',
        source: 'reddit_api',
      );
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      return PlatformCheckResult(
        platform: 'Reddit',
        handle: 'u/$handle',
        status: 'not_found',
        detail: 'Unexpected response',
        source: 'reddit_api',
      );
    }
    final data = decoded['data'];
    if (data is! Map<String, dynamic> || data['is_suspended'] == true) {
      return PlatformCheckResult(
        platform: 'Reddit',
        handle: 'u/$handle',
        status: 'not_found',
        detail: 'Suspended or unavailable',
        source: 'reddit_api',
      );
    }
    final karma = ((data['link_karma'] as num?)?.toInt() ?? 0) +
        ((data['comment_karma'] as num?)?.toInt() ?? 0);
    return PlatformCheckResult(
      platform: 'Reddit',
      handle: 'u/${data['name']?.toString() ?? handle}',
      status: 'confirmed',
      profileUrl: 'https://www.reddit.com/user/$handle',
      detail: '$karma total karma',
      source: 'reddit_api',
    );
  }

  static PlatformCheckResult parseKeybaseResponse(
    int statusCode,
    String body, {
    required String handle,
  }) {
    if (statusCode != 200) {
      return PlatformCheckResult(
        platform: 'Keybase',
        handle: handle,
        status: 'error',
        detail: 'HTTP $statusCode',
        source: 'keybase_api',
      );
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      return PlatformCheckResult(
        platform: 'Keybase',
        handle: handle,
        status: 'not_found',
        detail: 'Unexpected JSON',
        source: 'keybase_api',
      );
    }
    final them = decoded['them'] as List<dynamic>? ?? const [];
    if (them.isEmpty || them.first is! Map<String, dynamic>) {
      return PlatformCheckResult(
        platform: 'Keybase',
        handle: handle,
        status: 'not_found',
        detail: 'No Keybase identity',
        source: 'keybase_api',
      );
    }
    final entry = them.first as Map<String, dynamic>;
    final profile = entry['profile'] as Map<String, dynamic>? ?? const {};
    return PlatformCheckResult(
      platform: 'Keybase',
      handle: handle,
      status: 'confirmed',
      profileUrl: 'https://keybase.io/$handle',
      displayName: profile['full_name']?.toString() ?? '',
      bio: profile['bio']?.toString() ?? '',
      detail: profile['location']?.toString() ?? 'PGP/identity record found',
      source: 'keybase_api',
    );
  }

  static PlatformCheckResult parseHackerNewsResponse(
    int statusCode,
    String body, {
    required String handle,
  }) {
    if (statusCode != 200) {
      return PlatformCheckResult(
        platform: 'Hacker News',
        handle: handle,
        status: 'error',
        detail: 'HTTP $statusCode',
        source: 'hn_firebase_api',
      );
    }
    final trimmed = body.trim();
    if (trimmed.isEmpty || trimmed == 'null') {
      return PlatformCheckResult(
        platform: 'Hacker News',
        handle: handle,
        status: 'not_found',
        detail: 'No HN user',
        source: 'hn_firebase_api',
      );
    }
    final decoded = jsonDecode(trimmed);
    if (decoded is! Map<String, dynamic>) {
      return PlatformCheckResult(
        platform: 'Hacker News',
        handle: handle,
        status: 'not_found',
        detail: 'No HN user',
        source: 'hn_firebase_api',
      );
    }
    final karma = (decoded['karma'] as num?)?.toInt() ?? 0;
    return PlatformCheckResult(
      platform: 'Hacker News',
      handle: decoded['id']?.toString() ?? handle,
      status: 'confirmed',
      profileUrl: 'https://news.ycombinator.com/user?id=$handle',
      detail: '$karma karma',
      source: 'hn_firebase_api',
    );
  }

  static PlatformCheckResult parseXApiResponse(
    int statusCode,
    String body, {
    required String handle,
  }) {
    if (statusCode == 401 || statusCode == 403) {
      return PlatformCheckResult(
        platform: 'Twitter / X',
        handle: '@$handle',
        status: 'error',
        detail: 'Bearer token rejected (HTTP $statusCode)',
        source: 'x_api_v2',
      );
    }
    if (statusCode == 429) {
      return PlatformCheckResult(
        platform: 'Twitter / X',
        handle: '@$handle',
        status: 'rate_limited',
        detail: 'HTTP 429 rate limit',
        source: 'x_api_v2',
      );
    }
    if (statusCode != 200) {
      return PlatformCheckResult(
        platform: 'Twitter / X',
        handle: '@$handle',
        status: 'error',
        detail: 'HTTP $statusCode',
        source: 'x_api_v2',
      );
    }
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      return PlatformCheckResult(
        platform: 'Twitter / X',
        handle: '@$handle',
        status: 'error',
        detail: 'Invalid X response',
        source: 'x_api_v2',
      );
    }
    final data = decoded['data'];
    if (data is! Map<String, dynamic>) {
      return PlatformCheckResult(
        platform: 'Twitter / X',
        handle: '@$handle',
        status: 'not_found',
        detail: 'Account not found',
        source: 'x_api_v2',
      );
    }
    final metrics = data['public_metrics'] as Map<String, dynamic>? ?? const {};
    final followers = (metrics['followers_count'] as num?)?.toInt() ?? 0;
    final username = data['username']?.toString() ?? handle;
    return PlatformCheckResult(
      platform: 'Twitter / X',
      handle: '@$username',
      status: 'confirmed',
      profileUrl: 'https://x.com/$username',
      displayName: data['name']?.toString() ?? '',
      bio: data['description']?.toString() ?? '',
      followers: followers,
      detail: '$followers followers',
      source: 'x_api_v2',
    );
  }
}
