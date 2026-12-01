import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_api_availability/google_api_availability.dart';
import 'package:jpush_flutter/jpush_flutter.dart';
import 'package:jpush_flutter/jpush_interface.dart';
import 'package:openim_common/openim_common.dart';
import 'package:permission_handler/permission_handler.dart';

import 'firebase_options.dart';

enum PushType { FCM, JPUSH, none }

const appID = 'your-app-id';
const appKey = 'your-app-key';
const appSecret = 'your-app-secret';

/// 离线推送总入口。
///
/// 现在走极光（JPush）：服务端 openim-push 里 `enable: jpush`，
/// 推送时的 audience 用的是 `alias`，值就是 OpenIM 的 userID，
/// 所以客户端登录成功后必须 `setAlias(userID)`，否则服务端推不到这台设备。
class PushController extends GetxService {
  PushType pushType = PushType.JPUSH;

  /// 点击通知后要打开的会话。导航能力在 app 层（lib），
  /// 这里只抛回调，避免 openim_common 反向依赖主工程。
  static void Function(String conversationID)? onOpenConversation;

  /// 冷启动时首页还没建好，先把会话 ID 存下来，等首页 ready 再消费
  static String? pendingConversationID;

  static PushController get instance =>
      Get.isRegistered<PushController>() ? Get.find<PushController>() : Get.put(PushController());

  @override
  void onInit() {
    // 尽早初始化：App 被通知唤起时，插件会把「点击通知」事件缓存到 Dart 就绪后再分发，
    // 只有在启动阶段注册好回调才不会漏掉这次点击。
    if (pushType == PushType.JPUSH) {
      JPushPushController.instance.init();
    }
    super.onInit();
  }

  /// 登录成功后绑定 alias（极光侧的用户标识），同时兼容 FCM 的 token 上报。
  static Future<void> login(String alias, {void Function(String token)? onTokenRefresh}) async {
    switch (instance.pushType) {
      case PushType.JPUSH:
        await JPushPushController.instance.setAlias(alias);
        break;
      case PushType.FCM:
        final controller = FCMPushController();
        await controller._initialize();
        if (onTokenRefresh != null) {
          final token = await controller._getToken();
          onTokenRefresh(token);
          controller._listenToTokenRefresh(onTokenRefresh);
        }
        break;
      case PushType.none:
        break;
    }
  }

  static Future<void> logout() async {
    switch (instance.pushType) {
      case PushType.JPUSH:
        await JPushPushController.instance.deleteAlias();
        break;
      case PushType.FCM:
        await FCMPushController()._deleteToken();
        break;
      case PushType.none:
        break;
    }
  }

  /// 首页 ready 后调用一次：把冷启动时暂存的通知点击补跳掉。
  static void consumePendingConversation() {
    final conversationID = pendingConversationID;
    if (conversationID == null || conversationID.isEmpty) return;
    pendingConversationID = null;
    onOpenConversation?.call(conversationID);
  }
}

/// 极光推送实现。
///
/// 事件里的 extras 由 OpenIM 服务端透传，内容是发送方 `OfflinePushInfo.ex`，
/// 我们发送消息时写入了 `{"conversationID": "si_xxx"}`，点通知才能定位到会话。
class JPushPushController {
  JPushPushController._();

  static final JPushPushController instance = JPushPushController._();

  final JPushFlutterInterface _jpush = JPush.newJPush();

  /// 原生侧通道：极光不开「自动打开 App」时，由我们自己把界面带到前台
  static const _channel = MethodChannel('com.openim.app/push');

  bool _initialized = false;
  String? _alias;
  String? _pendingAlias;

  String? get alias => _alias;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    _jpush.setup(
      appKey: Config.jpushAppKey,
      channel: 'developer-default',
      production: false,
      debug: kDebugMode,
    );

    _jpush.addEventHandler(
      onOpenNotification: _onOpenNotification,
      onReceiveNotification: _onReceiveNotification,
      onConnected: _onConnected,
    );

    if (Platform.isIOS) {
      // iOS 只会弹一次授权框，用户拒绝后只能去系统设置里开
      _jpush.applyPushAuthority(const NotificationSettingsIOS(sound: true, alert: true, badge: true));
    }
    if (Platform.isAndroid) {
      // Android 13+ 需要运行时通知权限，不申请的话通知不会展示
      Permission.notification.request().then((status) {
        Logger.print('[JPush] notification permission: $status');
      });
    }

    // 注册是异步的，稍微等一下再取，方便排查设备是否已在极光侧生效
    Future.delayed(const Duration(seconds: 3), () {
      _jpush.getRegistrationID().then((rid) {
        Logger.print('[JPush] registrationID: $rid');
      });
    });
  }

  Future<void> setAlias(String alias) async {
    if (alias.isEmpty) return;
    await init();
    if (_alias == alias) return;
    // 极光刚初始化时可能还没拿到 registrationID，绑定会失败，这里重试几次
    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        final result = await _jpush.setAlias(alias);
        final code = result['code'];
        Logger.print('[JPush] setAlias $alias (attempt $attempt) -> $result');
        if (code == null || code == 0) {
          _alias = alias;
          _pendingAlias = null;
          return;
        }
      } catch (e, s) {
        Logger.print('[JPush] setAlias $alias (attempt $attempt) failed: $e $s');
      }
      await Future.delayed(const Duration(seconds: 2));
    }
    // 设备还没在极光注册成功（比如网络未就绪），等 onConnected 再补一次
    _pendingAlias = alias;
    Logger.print('[JPush] setAlias $alias postponed until connected');
  }

  Future<void> deleteAlias() async {
    await init();
    _pendingAlias = null;
    if (_alias == null) return;
    _alias = null;
    try {
      final result = await _jpush.deleteAlias();
      Logger.print('[JPush] deleteAlias -> $result');
    } catch (e, s) {
      Logger.print('[JPush] deleteAlias failed: $e $s');
    }
  }

  Future<dynamic> _onConnected(Map<String, dynamic> message) async {
    Logger.print('[JPush] connected: $message');
    // 注册成功后再兜一次 alias：初始化阶段绑定常常因为还没注册成功而失败
    final pending = _pendingAlias;
    if (pending != null && _alias != pending) {
      _pendingAlias = null;
      await setAlias(pending);
    }
    return null;
  }

  Future<dynamic> _onReceiveNotification(Map<String, dynamic> message) async {
    Logger.print('[JPush] onReceiveNotification: $message');
    return null;
  }

  Future<dynamic> _onOpenNotification(Map<String, dynamic> message) async {
    Logger.print('[JPush] onOpenNotification: $message');
    // 极光插件 setup 里固定 setNotificationCallBackEnable(true)，点击通知只会回调到这里，
    // 不会自动把 App 拉到前台，所以这里主动 bringToFront。
    await _bringToFront();
    final conversationID = _conversationIDOf(message);
    if (conversationID == null || conversationID.isEmpty) {
      Logger.print('[JPush] notification has no conversationID: ${_extrasOf(message)}');
      return null;
    }
    final handler = PushController.onOpenConversation;
    if (handler != null) {
      handler(conversationID);
    } else {
      // app 层回调还没挂上（极端冷启动顺序），先存起来
      PushController.pendingConversationID = conversationID;
    }
    return null;
  }

  Future<void> _bringToFront() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('bringToFront');
    } catch (e, s) {
      Logger.print('[JPush] bringToFront failed: $e $s');
    }
  }

  Map<String, dynamic> _extrasOf(Map<String, dynamic> message) {
    final extras = message['extras'];
    if (extras is Map) return Map<String, dynamic>.from(extras);
    return const {};
  }

  /// 极光 Android 会把自定义 extras 再包一层 `cn.jpush.android.EXTRA`，
  /// iOS 则可能直接平铺，所以这里把所有可能的位置都翻一遍。
  String? _conversationIDOf(Map<String, dynamic> message) {
    final extras = _extrasOf(message);
    final candidates = <Object?>[
      extras['ex'],
      message['ex'],
    ];

    final inner = extras['cn.jpush.android.EXTRA'] ?? extras['cn.jpush.android.NOTIFICATION_EXTRA'];
    if (inner is Map) {
      candidates.add(inner['ex']);
    } else if (inner is String && inner.isNotEmpty) {
      try {
        final decoded = jsonDecode(inner);
        if (decoded is Map) candidates.add(decoded['ex']);
      } catch (e) {
        Logger.print('[JPush] parse notification extra failed: $e, extra=$inner');
      }
    }

    for (final ex in candidates) {
      final conversationID = _parseEx(ex);
      if (conversationID != null) return conversationID;
    }
    Logger.print('[JPush] no conversationID in extras: $extras');
    return null;
  }

  String? _parseEx(Object? ex) {
    if (ex is Map) {
      final cid = ex['conversationID'] ?? ex['conversationId'];
      return cid is String && cid.isNotEmpty ? cid : null;
    }
    if (ex is String && ex.isNotEmpty) {
      try {
        final data = jsonDecode(ex);
        if (data is Map) {
          final cid = data['conversationID'] ?? data['conversationId'];
          if (cid is String && cid.isNotEmpty) return cid;
        }
      } catch (e) {
        Logger.print('[JPush] parse ex failed: $e, ex=$ex');
      }
    }
    return null;
  }
}

class FCMPushController {
  static final FCMPushController _instance = FCMPushController._internal();
  factory FCMPushController() => _instance;

  FCMPushController._internal();

  Future<void> _initialize() async {
    GooglePlayServicesAvailability? availability = GooglePlayServicesAvailability.success;
    if (Platform.isAndroid) {
      availability = await GoogleApiAvailability.instance.checkGooglePlayServicesAvailability();
    }
    if (availability != GooglePlayServicesAvailability.serviceInvalid) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    } else {
      Logger.print('Google Play Services are not available');
      return;
    }

    await _requestPermission();

    _configureForegroundNotification();

    _configureBackgroundNotification();

    return;
  }

  Future<void> _requestPermission() async {
    NotificationSettings settings = await FirebaseMessaging.instance.requestPermission();
    print('User granted permission: ${settings.authorizationStatus}');
  }

  void _configureForegroundNotification() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      print('Foreground notification received: ${message.notification?.title}');

      if (message.notification != null) {}
    });
  }

  void _configureBackgroundNotification() {
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print('App opened from background: ${message.notification?.title}');
    });

    FirebaseMessaging.instance.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        print('App opened from terminated state: ${message.notification?.title}');
      }
    });
  }

  Future<String> _getToken() async {
    final token = await FirebaseMessaging.instance.getToken();
    Logger.print("FCM Token: $token");

    if (token == null) {
      throw Exception('FCM Token is null');
    }

    return token;
  }

  Future<void> _deleteToken() {
    return FirebaseMessaging.instance.deleteToken();
  }

  void _listenToTokenRefresh(void Function(String token) onTokenRefresh) {
    FirebaseMessaging.instance.onTokenRefresh.listen((String newToken) {
      print("FCM Token refreshed: $newToken");
      onTokenRefresh(newToken);
    });
  }
}
