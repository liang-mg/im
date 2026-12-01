import type { getSDK, MessageItem } from "@openim/wasm-client-sdk";
import { v4 as uuidV4 } from "uuid";

import { IMSDK } from "@/layout/MainContentWrap";

export interface FileWithPath extends File {
  path?: string;
}

type WasmFileMessageSdk = Pick<ReturnType<typeof getSDK>, "createImageMessageByFile">;

const supportsWasmFileMessage = (sdk: unknown): sdk is WasmFileMessageSdk =>
  typeof (sdk as Partial<WasmFileMessageSdk>)?.createImageMessageByFile === "function";

const assertMessage = (message: MessageItem | "", label = "image"): MessageItem => {
  if (!message) {
    throw new Error(`OpenIM SDK returned an empty ${label} message`);
  }
  return message;
};

export function useFileMessage() {
  const getImageMessage = async (file: FileWithPath) => {
    const { width, height } = await getPicInfo(file);
    const baseInfo = {
      uuid: uuidV4(),
      type: file.type,
      size: file.size,
      width,
      height,
      url: URL.createObjectURL(file),
    };

    if (window.electronAPI) {
      if (!file.path) {
        throw new Error("A local file path is required in Electron");
      }

      const imageMessage = assertMessage(
        (await IMSDK.createImageMessageFromFullPath(file.path)).data,
      );
      if (!imageMessage.pictureElem) {
        throw new Error("OpenIM SDK returned an image message without pictureElem");
      }
      imageMessage.pictureElem.sourcePicture.url = baseInfo.url;
      return imageMessage;
    }
    const options = {
      sourcePicture: baseInfo,
      bigPicture: baseInfo,
      snapshotPicture: baseInfo,
      sourcePath: "",
      file,
    };

    if (!supportsWasmFileMessage(IMSDK)) {
      throw new Error("The WASM image file API is unavailable");
    }
    return (await IMSDK.createImageMessageByFile(options)).data;
  };

  const getPicInfo = (file: File): Promise<HTMLImageElement> =>
    new Promise((resolve) => {
      const _URL = window.URL || window.webkitURL;
      const img = new Image();
      img.onload = function () {
        resolve(img);
      };
      img.src = _URL.createObjectURL(file);
    });

  const getVideoMessage = async (file: FileWithPath) => {
    const videoType = file.type || "video/mp4";
    const localUrl = URL.createObjectURL(file);

    if (window.electronAPI) {
      if (!file.path) {
        throw new Error("A local file path is required in Electron");
      }
      const message = assertMessage(
        (await IMSDK.createVideoMessageFromFullPath(file.path, videoType, 0, "")).data,
        "video",
      );
      if (message.videoElem) message.videoElem.videoUrl = localUrl;
      return message;
    }

    return assertMessage(
      (
        await IMSDK.createVideoMessageByURL({
          videoPath: "",
          duration: 0,
          videoType,
          snapshotPath: "",
          videoUUID: uuidV4(),
          videoUrl: localUrl,
          videoSize: file.size,
          snapshotUUID: uuidV4(),
          snapshotSize: 0,
          snapshotUrl: "",
          snapshotWidth: 0,
          snapshotHeight: 0,
        })
      ).data,
      "video",
    );
  };

  const getFileMessage = async (file: FileWithPath) => {
    const localUrl = URL.createObjectURL(file);

    if (window.electronAPI) {
      if (!file.path) {
        throw new Error("A local file path is required in Electron");
      }
      const message = assertMessage(
        (await IMSDK.createFileMessageFromFullPath(file.path, file.name)).data,
        "file",
      );
      if (message.fileElem) {
        message.fileElem.sourceUrl = localUrl;
        message.fileElem.fileSize = file.size;
      }
      return message;
    }

    return assertMessage(
      (
        await IMSDK.createFileMessageByURL({
          filePath: "",
          fileName: file.name,
          uuid: uuidV4(),
          sourceUrl: localUrl,
          fileSize: file.size,
          fileType: file.type,
        })
      ).data,
      "file",
    );
  };

  const getStickerMessage = async (sticker: {
    url: string;
    size?: number;
    type?: string;
  }) => {
    const picture = {
      uuid: uuidV4(),
      type: sticker.type || "image/png",
      size: sticker.size ?? 0,
      width: 120,
      height: 120,
      url: sticker.url,
    };
    return assertMessage(
      (
        await IMSDK.createImageMessageByURL({
          sourcePicture: picture,
          bigPicture: picture,
          snapshotPicture: picture,
          sourcePath: "",
        })
      ).data,
      "sticker",
    );
  };

  return {
    getImageMessage,
    getVideoMessage,
    getFileMessage,
    getStickerMessage,
  };
}
