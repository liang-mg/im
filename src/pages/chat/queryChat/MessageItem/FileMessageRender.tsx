import { DownloadOutlined, FileOutlined } from "@ant-design/icons";
import clsx from "clsx";
import { t } from "i18next";
import { FC } from "react";

import { bytesToSize, downloadFile } from "@/utils/common";

import { IMessageItemProps } from ".";
import styles from "./message-item.module.scss";

const FileMessageRender: FC<IMessageItemProps> = ({ message }) => {
  const file = message.fileElem;
  const url = file?.sourceUrl || file?.filePath;
  const fileName = file?.fileName || t("messageDescription.fileMessage", { file: "" });

  return (
    <div className={clsx(styles.bubble, "flex w-[230px] items-center gap-2")}>
      <FileOutlined className="text-2xl text-[var(--primary)]" />
      <div className="min-w-0 flex-1">
        <div className="truncate text-sm">{fileName}</div>
        <div className="text-xs text-[var(--sub-text)]">
          {bytesToSize(file?.fileSize ?? 0)}
        </div>
      </div>
      {url && (
        <DownloadOutlined
          className="cursor-pointer text-[var(--sub-text)] hover:text-[var(--primary)]"
          onClick={() => void downloadFile(url)}
        />
      )}
    </div>
  );
};

export default FileMessageRender;
