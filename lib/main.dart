import 'dart:convert';
import 'package:fluid_glass/fluid_glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ghclient/common/utils/app_log.dart';
import 'package:ghclient/core/providers.dart';
import 'package:ghclient/services/storage_service.dart';
import 'router/app_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

Future<Box<dynamic>> openEncryptedAuthBox({
  FlutterSecureStorage secureStorage = const FlutterSecureStorage(),
}) async {
  Uint8List encryptionKey;
  try {
    final keyString = await secureStorage.read(key: 'hive_encryption_key');
    if (keyString == null) {
      encryptionKey = Uint8List.fromList(Hive.generateSecureKey());
      await secureStorage.write(
        key: 'hive_encryption_key',
        value: base64UrlEncode(encryptionKey),
      );
    } else {
      encryptionKey = base64Url.decode(keyString);
      if (encryptionKey.length != 32) {
        throw const FormatException('Invalid Hive encryption key length');
      }
    }
  } catch (e, s) {
    AppLog.e('读取 Hive 加密密钥失败，重置安全存储并重建', e, s);
    await secureStorage.deleteAll();
    await Hive.deleteBoxFromDisk('authBox');
    encryptionKey = Uint8List.fromList(Hive.generateSecureKey());
    await secureStorage.write(
      key: 'hive_encryption_key',
      value: base64UrlEncode(encryptionKey),
    );
  }

  return Hive.openBox('authBox', encryptionCipher: HiveAesCipher(encryptionKey));
}

void main() async {
  // 确保Flutter应用在运行前已经初始化
  WidgetsFlutterBinding.ensureInitialized();

  await FluidGlass.ensureInitialized();

  // 初始化 Hive
  await Hive.initFlutter();

  // 初始化安全存储和加密
  await openEncryptedAuthBox();

  // 初始化 StorageService
  final storageService = StorageService();
  await storageService.init();

  // 设置系统 UI 样式
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(profileProvider.notifier).init();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      Hive.close(); // 关闭 Hive Box
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeData = ref.watch(themeProvider);
    final router = ref.watch(routerProvider);

    // 根据当前主题的亮度决定状态栏图标的颜色
    final Brightness statusBarIconBrightness =
        themeData.brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarIconBrightness: statusBarIconBrightness,
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        title: 'GhClient',
        routerConfig: router,
        theme: themeData,
      ),
    );
  }
}
