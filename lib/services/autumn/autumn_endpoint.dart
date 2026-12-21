const String autumnApiBase = String.fromEnvironment(
  'AUTUMN_API_BASE',
  defaultValue: 'https://autumn-g2-proxy.roadview.workers.dev',
);

String autumnApiUrl(String path) {
  final base = autumnApiBase.endsWith('/')
      ? autumnApiBase.substring(0, autumnApiBase.length - 1)
      : autumnApiBase;
  return '$base$path';
}
