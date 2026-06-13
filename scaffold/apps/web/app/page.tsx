export default function Home() {
  const apiUrl = process.env.NEXT_PUBLIC_API_URL ?? '(not configured)';

  return (
    <main style={{ fontFamily: 'system-ui, sans-serif', padding: '2rem' }}>
      <h1>__APP_NAME__</h1>
      <p>Web frontend scaffolded by gcp-saas-starter.</p>
      <p>
        API URL: <code>{apiUrl}</code>
      </p>
    </main>
  );
}
