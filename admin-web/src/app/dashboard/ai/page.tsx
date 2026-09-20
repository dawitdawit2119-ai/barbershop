'use client';

import { Bot, Send, Wrench } from 'lucide-react';
import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import { PageHeader } from '@/components/PageHeader';
import { useErp } from '@/contexts/ErpContext';

type ChatMessage = { role: 'user' | 'assistant'; text: string };
type ToolInfo = { name: string; description: string; allowedRoles: string[] };

const SUGGESTIONS = [
  "What's today's revenue?",
  'How busy is the queue?',
  'Any low inventory?',
  'Show demand peaks',
  'Barber performance today',
  "Today's appointments",
];

export default function AiAssistantPage() {
  const { context, selectedBranchId } = useErp();
  const branchId = selectedBranchId ?? context?.branches[0]?.id ?? '';
  const [prompt, setPrompt] = useState('');
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [loading, setLoading] = useState(false);
  const [tools, setTools] = useState<ToolInfo[]>([]);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const list = await api.aiTools();
        if (!cancelled) setTools(list);
      } catch {
        if (!cancelled) setTools([]);
      }
    })();
    return () => {
      cancelled = true;
    };
  }, []);

  async function ask(question: string) {
    if (!question.trim() || !branchId) return;
    setMessages((prev) => [...prev, { role: 'user', text: question.trim() }]);
    setPrompt('');
    setLoading(true);
    try {
      const res = await api.ownerAiQuery(question.trim(), branchId);
      setMessages((prev) => [...prev, { role: 'assistant', text: res.answer }]);
      if (res.availableTools?.length) {
        setTools((prev) =>
          prev.length
            ? prev
            : res.availableTools!.map((name) => ({
                name,
                description: name,
                allowedRoles: [],
              })),
        );
      }
    } catch (err) {
      setMessages((prev) => [
        ...prev,
        { role: 'assistant', text: err instanceof Error ? err.message : 'Query failed' },
      ]);
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="animate-fade-in space-y-6">
      <PageHeader
        icon={Bot}
        title="AI Business Assistant"
        subtitle="Keyword planner over authorized tools — not an LLM. Safer to control; plug a model in later."
      />

      {tools.length > 0 && (
        <div className="card max-w-3xl">
          <div className="mb-3 flex items-center gap-2 text-sm font-semibold text-gray-900">
            <Wrench size={16} />
            Authorized tools for your role
          </div>
          <ul className="grid gap-2 sm:grid-cols-2">
            {tools.map((t) => (
              <li key={t.name} className="rounded-xl border border-gray-100 bg-gray-50 px-3 py-2 text-sm">
                <span className="font-medium text-gray-900">{t.name}()</span>
                {t.description && t.description !== t.name && (
                  <p className="mt-0.5 text-xs text-gray-500">{t.description}</p>
                )}
              </li>
            ))}
          </ul>
        </div>
      )}

      <div className="card flex max-w-3xl flex-col" style={{ minHeight: '28rem' }}>
        <div className="flex-1 space-y-4 overflow-y-auto p-1">
          {messages.length === 0 ? (
            <div className="rounded-2xl bg-gray-50 p-6 text-sm text-gray-600">
              <p className="font-medium text-gray-900">Try a question</p>
              <div className="mt-4 flex flex-wrap gap-2">
                {SUGGESTIONS.map((s) => (
                  <button
                    key={s}
                    type="button"
                    className="rounded-full border border-gray-200 bg-white px-3 py-1.5 text-xs hover:border-brand"
                    onClick={() => ask(s)}
                  >
                    {s}
                  </button>
                ))}
              </div>
            </div>
          ) : (
            messages.map((m, i) => (
              <div
                key={`${m.role}-${i}`}
                className={`max-w-[85%] rounded-2xl px-4 py-3 text-sm ${
                  m.role === 'user'
                    ? 'ml-auto bg-brand text-gray-900'
                    : 'bg-gray-100 text-gray-800'
                }`}
              >
                {m.text}
              </div>
            ))
          )}
          {loading && <p className="text-sm text-gray-500">Running tools…</p>}
        </div>

        <form
          className="mt-4 flex gap-2 border-t border-gray-100 pt-4"
          onSubmit={(e) => {
            e.preventDefault();
            ask(prompt);
          }}
        >
          <input
            className="flex-1 rounded-xl border border-gray-200 px-4 py-2"
            placeholder="Ask via tools: revenue, queue, inventory, demand…"
            value={prompt}
            onChange={(e) => setPrompt(e.target.value)}
            disabled={loading || !branchId}
          />
          <button type="submit" className="btn-primary" disabled={loading || !prompt.trim() || !branchId}>
            <Send size={16} />
            Ask
          </button>
        </form>
      </div>
    </div>
  );
}
