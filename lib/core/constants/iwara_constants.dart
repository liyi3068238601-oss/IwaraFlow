/// Iwara 站点、排序、分级与协议常量定义。
enum IwaraSite {
  main,
  ai,
}

extension IwaraSiteX on IwaraSite {
  String get host {
    switch (this) {
      case IwaraSite.main:
        return 'www.iwara.tv';
      case IwaraSite.ai:
        return 'www.iwara.ai';
    }
  }

  String get baseUrl {
    switch (this) {
      case IwaraSite.main:
        return 'https://www.iwara.tv';
      case IwaraSite.ai:
        return 'https://www.iwara.ai';
    }
  }

  String get label {
    switch (this) {
      case IwaraSite.main:
        return '主站';
      case IwaraSite.ai:
        return 'AI 站';
    }
  }

  String get storageKey => name;

  Map<String, String> get requestHeaders => <String, String>{
        'x-site': host,
        'Referer': baseUrl,
        'Origin': baseUrl,
      };
}

enum VideoSort {
  trending,
  date,
  likes,
  views,
  popularity,
}

extension VideoSortX on VideoSort {
  String get apiValue => name;

  String get label {
    switch (this) {
      case VideoSort.trending:
        return '热门';
      case VideoSort.date:
        return '最新';
      case VideoSort.likes:
        return '高赞';
      case VideoSort.views:
        return '播放量';
      case VideoSort.popularity:
        return '人气';
    }
  }
}

enum SearchSort {
  relevance,
  date,
  likes,
  views,
}

extension SearchSortX on SearchSort {
  String get apiValue => name;

  String get label {
    switch (this) {
      case SearchSort.relevance:
        return '相关度';
      case SearchSort.date:
        return '最新';
      case SearchSort.likes:
        return '高赞';
      case SearchSort.views:
        return '播放量';
    }
  }
}

enum ContentRating {
  all,
  general,
  ecchi,
}

extension ContentRatingX on ContentRating {
  String? get apiValue {
    switch (this) {
      case ContentRating.all:
        return null;
      case ContentRating.general:
        return 'general';
      case ContentRating.ecchi:
        return 'ecchi';
    }
  }

  String get label {
    switch (this) {
      case ContentRating.all:
        return '全部';
      case ContentRating.general:
        return '全年龄';
      case ContentRating.ecchi:
        return 'R18';
    }
  }
}

class IwaraConstants {
  const IwaraConstants._();

  static const String defaultApiBaseUrl = 'https://apiq.iwara.tv';
  static const String imageBaseUrl = 'https://i.iwara.tv';
  static const String fileBaseUrl = 'https://files.iwara.tv';

  /// 从新版官网前端提取的 `X-Version` 盐值，可在设置中手动覆盖。
  static const String defaultXVersionSalt = 'mSvL05GfEmeEmsEYfGCnVpEjYgTJraJN';

  /// 社区 MIT 开源标签词典 CDN（支持联网同步 3000+ 多语言标签）。
  static const String communityTagDictCdnUrl =
      'https://cdn.jsdelivr.net/gh/FoxSensei001/LoveIwara@master/tool/data/iwara_tags/iwara_tags.min.json';

  static const String bundledTagDictAsset = 'assets/data/tags_zh_en.json';

  static const List<String> qualityPriority = <String>[
    'Source',
    '720',
    '540',
    '360',
    'preview',
  ];

  static const String defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';
}
