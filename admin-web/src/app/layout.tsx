import type { Metadata } from 'next';
import './globals.css';

export const metadata: Metadata = {
  title: 'Kemekem — Barbershop OS',
  description:
    'Kemekem connects booking, live floor control, payments, and back-office ERP for multi-chair barbershops in Addis Ababa.',
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
