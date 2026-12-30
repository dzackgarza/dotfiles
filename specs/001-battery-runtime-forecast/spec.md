# Feature Specification: Battery runtime forecast

**Created**: 2026-12-30
**Status**: Draft. Owner requirements and research are recorded. The design is not chosen.
**Source**: [battery-forecast.py](../../stow/systemd/.local/libexec/battery-forecast.py),
[research](research.md)

## Observed defect

On 2026-12-30 the displayed time remaining stayed near 1:55 while the charge
fell from about 90% to 75%. The draw was steady at about 17.5 W for the last
22 minutes of that interval. The cause is in [research](research.md#the-reported-episode).

## Owner requirements

| ID | Requirement |
| --- | --- |
| R1 | Under steady draw the displayed time decreases by about the elapsed time. |
| R2 | A short load burst does not bias the estimate after the burst ends. The design uses methods that are robust to bursts and that separate a burst from a lasting change of load. |
| R3 | The model uses the physics of the battery and of the machine. It does not treat the gauge readings as an unexplained series. |
| R4 | The inputs include integrals and derivatives of the draw over several windows. |
| R5 | The design follows a survey of current statistical and time-series forecasting methods. Evidence on recorded data justifies each choice. |
| R6 | The model learns from the complete recorded history and continues to learn. Its accuracy improves as the history grows. |
| R7 | The model uses every relevant measurement that the machine exposes, not only the gauge readings. |
| R8 | Out-of-sample evidence sets the capacity of the model. A small hand-picked parameter count is not a design goal. |
| R9 | The recorder captures every measurement that the machine exposes and that it can read. A person does not choose the feature set. The fit selects the features. Correlated features stay in the input. |
| R10 | The model scores each forecast against the measured outcome and updates from the residuals continuously. The scored residuals, not a fixed limit on features, control the fit. |

## Measures

Score each candidate on the time that the battery took to lose a given number
of points, with each discharge session held out in turn. Report the error
during a burst, in the 20 minutes after a burst, and in steady draw. The
[research](research.md#method) gives the procedure and the baseline values.
