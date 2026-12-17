import 'glasses_service.dart';

class MobileEnterpriseGlassesService implements GlassesService {
  @override
  bool get requiresManualPairing => true;

  @override
  Stream<GlassesConnectionState> get connectionState =>
      throw UnimplementedError('Enterprise mobile phase not yet enabled.');

  @override
  Stream<GlassesInputEvent> get inputEvents =>
      throw UnimplementedError('Enterprise mobile phase not yet enabled.');

  @override
  Future<void> initialize() =>
      throw UnimplementedError('Enterprise mobile phase not yet enabled.');

  @override
  Future<void> createStartupPage({
    required int containerId,
    required String containerName,
    required String content,
  }) =>
      throw UnimplementedError('Enterprise mobile phase not yet enabled.');

  @override
  Future<void> updateText({
    required int containerId,
    required String containerName,
    required String content,
  }) =>
      throw UnimplementedError('Enterprise mobile phase not yet enabled.');

  @override
  Future<void> shutdownPage() =>
      throw UnimplementedError('Enterprise mobile phase not yet enabled.');

  @override
  Future<void> dispose() async {}
}

GlassesService getPlatformGlassesService() => MobileEnterpriseGlassesService();
