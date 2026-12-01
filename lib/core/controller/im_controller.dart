import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_openim_sdk/flutter_openim_sdk.dart';
import 'package:get/get.dart';
import 'package:openim_common/openim_common.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:openim_live/openim_live.dart';
import 'package:rxdart/rxdart.dart' show PublishSubject;

import '../im_callback.dart';

class IMController extends GetxController with IMCallback, OpenIMLive {
  late Rx<UserFullInfo> userInfo;
  late String atAllTag;

  @override
  void onClose() {
    super.close();
    onCloseLive();
    super.onClose();
  }

  @override
  void onInit() async {
    super.onInit();
    onInitLive();
    WidgetsBinding.instance.addPostFrameCallback((_) => initOpenIM());
  }

  void initOpenIM() async {
    final initialized = await OpenIM.iMManager.initSDK(
      platformID: IMUtils.getPlatform(),
      apiAddr: Config.imApiUrl,
      wsAddr: Config.imWsUrl,
      dataDir: Config.cachePath,
      logLevel: Config.logLevel,
      logFilePath: Config.cachePath,
      listener: OnConnectListener(
        onConnecting: () {
          imSdkStatus(IMSdkStatus.connecting);
        },
        onConnectFailed: (code, error) {
          imSdkStatus(IMSdkStatus.connectionFailed);
        },
        onConnectSuccess: () {
          imSdkStatus(IMSdkStatus.connectionSucceeded);
          // 网络恢复后自动补发离线期间失败的消息
          flushPendingMessages();
        },
        onKickedOffline: kickedOffline,
        onUserTokenExpired: kickedOffline,
        onUserTokenInvalid: userTokenInvalid,
      ),
    );

    OpenIM.iMManager
      ..setUploadLogsListener(OnUploadLogsListener(onUploadProgress: uploadLogsProgress))
      ..userManager.setUserListener(OnUserListener(
          onSelfInfoUpdated: (u) {
            selfInfoUpdated(u);

            userInfo.update((val) {
              val?.nickname = u.nickname;
              val?.faceURL = u.faceURL;

              val?.remark = u.remark;
              val?.ex = u.ex;
              val?.globalRecvMsgOpt = u.globalRecvMsgOpt;
            });
          },
          onUserStatusChanged: userStausChanged))
      ..messageManager.setAdvancedMsgListener(OnAdvancedMsgListener(
        onRecvC2CReadReceipt: recvC2CMessageReadReceipt,
        onRecvNewMessage: recvNewMessage,
        onNewRecvMessageRevoked: recvMessageRevoked,
        onRecvOfflineNewMessage: recvOfflineMessage,
        onRecvOnlineOnlyMessage: (msg) {
          if (msg.isCustomType) {
            final data = msg.customElem!.data;
            final map = jsonDecode(data!);
            final customType = map['customType'];
            if (customType == CustomMessageType.callingInvite ||
                customType == CustomMessageType.callingAccept ||
                customType == CustomMessageType.callingReject ||
                customType == CustomMessageType.callingCancel ||
                customType == CustomMessageType.callingHungup) {
              final signaling = SignalingInfo(invitation: InvitationInfo.fromJson(map['data']));
              signaling.userID = signaling.invitation?.inviterUserID;

              switch (customType) {
                case CustomMessageType.callingInvite:
                  receiveNewInvitation(signaling);
                  break;
                case CustomMessageType.callingAccept:
                  inviteeAccepted(signaling);
                  break;
                case CustomMessageType.callingReject:
                  inviteeRejected(signaling);
                  break;
                case CustomMessageType.callingCancel:
                  invitationCancelled(signaling);
                  break;
                case CustomMessageType.callingHungup:
                  beHangup(signaling);
                  break;
              }
            }
          }
        },
      ))
      ..messageManager.setMsgSendProgressListener(OnMsgSendProgressListener(
        onProgress: progressCallback,
      ))
      ..messageManager.setCustomBusinessListener(OnCustomBusinessListener(
        onRecvCustomBusinessMessage: recvCustomBusinessMessage,
      ))
      ..friendshipManager.setFriendshipListener(OnFriendshipListener(
        onBlackAdded: blacklistAdded,
        onBlackDeleted: blacklistDeleted,
        onFriendApplicationAccepted: friendApplicationAccepted,
        onFriendApplicationAdded: friendApplicationAdded,
        onFriendApplicationDeleted: friendApplicationDeleted,
        onFriendApplicationRejected: friendApplicationRejected,
        onFriendInfoChanged: friendInfoChanged,
        onFriendAdded: friendAdded,
        onFriendDeleted: friendDeleted,
      ))
      ..conversationManager.setConversationListener(OnConversationListener(
          onConversationChanged: conversationChanged,
          onNewConversation: newConversation,
          onTotalUnreadMessageCountChanged: totalUnreadMsgCountChanged,
          onInputStatusChanged: inputStateChanged,
          onSyncServerFailed: (reInstall) {
            imSdkStatus(IMSdkStatus.syncFailed, reInstall: reInstall ?? false);
          },
          onSyncServerFinish: (reInstall) {
            imSdkStatus(IMSdkStatus.syncEnded, reInstall: reInstall ?? false);
            // 重连并同步完成后再兜一次补发（onConnectSuccess 之后可能同步耗时较久）
            flushPendingMessages();
            if (Platform.isAndroid) {
              Permissions.request([Permission.systemAlertWindow]);
            }
          },
          onSyncServerStart: (reInstall) {
            imSdkStatus(IMSdkStatus.syncStart, reInstall: reInstall ?? false);
          },
          onSyncServerProgress: (progress) {
            imSdkStatus(IMSdkStatus.syncProgress, progress: progress);
          }))
      ..groupManager.setGroupListener(OnGroupListener(
        onGroupApplicationAccepted: groupApplicationAccepted,
        onGroupApplicationAdded: groupApplicationAdded,
        onGroupApplicationDeleted: groupApplicationDeleted,
        onGroupApplicationRejected: groupApplicationRejected,
        onGroupInfoChanged: groupInfoChanged,
        onGroupMemberAdded: groupMemberAdded,
        onGroupMemberDeleted: groupMemberDeleted,
        onGroupMemberInfoChanged: groupMemberInfoChanged,
        onJoinedGroupAdded: joinedGroupAdded,
        onJoinedGroupDeleted: joinedGroupDeleted,
      ));

    Logger().sdkIsInited = initialized;
    initializedSubject.sink.add(initialized);
  }

  Future login(String userID, String token) async {
    try {
      var user = await OpenIM.iMManager.login(
        userID: userID,
        token: token,
        defaultValue: () async => UserInfo(userID: userID),
      );
      userInfo = UserFullInfo.fromJson(user.toJson()).obs;
      _queryMyFullInfo();
      _queryAtAllTag();
    } catch (e, s) {
      Logger.print('e: $e  s:$s');
      await _handleLoginRepeatError(e);

      return Future.error(e, s);
    }
  }

  Future logout() async {
    clearPendingMessages();
    return OpenIM.iMManager.logout();
  }

  // ---------------- 离线待发消息队列 ----------------

  /// 断网/超时导致发送失败的消息，按发送顺序排队，联网后自动补发
  final _pendingMessages = <_PendingMessage>[];

  /// 补发结果（clientMsgID -> 成功/失败），聊天页据此更新气泡状态
  final pendingSendResultSubject = PublishSubject<({String clientMsgID, bool success, bool retryable})>();

  bool _isFlushingPending = false;
  Timer? _pendingRetryTimer;

  /// SDK 当前是否处于「已连通」（可以尝试直接发送）状态。
  /// 断网时状态会变成 connecting / connectionFailed，此时直接入队，
  /// 避免 sendMessage 一直挂到 SDK 超时（30s 左右），用户感觉点发送没反应。
  bool get isConnected {
    final status = imSdkStatusSubject.values.lastOrNull?.status;
    return status == IMSdkStatus.connectionSucceeded || status == IMSdkStatus.syncEnded;
  }

  /// 是否是「纯网络原因」的异常（断网 / 服务端不可达 / 超时）。
  /// 用于区分「没网」和「token 失效」：前者不能清登录态，后者必须清。
  static bool isNetworkError(Object? error) {
    if (error is PlatformException) {
      final code = int.tryParse(error.code) ?? -1;
      if (code == SDKErrorCode.networkRequestError || // 10000
          code == SDKErrorCode.networkWaitTimeoutError) {
        return true;
      }
      // 部分平台/版本会把网络异常包成别的错误码，再看错误描述
      final detail = '${error.code} ${error.message}'.toLowerCase();
      return detail.contains('timeout') ||
          detail.contains('network') ||
          detail.contains('connect') ||
          detail.contains('socket');
    }
    if (error is TimeoutException || error is SocketException) return true;
    final text = error.toString().toLowerCase();
    return text.contains('connection refused') ||
        text.contains('connection error') ||
        text.contains('connection closed') ||
        text.contains('socketexception') ||
        text.contains('failed host lookup') ||
        text.contains('network is unreachable') ||
        text.contains('connection timed out') ||
        text.contains('timeoutexception') ||
        (text.contains('dioexception') && text.contains('connection'));
  }

  /// 是否是「网络原因」导致的发送失败（可重试），
  /// 被拉黑/不在群聊/群解散这类业务错误不重试
  static bool isRetryableSendError(Object? error) {
    if (error is PlatformException) {
      final code = int.tryParse(error.code) ?? -1;
      return code == SDKErrorCode.networkRequestError || // 10000
          code == SDKErrorCode.networkWaitTimeoutError; // 10001
    }
    // 非平台异常（如 SocketException/TimeoutException）一般也是网络问题
    return true;
  }

  /// 加入待发队列；同一个 clientMsgID 只保留一条
  void addPendingMessage(Message message, {String? userID, String? groupID, String? conversationID}) {
    final id = message.clientMsgID;
    if (id == null) return;
    if (_pendingMessages.any((e) => e.message.clientMsgID == id)) return;
    _pendingMessages.add(_PendingMessage(
      message,
      userID: userID,
      groupID: groupID,
      conversationID: conversationID,
    ));
    Logger.print('pending message added: $id, size: ${_pendingMessages.length}');
    _scheduleRetryIfConnected();
  }

  void clearPendingMessages() {
    _pendingMessages.clear();
    _pendingRetryTimer?.cancel();
    _pendingRetryTimer = null;
  }

  /// 当前处于在线状态时，延迟一点重试（应对服务端超时这类「其实已经联网」的失败）
  void _scheduleRetryIfConnected() {
    final status = imSdkStatusSubject.values.lastOrNull?.status;
    if (status != IMSdkStatus.connectionSucceeded && status != IMSdkStatus.syncEnded) return;
    if (_pendingRetryTimer?.isActive == true) return;
    _pendingRetryTimer = Timer(const Duration(seconds: 3), flushPendingMessages);
  }

  /// 按顺序补发队列里的消息；遇到仍然断网就保留在队列里等下次重连
  Future<void> flushPendingMessages() async {
    if (_isFlushingPending || _pendingMessages.isEmpty) return;
    _isFlushingPending = true;
    _pendingRetryTimer?.cancel();
    _pendingRetryTimer = null;
    Logger.print('flush pending messages, size: ${_pendingMessages.length}');
    try {
      while (_pendingMessages.isNotEmpty) {
        final item = _pendingMessages.first;
        final message = item.message;
        final id = message.clientMsgID!;
        try {
          final sent = await OpenIM.iMManager.messageManager.sendMessage(
            message: message..status = MessageStatus.sending,
            userID: item.userID,
            groupID: item.groupID,
            offlinePushInfo: Config.offlinePushInfoOf(
              conversationID: item.conversationID,
            ),
          );
          message.update(sent);
          _pendingMessages.removeAt(0);
          pendingSendResultSubject.addSafely(
            (clientMsgID: id, success: true, retryable: false),
          );
        } catch (e) {
          // 10204：服务端已有这条消息。说明超时那次其实已经发出去了（SDK 内部补发成功），
          // 当成成功处理，绝不能标红。
          if (e is PlatformException && int.tryParse(e.code) == SDKErrorCode.messageRepeated) {
            Logger.print('flush pending message already sent: $id');
            _pendingMessages.removeAt(0);
            message.status = MessageStatus.succeeded;
            pendingSendResultSubject.addSafely(
              (clientMsgID: id, success: true, retryable: false),
            );
            continue;
          }
          final retryable = isRetryableSendError(e);
          if (retryable) {
            // 仍然没网，保持排队，等下一次连接成功
            Logger.print('flush pending message failed(offline): $id $e');
            break;
          }
          _pendingMessages.removeAt(0);
          message.status = MessageStatus.failed;
          pendingSendResultSubject.addSafely(
            (clientMsgID: id, success: false, retryable: false),
          );
        }
      }
    } finally {
      _isFlushingPending = false;
    }
  }

  void _queryAtAllTag() async {
    atAllTag = OpenIM.iMManager.conversationManager.atAllTag;
  }

  void _queryMyFullInfo() async {
    final data = await Apis.queryMyFullInfo();
    if (data is UserFullInfo) {
      userInfo.update((val) {
        val?.allowAddFriend = data.allowAddFriend;
        val?.allowBeep = data.allowBeep;
        val?.allowVibration = data.allowVibration;
        val?.nickname = data.nickname;
        val?.faceURL = data.faceURL;
        val?.phoneNumber = data.phoneNumber;
        val?.email = data.email;
        val?.birth = data.birth;
        val?.gender = data.gender;
      });
    }
  }

  _handleLoginRepeatError(e) async {
    if (e is PlatformException && (e.code == "13002" || e.code == '1507')) {
      await logout();
      await DataSp.removeLoginCertificate();
    }
  }
}

/// 离线待发的一条消息
class _PendingMessage {
  _PendingMessage(this.message, {this.userID, this.groupID, this.conversationID});

  final Message message;
  final String? userID;
  final String? groupID;
  final String? conversationID;
}
