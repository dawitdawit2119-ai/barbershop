'use client';

import { forwardRef, type InputHTMLAttributes } from 'react';

type InputProps = InputHTMLAttributes<HTMLInputElement> & {
  inputSize?: 'md' | 'sm';
};

const sizeStyles = {
  md: 'px-4 py-3 text-sm',
  sm: 'px-3 py-2 text-xs',
};

export const Input = forwardRef<HTMLInputElement, InputProps>(function Input(
  { className = '', inputSize = 'md', disabled, ...props },
  ref,
) {
  return (
    <input
      ref={ref}
      disabled={disabled}
      className={`w-full rounded-2xl border border-gray-300 bg-white text-gray-900 placeholder:text-gray-400 transition-colors focus:border-brand focus:outline-none focus:ring-2 focus:ring-brand/20 disabled:cursor-not-allowed disabled:bg-gray-50 disabled:text-gray-400 ${sizeStyles[inputSize]} ${className}`}
      {...props}
    />
  );
});
