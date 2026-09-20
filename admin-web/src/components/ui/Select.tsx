'use client';

import { useCallback, useEffect, useId, useRef, useState } from 'react';
import { Check, ChevronDown } from 'lucide-react';
import { useClickOutside } from '@/hooks/useClickOutside';

export type SelectOption = {
  value: string;
  label: string;
  hint?: string;
};

type SelectProps = {
  value: string;
  onChange: (value: string) => void;
  options: SelectOption[];
  placeholder?: string;
  disabled?: boolean;
  className?: string;
  triggerClassName?: string;
  variant?: 'default' | 'ghost';
  size?: 'md' | 'sm';
  align?: 'left' | 'right';
};

const triggerStyles = {
  default:
    'w-full rounded-2xl border border-gray-300 bg-white px-4 py-3 text-left text-sm text-gray-900 shadow-sm transition-colors hover:border-gray-400 focus:border-brand focus:outline-none focus:ring-2 focus:ring-brand/20',
  ghost:
    'bg-transparent p-0 text-left font-bold leading-tight text-gray-900 shadow-none hover:text-brand-dark focus:outline-none',
};

const sizeStyles = {
  md: 'text-sm',
  sm: 'text-xs',
};

export function Select({
  value,
  onChange,
  options,
  placeholder = 'Select…',
  disabled,
  className = '',
  triggerClassName = '',
  variant = 'default',
  size = 'md',
  align = 'left',
}: SelectProps) {
  const [open, setOpen] = useState(false);
  const [highlight, setHighlight] = useState(0);
  const rootRef = useRef<HTMLDivElement>(null);
  const listRef = useRef<HTMLUListElement>(null);
  const listId = useId();

  const selected = options.find((o) => o.value === value);
  const display = selected?.label ?? placeholder;

  const close = useCallback(() => setOpen(false), []);
  useClickOutside(rootRef, close, open);

  useEffect(() => {
    if (!open) return;
    const idx = Math.max(
      0,
      options.findIndex((o) => o.value === value),
    );
    setHighlight(idx >= 0 ? idx : 0);
  }, [open, options, value]);

  useEffect(() => {
    if (!open || !listRef.current) return;
    const item = listRef.current.children[highlight] as HTMLElement | undefined;
    item?.scrollIntoView({ block: 'nearest' });
  }, [highlight, open]);

  function selectOption(option: SelectOption) {
    onChange(option.value);
    close();
  }

  function onKeyDown(event: React.KeyboardEvent) {
    if (disabled) return;

    if (!open) {
      if (event.key === 'ArrowDown' || event.key === 'Enter' || event.key === ' ') {
        event.preventDefault();
        setOpen(true);
      }
      return;
    }

    if (event.key === 'Escape') {
      event.preventDefault();
      close();
      return;
    }

    if (event.key === 'ArrowDown') {
      event.preventDefault();
      setHighlight((i) => Math.min(options.length - 1, i + 1));
      return;
    }

    if (event.key === 'ArrowUp') {
      event.preventDefault();
      setHighlight((i) => Math.max(0, i - 1));
      return;
    }

    if (event.key === 'Enter' || event.key === ' ') {
      event.preventDefault();
      const option = options[highlight];
      if (option) selectOption(option);
    }
  }

  return (
    <div ref={rootRef} className={`relative ${className}`}>
      <button
        type="button"
        disabled={disabled}
        aria-haspopup="listbox"
        aria-expanded={open}
        aria-controls={listId}
        onClick={() => !disabled && setOpen((o) => !o)}
        onKeyDown={onKeyDown}
        className={`inline-flex items-center justify-between gap-2 ${triggerStyles[variant]} ${sizeStyles[size]} ${
          disabled ? 'cursor-not-allowed opacity-50' : 'cursor-pointer'
        } ${variant === 'default' ? 'pr-10' : ''} ${triggerClassName}`}
      >
        <span className={`truncate ${!selected ? 'text-gray-400' : ''}`}>{display}</span>
        <ChevronDown
          size={variant === 'ghost' ? 16 : 18}
          className={`shrink-0 text-gray-400 transition-transform ${open ? 'rotate-180' : ''} ${
            variant === 'default' ? 'absolute right-3 top-1/2 -translate-y-1/2' : ''
          }`}
        />
      </button>

      {open && (
        <ul
          ref={listRef}
          id={listId}
          role="listbox"
          className={`absolute z-50 mt-2 max-h-60 min-w-full overflow-auto rounded-2xl border border-gray-200 bg-white py-1.5 shadow-float animate-fade-in ${
            align === 'right' ? 'right-0' : 'left-0'
          } ${variant === 'ghost' ? 'min-w-[14rem]' : ''}`}
        >
          {options.length === 0 ? (
            <li className="px-4 py-3 text-sm text-gray-500">No options</li>
          ) : (
            options.map((option, index) => {
              const isSelected = option.value === value;
              const isHighlighted = index === highlight;
              return (
                <li key={option.value} role="option" aria-selected={isSelected}>
                  <button
                    type="button"
                    onMouseEnter={() => setHighlight(index)}
                    onClick={() => selectOption(option)}
                    className={`flex w-full items-center justify-between gap-3 px-4 py-2.5 text-left transition-colors ${
                      isHighlighted ? 'bg-gray-50' : ''
                    } ${isSelected ? 'bg-amber-50/80' : ''}`}
                  >
                    <span className="min-w-0">
                      <span
                        className={`block truncate ${sizeStyles[size]} ${
                          isSelected ? 'font-semibold text-brand-dark' : 'text-gray-900'
                        }`}
                      >
                        {option.label}
                      </span>
                      {option.hint && (
                        <span className="block truncate text-xs text-gray-500">{option.hint}</span>
                      )}
                    </span>
                    {isSelected && <Check size={16} className="shrink-0 text-brand-dark" />}
                  </button>
                </li>
              );
            })
          )}
        </ul>
      )}
    </div>
  );
}
