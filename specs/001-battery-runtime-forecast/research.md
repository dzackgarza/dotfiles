# Research: Battery runtime forecast

**Date**: 2026-12-30. **Machine**: Lenovo laptop, Intel i7-1355U, 4S Li-ion pack
L22M4PA1 (design 71 Wh, full 53.5 Wh, 675 cycles), Linux, UPower.
**Status**: Survey and first experiments complete. No design is implemented.

## Question

How do we forecast the time to empty so that the estimate follows the measured
draw, is robust to bursts, uses the physics and the system state, and improves
as history grows ([requirements](spec.md#owner-requirements))?

## Data

| Source | Content | Amount |
| --- | --- | --- |
| UPower history (`/var/lib/upower/history-{rate,charge,voltage}-*.dat`) | Power and voltage about every 30 s, charge in 1% steps | 18 days in two files, 8,169 discharging power samples, 1,958 of them above 8 W |
| Discharge sessions built from it | Unbroken runs of 12 or more 1% steps | 12 sessions, 12.5 h, 685 steps |
| Forecast service database | Energy and power every 30 s | 1 day |
| Telemetry capture (this study) | Gauge and system state every 2 s | 16.6 min |

No system telemetry was recorded before this study. sysstat keeps CPU use at
10-minute resolution only.

## Method

An origin is a 1% step in a session. The target is the time to lose the next
K points (K = 10, 20, or the rest of the session). The score is the mean
absolute log error. Each session is held out in turn. The table values are the
mean over sessions.

## Findings

### The reported episode

1. The deployed model predicts the level 10 minutes ahead from a 90 s and a
   480 s exponential average of power. The fitted weights were 0.38 and 0.72.
   The displayed time is that rate extended to empty.
2. A 30 to 36 W burst lasted 7 minutes. Then the draw was 17.5 W. The predicted
   drain fell from 9.0 to 6.3 points per 10 minutes in the next 22 minutes
   while the level fell from 88.6% to 74.5%. The displayed time rose from 99
   to 118 minutes. At the steady drain the correct values were 141 and 118.
3. The fit forgets with factor 0.998 per sample, so it uses about the last
   4 hours of discharge.

### Gauge and battery

4. The gauge changes `energy_now` and `power_now` about every 2 s in 0.01 Wh
   steps. UPower samples every 30 s.
5. The energy drop is larger than the integral of reported power in every
   session (ratio 1.03 to 1.18, mean 1.14). At 2 s sampling the ratio was 1.13,
   so sampling is not the cause.
6. In 4-point blocks, drain (W) = -1.54 + 1.196 * power has R^2 0.958 and a
   held-out error of 4.6%. Terms in current, level and voltage change the
   error by 0.3 points or less. The ratio is 1.11 at 15 to 25 W and 1.15 at
   32 to 40 W.
7. Voltage = cubic(level) - R * current gives R = 0.36 ohm (residual 0.11 V).
   Ohmic loss is then 3% at 18 W and 6% at 36 W. It explains the load
   dependence of the ratio but not its constant part.
8. Energy drop per unit charge is 16.4 to 17.7 V. A conversion at the design
   voltage (15.36 V) does not explain the ratio.

### Load

9. 79% of the variance of log drain is between sessions. Session median power
   is near 15 to 21 W in six sessions and 29 to 37 W in six.
10. Excursions above 1.4 times the session median: 22 in 12.5 h. Duration:
    median 0.5 min, 90th percentile 2.7 min, maximum 11.7 min. They take 4% of
    discharge time. Calm stretches: median 7.7 min, 90th percentile 64 min.
11. During the capture all 12 threads were busy (load average about 30) at
    800 MHz under the `low-power` platform profile, and the draw was 17.7 W
    (s.d. 0.4 W). The profile limit set the draw. This suggests that the two
    session levels are platform profiles. The history cannot confirm it,
    because the profile was not recorded.

### Candidate estimators

All values are held-out mean absolute log error.

| Estimator | K=10 | K=20 | Rest |
| --- | --- | --- | --- |
| Measured drain, last 3 points | 9.8% | 12.7% | 11.5% |
| Measured drain, last 8 points | 10.7% | 12.7% | 12.0% |
| Power map on the 2-minute mean power | 10.7% | 14.2% | 12.7% |
| Ridge on power means over 1 to 40 min | 10.6% | 13.9% | 12.9% |
| Ridge on 20 features | 11.1% | 13.7% | 13.4% |
| Nearest 30 analogues | 12.4% | 16.2% | 16.0% |
| Boosted trees on 20 features, residual on measured drain | 8.4% | 8.8% | 11.8% |
| Two-state Markov chain fitted on pooled samples | 25.0% | 29.6% | 30.1% |

The 20 features are power means over six windows, two slopes, variation over
5 and 20 min, 10-minute maximum and minimum, session age, session mean, level,
voltage, hour of day, and measured drain over 3 and 8 points.

12. On a second origin set (12 or more steps of history) the deployed model's
    recorded predictions had error 9.7% for the rest of the session, measured
    drain over 3 points 9.8%, and a calibrated 480 s average 9.5%.
    Instantaneous power had 12.2%.
13. The boosted-tree gain over measured drain is +1.4 +- 0.6 points at K=10
    (9 of 12 sessions better), +3.9 +- 2.8 at K=20 (6 of 12; one session
    supplies most of it) and -0.2 +- 0.8 for the rest of the session. Without
    session age, session mean and hour of day the gain is +0.5 or less. Four
    other settings gave gains of +0.8 to +2.0 at K=10.
14. A ridge regression on the last 12 one-point drain intervals put weights
    0.28, 0.22, 0.14, 0.08, 0.05 on the newest five and about zero on the
    next five. It did not beat measured drain over 3 points.
15. The Markov chain result is a result for that implementation only. It
    thresholds pooled 30 s samples, so its dwell times (6 to 7 min) come from
    noise at the threshold, and it has no session level.
16. Replay of the episode at 30 s: measured drain over 3 points fell 33.7
    minutes in 33.5 elapsed (deployed model: 5.3). Its largest step between
    samples was 14 minutes. A least-squares slope over 5 points fell 26.5
    minutes with a largest step of 6.5.

17. Prototype of the first forecaster of alternative B: the baseline is a low
    quantile of power over a trailing window, plus the mean burst share of the
    training sessions, passed through the power map. Held-out error for the
    0.35 quantile over 20 minutes is 10.5%, 13.5% and 12.5% (K=10, K=20,
    rest), against 9.8%, 12.7% and 11.5% for measured drain over 3 points. The
    median over 20 minutes gives 12.5%, 15.4% and 14.1%. On the episode the
    0.35 quantile showed 102 to 141 minutes during the burst (measured drain:
    75 to 90), the steady value 6 minutes after the burst, a fall of 30.8
    minutes in 34.0 elapsed, and a largest step of 1.4 minutes. The baseline
    gives the required behaviour and no gain in mean accuracy.

18. Textbook models on 615 origins and 47 generated features (mean,
    deviation, minimum, maximum, lower quartile and slope of log power over 1,
    2, 5, 10, 20 and 40 minutes, trailing drain over 3, 5, 8 and 12 points,
    level, session age, hour). R 4.5 in the research container (`forecast`,
    `mgcv`, `nlme`, `stats`) and Python on rack (`scikit-learn`,
    `lightgbm`, `statsmodels`). Mean absolute log error at K=10, K=20, rest.

    | Model | Leave one session out | Forward in time |
    | --- | --- | --- |
    | Measured drain over 3 points | 9.8%, 12.7%, 11.5% | 12.0%, 16.1%, 14.2% |
    | ARIMA forecast of log power through the power map | 10.7%, 14.3%, 12.6% | not run |
    | LOESS on trailing drain and 5-minute power | 9.9%, 14.2%, 12.5% | 14.2%, 19.4%, 16.9% |
    | Gamma GLM, log link, 7 features | 10.5%, 13.8%, 12.5% | 14.6%, 21.9%, 18.0% |
    | Gamma GLM, log link, 47 features | 19.8%, 27.5%, 24.7% | 19.5%, 24.9%, 23.4% |
    | Elastic net, 47 features, penalty by grouped cross-validation | 10.2%, 13.8%, 12.3% | not complete |
    | Random forest, 47 features | 14.2%, 15.3%, 15.9% | not complete |
    | Random forest on the residual of measured drain | 9.5%, 10.8%, 12.3% | not complete |
    | Mixed model, session random intercept, population prediction | 28.3%, 35.2%, 35.0% | 28.7%, 30.4%, 33.7% |

    The forward split trains on the sessions before the test session, from the
    fifth session. The mixed model predicts a new session without an estimate
    of its session effect, so its row measures the between-session spread and
    is not a test of the model. Not complete: gradient boosting on the 47
    features, the forward split for the rack models, a mixed model with the
    session effect estimated from the session so far, and a GAM. A first run
    of this finding used window features that were all computed over the same
    window (a column name shadowed the loop variable in `textbook.R`); the
    table above is from the corrected features. Scripts: `textbook.R` in the
    run directory `analysis`, `trees2.py` on rack in
    `~/.cache/battery-runtime-forecast`.

## Survey

The surveys read the linked sources through search and extraction tools. Items
marked (unverified) come from summaries, not from the full text.

### Gauge semantics and battery physics

- ACPI `_BST` remaining capacity is an estimate, and firmware may average it
  ([ACPI 6.4 section 10](https://uefi.org/htmlspecs/ACPI_Spec_6_4_html/10_Power_Source_and_Power_Meter_Devices/Power_Source_and_Power_Meter_Devices.html),
  [battery.c](https://raw.githubusercontent.com/torvalds/linux/master/drivers/acpi/battery.c)).
- Smart Battery remaining capacity is a prediction at a reference rate.
  RunTimeToEmpty uses the present rate. AverageTimeToEmpty uses a one-minute
  rolling average ([SBData 1.1](https://sbs-forum.org/specs/sbdat110.pdf)).
- Impedance-tracking gauges compensate remaining capacity for load and
  recompute it on load and temperature changes
  ([SLUA450A](https://www.ti.com/lit/an/slua450a/slua450a.pdf),
  [BQ40Z50 manual](https://www.ti.com/lit/ug/sluucn4b/sluucn4b.pdf)). The gauge
  chip in this pack is not identified.
- UPower computes energy divided by the latest rate
  ([up-device-battery.c](https://gitlab.freedesktop.org/upower/upower/-/raw/master/src/up-device-battery.c)).
- KiBaM and the diffusion model need discharges to cutoff at several rates to
  fix their parameters; KiBaM error reached about 10% against a simulator
  ([Jongerden and Haverkort](https://ris.utwente.nl/ws/portalfiles/portal/6728809/IET-final-beta.pdf)).
  Experiments found no recovery effect in Li-ion cells
  ([Narayanaswamy 2016](https://eprints.lancs.ac.uk/id/eprint/79841/1/HH084_2016_TODAES_On_Battery_Recovery_Effect_in_Wireless_Sensor_Nodes.pdf)).
- An equivalent circuit gives under 0.4% runtime error on cells characterised
  in a laboratory
  ([Chen and Rincon-Mora](https://www.eng.auburn.edu/~vagrawal/COURSE/READING/LOWP/accurate_ele_battery_model_chen.pdf)).
  From these signals only a lumped resistance and one slow time constant are
  identifiable (inference).

### Power models from system telemetry

- PowerTOP fits base plus device terms to battery readings and keeps the
  samples ([learn.cpp](https://github.com/fenrus75/powertop/blob/master/src/parameters/learn.cpp)).
- Sesame fits a linear model on readings summed over 50 to 100 s and applies it
  at finer resolution; 95% accuracy at 1 Hz on a laptop with a 0.5 Hz gauge
  ([Dong and Zhong 2011](https://www.yecl.org/publications/dong11mobisys_sesame.pdf)).
- PowerBooter, DevScope and AppScope use per-component linear terms
  ([PowerBooter](https://ziyang.eecs.umich.edu/publications/zhang10oct.pdf),
  [AppScope](https://www.usenix.org/system/files/conference/atc12/atc12-final171.pdf)).
- SmartWatts fits one ridge regression per CPU frequency and refits on error
  ([paper](https://arxiv.org/pdf/2001.02505)).
- RAPL energy counters are mode 0400. A udev group rule or `CAP_PERFMON` grants
  read access ([powercap_sys.c](https://github.com/torvalds/linux/blob/master/drivers/powercap/powercap_sys.c),
  [Intel advisory](https://www.intel.com/content/www/us/en/developer/articles/technical/software-security-guidance/advisory-guidance/running-average-power-limit-energy-reporting.html)).
  This machine has package, core, uncore and psys domains.
- Readable without privilege here: `/proc/stat`, cpufreq, cpuidle times, i915
  RC6 residency and frequency, backlight, thermal zones, network and disk
  counters, `platform_profile`, process CPU time. The battery exposes no
  current or temperature.

### Runtime prediction and burst-robust statistics

- ChromeOS divides charge by a rolling mean of 5 current samples at 30 s; its
  documentation says estimates can move by an hour between updates
  ([battery notifications](https://chromium.googlesource.com/chromiumos/platform2/+/HEAD/power_manager/docs/battery_notifications.md)).
  Android uses mean time per level step
  ([BatteryStats.java](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/core/java/android/os/BatteryStats.java)).
  Windows uses the present rate. No system read separates a burst from a
  change of regime.
- With usage history from 51 users, boosted trees cut runtime error by more
  than 30 minutes against a level-only baseline ([Li et al. 2018](https://arxiv.org/pdf/1801.04069)).
- Bayesian online changepoint detection gives the current level but not what
  follows ([Adams and MacKay](https://arxiv.org/pdf/0710.3742)). Hidden
  semi-Markov models make the exit probability depend on time in state. For
  two states with exit rates q01 and q10, kappa = q01 + q10 and long-run mean
  power Pbar, the expected energy by time T is
  Pbar*T + (Pnow - Pbar)*(1 - exp(-kappa*T))/kappa (derivation by the survey).
- Lifetime under a Markov workload is a first-passage time
  ([Cloth et al. 2007](https://ris.utwente.nl/ws/files/5449567/clothl-battery.pdf)).
  Simulation of 2,000 paths took 26 to 52 ms in NumPy (survey's own test with
  invented rates). At the same 40 W reading, 5-minute bursts gave 1.81 h and
  2-hour regimes gave 1.16 h.
- Adaptive conformal inference gives long-run interval coverage online
  ([Gibbs and Candes](https://arxiv.org/pdf/2106.00170)).

### Forecasting models

- Pretrained models (Chronos, TimesFM, TiRex and others) lead public benchmarks
  ([GIFT-Eval results](https://huggingface.co/spaces/Salesforce/GIFT-Eval/tree/main/results)).
  The survey reports that Chronos-3 forecasts quantiles of a horizon sum
  directly ([model card](https://huggingface.co/amazon/chronos-3-tiny)) and
  that Theta is level with it on the 10 s tasks. No source tests laptop power.
  CPU latency for these models on this machine is not measured (unverified).
- The CPU torch wheel is 223 MB and the weights are 50 to 93 MB.
- Fine-tuning degraded short series by up to 52% in one study
  ([abstract](https://arxiv.org/abs/2607.04919)).
- Loss-weighted aggregation of a frozen model and an online ridge forecaster
  improved all five tested models ([AdapTS](https://arxiv.org/html/2502.12920v2)).

## Limits

- Twelve sessions give the session-level results a wide uncertainty. The
  1,958 awake samples support minute-scale results (burst duration, the power
  map).
- UPower keeps the history for a limited time. Nothing recorded system state
  before this study.
- No session reached shutdown, so the usable energy at cutoff is not measured.
- The surveys did not run any pretrained model.

## Open questions

1. Does the platform profile explain the session level? Record it and test.
2. What part of the draw does a component model explain when the CPU is not
   saturated?
3. Does a pretrained forecaster beat the regime model on held-out sessions on
   this machine, and at what CPU cost?
4. What is `energy_now` at shutdown?

## Alternatives

| | Design | Meets | Cost |
| --- | --- | --- | --- |
| A | Measured drain over the last 3 to 5 points | R1 | Small. Swings in a burst. Does not learn. |
| B | A: plus the power map of finding 6, a baseline level with burst excursions and dwell times learned from the complete history, and simulation to first passage with an interval | R1 to R4, R6 on gauge data | One script and its tests. No new privilege or dependency. |
| C | B: plus a 2 s recorder of gauge and system state kept without limit, a component power model, and loss-weighted aggregation of B, boosted trees and a pretrained forecaster, scored on realised energy at 15, 30 and 60 minutes | R1 to R8 | A persistent recorder. Optional 300 MB dependency. Optional RAPL grant. |

Recommendation: C, built in this order: recorder first, because system state
has no history and each day without it is lost; then B as the first forecaster;
then the other forecasters as the recorded data supports them. Aggregation
keeps the combined error near the best member, so a new member cannot make the
forecast worse for long.
