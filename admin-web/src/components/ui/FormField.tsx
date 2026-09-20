export function FormField({
  label,
  hint,
  children,
  className = '',
}: {
  label?: string;
  hint?: string;
  children: React.ReactNode;
  className?: string;
}) {
  return (
    <label className={`block space-y-2 ${className}`}>
      {label && <span className="label-caps">{label}</span>}
      {children}
      {hint && <p className="text-xs text-gray-500">{hint}</p>}
    </label>
  );
}
