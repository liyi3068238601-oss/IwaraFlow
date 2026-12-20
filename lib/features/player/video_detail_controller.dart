import 'package:flutter/foundation.dart';
import 'package:iwara_flow/core/constants/iwara_constants.dart';
import 'package:iwara_flow/core/network/exceptions.dart';
import 'package:iwara_flow/core/network/iwara_api_client.dart';
import 'package:iwara_flow/data/models/video.dart';
import 'package:iwara_flow/data/models/video_source.dart';

class VideoDetailController extends ChangeNotifier {
  VideoDetailController({
    required VideoItem initialVideo,
    required this.site,
    required IwaraApiClient apiClient,
  })  : _video = initialVideo,
        _apiClient = apiClient;

  final IwaraSite site;
  final IwaraApiClient _apiClient;

  VideoItem _video;
  List<VideoSource> _sources = const <VideoSource>[];
  List<VideoItem> _relatedVideos = const <VideoItem>[];
  Map<String, String> _mediaHeaders = const <String, String>{};
  bool _isLoading = true;
  String? _errorMessage;
  bool _isCloudflareError = false;

  VideoItem get video => _video;
  List<VideoSource> get sources => _sources;
  List<VideoItem> get relatedVideos => _relatedVideos;
  Map<String, String> get mediaHeaders => _mediaHeaders;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isCloudflareError => _isCloudflareError;

  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    _isCloudflareError = false;
    notifyListeners();

    try {
      final detail = await _apiClient.fetchVideoDetail(_video.id, site: site);
      _video = detail;
      _mediaHeaders = await _apiClient.buildMediaHeaders(site: site);

      if (!detail.isExternalVideo &&
          detail.fileUrl != null &&
          detail.fileUrl!.isNotEmpty) {
        _sources = await _apiClient.fetchVideoSources(
          detail.fileUrl!,
          site: site,
        );
      } else {
        _sources = const <VideoSource>[];
      }

      try {
        final related = await _apiClient.fetchRelatedVideos(
          _video.id,
          limit: 10,
          site: site,
        );
        _relatedVideos = related.results;
      } catch (_) {}
    } on CloudflareChallengeException catch (e) {
      _isCloudflareError = true;
      _errorMessage = e.message;
    } on IwaraApiException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<List<VideoSource>> refreshSources() async {
    final detail = await _apiClient.fetchVideoDetail(_video.id, site: site);
    _video = detail;
    if (detail.fileUrl == null || detail.fileUrl!.isEmpty) {
      return const <VideoSource>[];
    }
    final refreshed = await _apiClient.fetchVideoSources(
      detail.fileUrl!,
      site: site,
    );
    _sources = refreshed;
    notifyListeners();
    return refreshed;
  }
}
