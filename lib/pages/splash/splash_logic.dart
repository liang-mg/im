import 'dart:async';

import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:get/get.dart';
import 'package:openim/pages/conversation/conversation_logic.dart';
import 'package:openim_common/openim_common.dart';

import '../../core/controller/im_controller.dart';
import '../../routes/app_navigator.dart';

class SplashLogic extends GetxController {
  final imLogic = Get.find<IMController>();
  final pushLogic = Get.find<PushController>();

  String? get userID => DataSp.userID;

  String? get token => DataSp.imToken;

  late StreamSubscription initializedSub;

  /// 网络原因失败后的重试定时器
  Timer? _retryTimer;

  /// 正在登录中，避免定时重试和首次登录并发
  bool _logging = false;

  /// 网络原因的重试次数，超过后仍失败则回到登录页（但不清 token）
  int _retryCount = 0;

  static const _maxRetry = 40; // 约 2 分钟（每次间隔 3 秒）

  @override
  void onInit() {
    initializedSub = imLogic.initializedSubject.listen((value) {
      if (null != userID && null != token) {
        _login();
      } else {
        AppNavigator.startLogin();
      }
    });
    super.onInit();
  }

  _login() async {
    if (_logging) return;
    if (null == userID || null == token) {
      AppNavigator.startLogin();
      return;
    }
    _logging = true;
    try {
      Logger.print('---------login---------- userID: $userID, token: $token');
      await imLogic.login(userID!, token!);
      Logger.print('---------im login success-------');
      _retryCount = 0;
      _retryTimer?.cancel();
      PushController.login(
        userID!,
        onTokenRefresh: (token) {
          OpenIM.iMManager.updateFcmToken(
              fcmToken: token, expireTime: DateTime.now().add(Duration(days: 90)).millisecondsSinceEpoch);
        },
      );
      Logger.print('---------push login success----');
      // 会话首屏读的是本地库，正常不会失败；失败也不该把用户挡在启动页
      List<ConversationInfo> result = [];
      try {
        result = await ConversationLogic.getConversationFirstPage();
      } catch (e) {
        Logger.print('load conversation first page failed: $e');
      }

      AppNavigator.startSplashToMain(isAutoLogin: true, conversations: result);
    } catch (e, s) {
      // 断网 / 服务端不可达：保留登录态，等网络恢复后自动重试，
      // 不能清 token，否则用户没网时被踢到登录页、连密码都输不进去。
      if (IMController.isNetworkError(e)) {
        Logger.print('im login failed by network, retry later: $e');
        _scheduleRetry();
        return;
      }

      IMViews.showToast('$e $s');
      await DataSp.removeLoginCertificate();
      AppNavigator.startLogin();
    } finally {
      _logging = false;
    }
  }

  void _scheduleRetry() {
    _retryTimer?.cancel();
    if (_retryCount == 0) {
      IMViews.showToast(StrRes.networkError);
    }
    if (_retryCount >= _maxRetry) {
      // 长时间连不上：回到登录页，但保留 token，网络恢复后重开 App 仍可自动登录
      Logger.print('im login retry exceeded, back to login page');
      AppNavigator.startLogin();
      return;
    }
    _retryCount++;
    _retryTimer = Timer(const Duration(seconds: 3), () {
      if (isClosed) return;
      _login();
    });
  }

  @override
  void onClose() {
    initializedSub.cancel();
    _retryTimer?.cancel();
    super.onClose();
  }
}
