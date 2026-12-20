/// API 请求与风控拦截异常定义。
class IwaraApiException implements Exception {
  IwaraApiException(this.message, {this.statusCode, this.cause});

  final String message;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() =>
      'IwaraApiException($message${statusCode != null ? ', status=$statusCode' : ''})';
}

/// 当上游返回 Cloudflare 验证页时抛出，交由用户通过可见浏览器页完成验证或配置镜像代理。
class CloudflareChallengeException extends IwaraApiException {
  CloudflareChallengeException(this.uri)
      : super(
          '触发了 Cloudflare 安全检查，请在浏览器中完成验证或切换代理/镜像源。',
          statusCode: 403,
        );

  final Uri uri;
}
