export const metadata = { title: 'The Blue Voyage' };

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body style={{ margin: 0, overflow: 'hidden', background: '#000' }}>{children}</body>
    </html>
  );
}
