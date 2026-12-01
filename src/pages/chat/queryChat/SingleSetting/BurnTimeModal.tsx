import { CheckOutlined, LeftOutlined } from "@ant-design/icons";
import { Modal } from "antd";
import { FC, useEffect, useState } from "react";

export const BURN_TIME_OPTIONS = [
  { label: "30s", value: 30 },
  { label: "5分钟", value: 300 },
  { label: "1小时", value: 3600 },
];

export const formatBurnTime = (seconds?: number) => {
  if (!seconds || seconds <= 0) return "0s";
  if (seconds < 60) return `${seconds}s`;
  if (seconds < 3600) return `${Math.floor(seconds / 60)}分钟`;
  return `${Math.floor(seconds / 3600)}小时`;
};

interface BurnTimeModalProps {
  open: boolean;
  value: number;
  onCancel: () => void;
  onSave: (value: number) => Promise<void> | void;
}

const BurnTimeModal: FC<BurnTimeModalProps> = ({ open, value, onCancel, onSave }) => {
  const [selected, setSelected] = useState(value);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (open) setSelected(value || BURN_TIME_OPTIONS[0].value);
  }, [open, value]);

  const trySave = async () => {
    setSaving(true);
    try {
      await onSave(selected);
    } finally {
      setSaving(false);
    }
  };

  return (
    <Modal
      open={open}
      onCancel={onCancel}
      footer={null}
      closable={false}
      centered
      width={420}
      zIndex={1200}
      styles={{ content: { padding: 0, borderRadius: 12, overflow: "hidden" } }}
      rootClassName="burn-time-modal"
    >
      <div className="flex items-center justify-between px-5 py-4">
        <LeftOutlined
          rev={undefined}
          className="cursor-pointer text-[var(--sub-text)]"
          onClick={onCancel}
        />
        <div className="text-base font-medium">阅后即焚时间</div>
        <div
          className="cursor-pointer text-base font-medium text-[var(--primary)]"
          onClick={() => void trySave()}
        >
          {saving ? "保存中" : "保存"}
        </div>
      </div>
      <div className="px-6 pb-10 pt-4">
        {BURN_TIME_OPTIONS.map((item) => (
          <div
            key={item.value}
            className="flex cursor-pointer items-center justify-between py-5 text-lg"
            onClick={() => setSelected(item.value)}
          >
            <span
              className={
                selected === item.value ? "text-[var(--primary)]" : "text-[var(--text)]"
              }
            >
              {item.label}
            </span>
            {selected === item.value && (
              <CheckOutlined rev={undefined} className="text-[var(--primary)]" />
            )}
          </div>
        ))}
      </div>
    </Modal>
  );
};

export default BurnTimeModal;
