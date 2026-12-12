import type {
  ProviderSnapshot,
  UsageCollection,
} from "../../../services/claude-usage-fetcher"

function consoleSnapshot(balance: number): ProviderSnapshot {
  return {
    provider: "claude-console",
    display_name: "Claude Console",
    status: "ok",
    rows:
      balance > 0
        ? [
            {
              identifier: "Claude Console credits: $144.57 left",
              pct_used: 28,
              reset_at: null,
              is_exhausted: false,
              time_until_reset: "",
            },
            {
              identifier:
                "Claude Console API credit (Ultra): $144.56 of $200.00 left, expires 2026-12-19",
              pct_used: 28,
              reset_at: null,
              is_exhausted: false,
              time_until_reset: "",
            },
          ]
        : [],
    availability: [
      {
        name: "Claude Console",
        available_now: balance > 0,
        available_when: null,
      },
    ],
    metadata: {
      organization_uuid: "00000000-0000-4000-8000-000000000001",
      organization_name: "Console Org",
      currency: "USD",
      balance,
      grants:
        balance > 0
          ? [
              {
                name: "API credit (Ultra)",
                granted: 200.0,
                remaining: 144.56,
                expires_at: "2026-12-19T00:00:00Z",
              },
            ]
          : [],
    },
    errors: [],
    account: null,
    saved_resets: null,
  }
}

function collection(providers: ProviderSnapshot[]): UsageCollection {
  return {
    version: "1",
    captured_at: "2026-12-09T12:00:00Z",
    providers,
  }
}

export const CASES: Record<string, UsageCollection> = {
  positive: collection([consoleSnapshot(144.57)]),
  zero: collection([consoleSnapshot(0)]),
  overdrawn: collection([consoleSnapshot(-3.04)]),
  mixed: collection([
    {
      provider: "claude-console",
      display_name: "Claude Console",
      status: "error",
      rows: [],
      availability: [],
      metadata: {},
      errors: [
        {
          type: "HTTPError",
          message:
            "403 Client Error: Forbidden for url: https://platform.claude.com/api/organizations",
        },
      ],
      account: null,
      saved_resets: null,
    },
    {
      provider: "antigravity",
      display_name: "Antigravity",
      status: "ok",
      rows: [
        {
          identifier: "Gemini (5h)",
          pct_used: 20,
          reset_at: "2026-12-09T14:00:00Z",
          is_exhausted: false,
          time_until_reset: "in 2h",
        },
      ],
      availability: [],
      metadata: {},
      errors: [],
      account: null,
      saved_resets: null,
    },
  ]),
  "empty-availability": collection([
    {
      provider: "chatgpt-pro",
      display_name: "ChatGPT Pro",
      status: "ok",
      rows: [],
      availability: [],
      metadata: {},
      errors: [],
      account: null,
      saved_resets: null,
    },
  ]),
}
