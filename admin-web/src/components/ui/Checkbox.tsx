'use client';

import { Check } from 'lucide-react';

function CheckboxIndicator({ checked }: { checked: boolean }) {
  return (
    <span
      aria-hidden
      className={`flex h-5 w-5 shrink-0 items-center justify-center rounded-md border transition-all ${
        checked
          ? 'border-brand bg-brand text-gray-900 shadow-sm'
          : 'border-gray-300 bg-white'
      }`}
    >
      {checked && <Check size={12} strokeWidth={3} />}
    </span>
  );
}

export function Checkbox({
  checked,
  onChange,
  disabled,
  label,
  description,
  className = '',
  boxed = false,
}: {
  checked: boolean;
  onChange: (checked: boolean) => void;
  disabled?: boolean;
  label?: React.ReactNode;
  description?: React.ReactNode;
  className?: string;
  boxed?: boolean;
}) {
  const toggle = () => {
    if (!disabled) onChange(!checked);
  };

  const text = (label || description) && (
    <span className="min-w-0 flex-1 text-left">
      {label && <span className="block text-sm font-medium text-gray-900">{label}</span>}
      {description && <span className="block text-xs text-gray-500">{description}</span>}
    </span>
  );

  if (boxed) {
    return (
      <button
        type="button"
        role="checkbox"
        aria-checked={checked}
        disabled={disabled}
        onClick={toggle}
        className={`flex w-full items-start gap-3 rounded-xl border border-gray-200 bg-gray-50 px-3 py-2.5 text-left transition-colors hover:border-gray-300 ${disabled ? 'cursor-not-allowed opacity-60' : 'cursor-pointer'} ${className}`}
      >
        <CheckboxIndicator checked={checked} />
        {text}
      </button>
    );
  }

  if (!label && !description) {
    return (
      <button
        type="button"
        role="checkbox"
        aria-checked={checked}
        disabled={disabled}
        onClick={toggle}
        className={`${disabled ? 'cursor-not-allowed opacity-50' : 'cursor-pointer'} ${className}`}
      >
        <CheckboxIndicator checked={checked} />
      </button>
    );
  }

  return (
    <label
      className={`flex items-start gap-3 ${disabled ? 'cursor-not-allowed opacity-60' : 'cursor-pointer'} ${className}`}
    >
      <input
        type="checkbox"
        className="sr-only"
        checked={checked}
        disabled={disabled}
        onChange={(e) => onChange(e.target.checked)}
      />
      <CheckboxIndicator checked={checked} />
      {text}
    </label>
  );
}
