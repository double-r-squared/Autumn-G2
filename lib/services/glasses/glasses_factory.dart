import 'glasses_service.dart';
import 'glasses_service_stub.dart'
    if (dart.library.js_interop) 'glasses_service_web.dart'
    if (dart.library.io) 'glasses_service_mobile.dart';

GlassesService createGlassesService() => getPlatformGlassesService();
