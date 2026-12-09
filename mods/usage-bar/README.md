# Usage Bar

A mod for Claude Code. It shows a bar above the prompt box:

- **ctx**: how much of the context window the session has used.
- **5h** and **7d**: how much of your rate limits you have used.
- **~$ est.**: the estimated cost of the session.

Each bar is green, then yellow at 60%, then red at 85%.

<img src="../../docs/usage-bar.png" alt="Usage Bar" width="600">

## Buttons

| Button | What it does |
|---|---|
| Go | Sends "Continue with your recommendations." |
| Summary | Asks Claude for a short summary of the session. |
| HE / EN | Turns Hebrew answers on or off. The choice applies to all sessions. |
| Doctor | Runs `/doctor`. |

If the session folder is inside a folder named `Clients`, the bar also shows the name of the client folder.

## Install

At the prompt of a Claude Code session in a terminal:

```
/plugin install usage-bar --marketplace Soulitek/Soulitek-Skills
```

Answer `y` to add the marketplace, then choose a scope.

In the Claude desktop app: click + next to the prompt box, then Plugins, Add marketplace with `Soulitek/Soulitek-Skills`, then Add plugin.

## Privacy

The mod keeps one setting, the HE/EN choice, in a file on your computer. It sends no data anywhere.
