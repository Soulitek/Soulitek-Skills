export type Usage = {
  contextPercent: number | null
  limits: { kind: string; percent: number }[]
  usd: number | null
}

export type Lang = 'en' | 'he'

declare module 'claude-code' {
  interface PluginState {
    'usage-bar': { usage: Usage | null; lang: Lang; client: string | null }
  }
}
