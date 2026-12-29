import QtQuick 2.15
import QtQuick.Window 2.15
import Quickshell 0.1

Window {
    visible: false

    Component.onCompleted: {
        const captured = "2026-12-30T00:00:00Z"
        Usage.readings = {
            antigravity: {
                captured,
                providers: [{
                    provider: "antigravity",
                    status: "ok",
                    display_name: "Antigravity",
                    account: "default",
                    rows: [{
                        identifier: "Gemini Models (5h)",
                        pct_used: 99,
                        is_exhausted: false,
                        model: "Gemini Models",
                        reset_at: "2026-12-30T00:30:00Z",
                        time_until_reset: "in 0h 30m"
                    }, {
                        identifier: "Gemini Models (Weekly)",
                        pct_used: 50,
                        is_exhausted: false,
                        model: "Gemini Models",
                        reset_at: "2027-01-06T00:00:00Z",
                        time_until_reset: "in 7d"
                    }]
                }]
            }
        }
        Usage.clockTime = Date.parse(captured)

        const actual = Usage.entry("antigravity")
        console.log("AGY_ENTRY=" + JSON.stringify(actual))

        Usage.readings = {
            antigravity: {
                captured,
                providers: [{
                    provider: "antigravity",
                    status: "ok",
                    display_name: "Antigravity",
                    account: "default",
                    rows: [{
                        identifier: "Gemini Models (5h)",
                        pct_used: 100,
                        is_exhausted: true,
                        model: "Gemini Models",
                        reset_at: "2027-01-03T05:15:00Z",
                        time_until_reset: "in 4d 5h"
                    }]
                }]
            }
        }
        const longActual = Usage.entry("antigravity")
        console.log("LONG_RESET_ENTRY=" + JSON.stringify(longActual))
    }
}
