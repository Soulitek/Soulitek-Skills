import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register, SessionUsage, SessionMeasureInput } from 'claude-code'

import type { Lang, Usage } from '../types'

const usage = atom({ plugin: 'usage-bar', key: 'usage' } as const, null)
const lang = atom({ plugin: 'usage-bar', key: 'lang' } as const, 'en')
const client = atom({ plugin: 'usage-bar', key: 'client' } as const, null)

const LABELS: Record<string, string> = { five_hour: '5h', seven_day: '7d', spend_limit: 'spend' }

const NEXT_PROMPT = 'Continue with your recommendations.'
const SUMMARY_PROMPT = 'Summarize what you did in this session in a few short lines.'
const HEBREW_CONTEXT = 'Answer in Hebrew. Keep code, commands, file paths and error messages as they are.'

function toUsage(u: SessionUsage | SessionMeasureInput): Usage {
  return {
    contextPercent: u.context.percent ?? null,
    limits: u.rateLimits.map(r => ({ kind: r.kind, percent: r.percentUsed })),
    usd: u.cost?.usd ?? null,
  }
}

function bar(percent: number): string {
  const width = 10
  const full = Math.max(0, Math.min(width, Math.round((percent / 100) * width)))
  return '█'.repeat(full) + '░'.repeat(width - full)
}

function color(percent: number): string {
  return percent >= 85 ? 'red' : percent >= 60 ? 'yellow' : 'green'
}

// The client is the folder right under "Clients", e.g. ...\Clients\Acme\... -> Acme.
// Sessions outside a "Clients" folder show no tag.
function clientOf(cwd: string): string | null {
  const m = /[\\/]Clients[\\/]([^\\/]+)/i.exec(cwd)
  return m?.[1] ?? null
}

async function runCommand($: EngineInterface, command: string) {
  try {
    await $.command.run({ command })
  } catch (err) {
    $.ui.toast(`/${command} could not run: ${err instanceof Error ? err.message : String(err)}`)
  }
}

// The language is kept in the plugin's store, which all sessions share.
async function storedLang($: EngineInterface): Promise<Lang> {
  return (await $.store.get('lang')) === 'he' ? 'he' : 'en'
}

async function syncLang($: EngineInterface): Promise<Lang> {
  const l = await storedLang($)
  if ((await read($, lang)) !== l) await update($, lang, () => l)
  return l
}

async function toggleLang($: EngineInterface) {
  const next: Lang = (await storedLang($)) === 'he' ? 'en' : 'he'
  await $.store.set('lang', next)
  await update($, lang, () => next)
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const result = await next(e)
    const u = await $.session.usage()
    await update($, usage, () => toUsage(u))
    const cwd = await $.session.cwd()
    await update($, client, () => clientOf(cwd))
    await syncLang($)
    $.clock.every(5000, () => void syncLang($).catch(() => {}))
    return result
  })

  on('session.measure', async ($, e, next) => {
    await update($, usage, () => toUsage(e))
    return next(e)
  })

  // While HE is on, every message asks for an answer in Hebrew.
  on('prompt.submit', async ($, e, next) => {
    if (e.command || (await syncLang($)) !== 'he') {
      return next(e)
    }
    return next({ ...e, context: [...(e.context ?? []), HEBREW_CONTEXT] })
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const u = await read($, usage)
    if (e.props.hasSurvey || u === null) {
      return next(e)
    }

    const { Box, Text, Button } = $.ui.resolve(e)
    const current = await read($, lang)
    const who = await read($, client)
    const items: { label: string; percent: number }[] = []
    if (u.contextPercent !== null) items.push({ label: 'ctx', percent: u.contextPercent })
    for (const l of u.limits) items.push({ label: LABELS[l.kind] ?? l.kind, percent: l.percent })

    return (
      <Box gap={2} flexWrap="wrap" rowGap={1} alignItems="center">
        {who !== null ? <Text bold color="cyan">{who}</Text> : null}
        {items.map(i => (
          <Text key={i.label}>
            <Text dimColor>{i.label} </Text>
            <Text color={color(i.percent)}>{bar(i.percent)}</Text>
            <Text> {Math.round(i.percent)}%</Text>
          </Text>
        ))}
        {u.usd !== null ? <Text dimColor>~${u.usd.toFixed(2)} est.</Text> : null}
        <Button key="go" label="Go" onPress={() => void $.prompt.submit({ text: NEXT_PROMPT })} />
        <Button key="summary" label="Summary" onPress={() => void $.prompt.submit({ text: SUMMARY_PROMPT })} />
        <Button
          key="lang"
          label={current === 'he' ? 'HE' : 'EN'}
          onPress={() => void toggleLang($).catch(() => {})}
        />
        <Button key="doctor" label="Doctor" onPress={() => runCommand($, 'doctor')} />
      </Box>
    )
  })
}
