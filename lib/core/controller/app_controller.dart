import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:app_badge_plus/app_badge_plus.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart' as im;
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:openim/core/im_callback.dart';
import 'package:openim_common/openim_common.dart';
import 'package:sound_mode/sound_mode.dart';
import 'package:sound_mode/utils/ringer_mode_statuses.dart';
import 'package:vibration/vibration.dart';

import '../../utils/upgrade_manager.dart';
import '../../routes/app_navigator.dart';
import '../../pages/chat/chat_logic.dart';
import 'im_controller.dart';

class AppController extends GetxController with UpgradeManger {
  var isRunningBackground = false;

  final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  final initializationSettingsAndroid = const AndroidInitializationSettings('@mipmap/ic_launcher');

  final DarwinInitializationSettings initializationSettingsDarwin = const DarwinInitializationSettings(
    requestAlertPermission: false,
    requestBadgePermission: false,
    requestSoundPermission: false,
  );

  RTCBridge? get rtcBridge => PackageBridge.rtcBridge;

  bool get shouldMuted =>
      rtcBridge?.hasConnection == true ||
      Get.find<IMController>().imSdkStatusSubject.values.last.status != IMSdkStatus.syncEnded;

  final _ring = 'assets/audio/message_ring.wav';
  final _audioPlayer = AudioPlayer();
  final configuration = const AudioSessionConfiguration(
    avAudioSessionCategory: AVAudioSessionCategory.ambient,
    avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.mixWithOthers,
    androidAudioFocusGainType: AndroidAudioFocusGainType.gainTransientMayDuck,
    androidAudioAttributes: AndroidAudioAttributes(
      contentType: AndroidAudioContentType.sonification,
      usage: AndroidAudioUsage.notification,
    ),
  );
  late AudioSession session;

  late BaseDeviceInfo deviceInfo;

  final clientConfigMap = <String, dynamic>{}.obs;

  Future<void> runningBackground(bool run) async {
    Logger.print('-----App running background : $run-------------');

    if (isRunningBackground && !run) {}
    isRunningBackground = run;
    if (!run) {
      _cancelAllNotifications();
    }
  }

  @override
  void onInit() async {
    _initPlayer();
    final initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
    );
    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (notificationResponse) =>
          _onNotificationTap(notificationResponse.payload),
    );

    // 通知点击把 App 冷启动起来时，拿不到上面的回调，只能从这里补
    final launchDetails = await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      _onNotificationTap(launchDetails?.notificationResponse?.payload);
    }

    autoCheckVersionUpgrade();
    _initPushNavigation();
    super.onInit();
  }

  /// 极光通知点击：解析出 conversationID 后直接进对应聊天页
  void _initPushNavigation() {
    PushController.onOpenConversation = _openConversationFromPush;
  }

  /// 本地通知（App 存活但退到后台时自己弹的那条）点击后跳会话
  void _onNotificationTap(String? payload) {
    if (payload == null || payload.isEmpty) return;
    Logger.print('[LocalPush] tap notification, conversationID=$payload');
    final handler = PushController.onOpenConversation;
    if (handler != null) {
      handler(payload);
    } else {
      PushController.pendingConversationID = payload;
    }
  }

  Future<void> _openConversationFromPush(String conversationID) async {
    try {
      final isGroup = conversationID.startsWith('sg_');
      final isSingle = conversationID.startsWith('si_');
      if (!isGroup && !isSingle) return;

      // 还在启动页/登录页时先存着，等首页 ready 后再跳，否则导航栈还没建好
      final route = Get.currentRoute;
      if (route.isEmpty || route == '/splash' || route == '/login') {
        PushController.pendingConversationID = conversationID;
        return;
      }

      // 已经停在这个会话的聊天页，就不重复开一层
      if (Get.isRegistered<ChatLogic>(tag: GetTags.chat)) {
        final chatLogic = Get.find<ChatLogic>(tag: GetTags.chat);
        if (chatLogic.conversationInfo.conversationID == conversationID) {
          return;
        }
      }

      // 优先用本地会话列表里的对象：它带 showName/faceURL，
      // getOneConversation 在会话信息未同步时会返回空的 showName，导致聊天页标题空白
      ConversationInfo? info;
      try {
        final conversations = await OpenIM.iMManager.conversationManager.getAllConversationList();
        for (final item in conversations) {
          if (item.conversationID == conversationID) {
            info = item;
            break;
          }
        }
      } catch (e, s) {
        Logger.print('[JPush] get conversation list failed: $e $s');
      }

      info ??= await OpenIM.iMManager.conversationManager.getOneConversation(
        sourceID: conversationID.substring(3),
        sessionType: isGroup ? ConversationType.group : ConversationType.single,
      );
      AppNavigator.startChat(conversationInfo: info);
    } catch (e, s) {
      Logger.print('[JPush] open conversation $conversationID failed: $e $s');
    }
  }

  Future<void> showNotification(im.Message message, {bool showNotification = true}) async {
    if (_isGlobalNotDisturb() ||
        message.attachedInfoElem?.notSenderNotificationPush == true ||
        message.contentType == im.MessageType.typing ||
        message.sendID == OpenIM.iMManager.userID ||
        (message.contentType! >= 1000 && message.contentType != 1400)) return;

    var sourceID = message.sessionType == ConversationType.single ? message.sendID : message.groupID;
    ConversationInfo? conversation;
    if (sourceID != null && message.sessionType != null) {
      conversation = await OpenIM.iMManager.conversationManager.getOneConversation(
        sourceID: sourceID,
        sessionType: message.sessionType!,
      );
      if (conversation.recvMsgOpt != 0) return;
    }

    if (showNotification) {
      promptSoundOrNotification(message, conversation);
    }
  }

  Future<void> promptSoundOrNotification(im.Message message, ConversationInfo? conversation) async {
    if (Get.find<IMController>().imSdkStatusSubject.values.lastOrNull?.status != IMSdkStatus.syncEnded) {
      return;
    }
    if (!isRunningBackground) {
      _playMessageSound();
    } else if (Platform.isAndroid) {
      await _showMessageNotification(message, conversation);
    }
  }

  /// 后台收到新消息时弹本地通知：标题用会话名，内容用消息摘要
  Future<void> _showMessageNotification(im.Message message, ConversationInfo? conversation) async {
    final title = IMUtils.emptyStrToNull(conversation?.showName) ??
        IMUtils.emptyStrToNull(message.senderNickname) ??
        '新消息';

    var body = IMUtils.parseMsg(message);
    if (message.sessionType == ConversationType.group) {
      final sender = IMUtils.emptyStrToNull(message.senderNickname);
      if (sender != null) body = '$sender: $body';
    }

    const androidDetails = AndroidNotificationDetails(
      'chat',
      '聊天消息',
      channelDescription: '收到新聊天消息时的提醒',
      importance: Importance.max,
      priority: Priority.high,
      ticker: '新消息',
    );

    await flutterLocalNotificationsPlugin.show(
      message.seq ?? 0,
      title,
      body,
      const NotificationDetails(android: androidDetails),
      payload: _conversationIDOf(message, conversation),
    );
  }

  String? _conversationIDOf(im.Message message, ConversationInfo? conversation) {
    if (conversation != null && conversation.conversationID.isNotEmpty) {
      return conversation.conversationID;
    }
    if (message.sessionType == ConversationType.single && message.sendID != null) {
      return 'si_${message.sendID}';
    }
    if (message.sessionType == ConversationType.group && message.groupID != null) {
      return 'sg_${message.groupID}';
    }
    return null;
  }

  Future<void> _cancelAllNotifications() async {
    await flutterLocalNotificationsPlugin.cancelAll();
  }
  void showBadge(count) {
    OpenIM.iMManager.messageManager.setAppBadge(count);

    if (count == 0) {
      removeBadge();
    } else {
      AppBadgePlus.isSupported().then((value) {
        if (value) {
          AppBadgePlus.updateBadge(count);
        }
      });
    }
  }

  void removeBadge() {
    AppBadgePlus.isSupported().then((value) {
      if (value) {
        AppBadgePlus.updateBadge(0);
      }
    });
  }

  @override
  void onClose() {
    closeSubject();
    _audioPlayer.dispose();
    super.onClose();
  }

  Locale? getLocale() {
    var local = Get.locale;
    var index = DataSp.getLanguage() ?? 0;
    switch (index) {
      case 1:
        local = const Locale('zh', 'CN');
        break;
      case 2:
        local = const Locale('en', 'US');
        break;
    }
    return local;
  }

  @override
  void onReady() {
    queryClientConfig();
    _getDeviceInfo();
    _cancelAllNotifications();
    super.onReady();
  }

  bool _isGlobalNotDisturb() {
    bool isRegistered = Get.isRegistered<IMController>();
    if (isRegistered) {
      var logic = Get.find<IMController>();
      return logic.userInfo.value.globalRecvMsgOpt == 2;
    }
    return false;
  }

  void _initPlayer() async {
    session = await AudioSession.instance;
    await session.configure(configuration);

    _audioPlayer.setAsset(_ring, package: 'openim_common');
    _audioPlayer.playerStateStream.listen((state) {
      switch (state.processingState) {
        case ProcessingState.idle:
        case ProcessingState.loading:
        case ProcessingState.buffering:
        case ProcessingState.ready:
          break;
        case ProcessingState.completed:
          _stopMessageSound();

          break;
      }
    });
  }

  void _playMessageSound() async {
    if (shouldMuted) {
      return;
    }
    bool isRegistered = Get.isRegistered<IMController>();
    bool isAllowVibration = true;
    bool isAllowBeep = true;
    if (isRegistered) {
      var logic = Get.find<IMController>();
      isAllowVibration = logic.userInfo.value.allowVibration == 1;
      isAllowBeep = logic.userInfo.value.allowBeep == 1;
    }

    RingerModeStatus ringerStatus = await SoundMode.ringerModeStatus;

    Logger.print('System ringer status: $ringerStatus, user is allow beep: $isAllowBeep',
        fileName: 'app_controller.dart');

    if (!_audioPlayer.playerState.playing &&
        isAllowBeep &&
        (ringerStatus == RingerModeStatus.normal || ringerStatus == RingerModeStatus.unknown)) {
      await session.setActive(true);
      _audioPlayer.setAsset(_ring, package: 'openim_common');
      _audioPlayer.setLoopMode(LoopMode.off);
      _audioPlayer.setVolume(1.0);
      _audioPlayer.play();
    }

    if (isAllowVibration &&
        (ringerStatus == RingerModeStatus.normal ||
            ringerStatus == RingerModeStatus.vibrate ||
            ringerStatus == RingerModeStatus.unknown)) {
      if (await Vibration.hasVibrator() == true) {
        Vibration.vibrate();
      }
    }
  }

  void _stopMessageSound() async {
    if (_audioPlayer.playerState.playing) {
      _audioPlayer.stop();
    }
    await session.setActive(false);
  }

  void _getDeviceInfo() async {
    final deviceInfoPlugin = DeviceInfoPlugin();
    deviceInfo = await deviceInfoPlugin.deviceInfo;
  }

  Future queryClientConfig() async {
    final map = await Apis.getClientConfig();
    clientConfigMap.assignAll(map);

    return clientConfigMap;
  }
}
