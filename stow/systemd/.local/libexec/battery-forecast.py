import hashlib
import json
import math
import os
import sqlite3
import time
from bisect import bisect_right
from pathlib import Path

import dbus


HORIZON = 600
MAX_GAP = 150
DAY = 86400


def features(level, fast, slow):
    return [1, fast / 10, slow / 10, level / 100, max(0, level - 75) / 25]


def dot(x, y):
    return sum(a * b for a, b in zip(x, y))


def initial():
    return dict(weights=[0, 7, 3, 0, 0],
                covariance=[[float(i == j) for i in range(5)] for j in range(5)],
                errors=[])


def learn(model, x, observed, residual):
    weights, covariance = model["weights"], model["covariance"]
    projection = [dot(row, x) for row in covariance]
    discount = 0.998
    gain = [v / (discount + dot(x, projection)) for v in projection]
    innovation = observed - dot(x, weights)
    model["weights"] = [w + k * innovation for w, k in zip(weights, gain)]
    model["covariance"] = [[(v - k * p) / discount for v, p in zip(row, projection)]
                           for row, k in zip(covariance, gain)]
    for i, row in enumerate(model["covariance"]):
        if row[i] > 10:
            factor = math.sqrt(10 / row[i])
            for j, other in enumerate(model["covariance"]):
                row[j] *= factor
                other[i] *= factor
    model["errors"] = (model["errors"] + [residual])[-300:]


def predict(model, x):
    recent = 7 * x[1] + 3 * x[2]
    return min(2 * recent, max(0.4 * recent, dot(model["weights"], x)))


def update(state, stamp, mode, level, watts, capacity):
    previous = state.get("last", [0, 0, 0])
    elapsed = stamp - previous[0]
    if elapsed <= 0:
        return None, []
    state["last"] = [stamp, mode, level]
    if mode not in (1, 2) or capacity <= 0 or not 0 <= level <= 100:
        state["pending"] = []
        state.pop("rates", None)
        return None, []
    sign = 1 if mode == 1 else -1
    model = state.setdefault(str(mode), initial())
    if mode != previous[1] or elapsed > MAX_GAP or sign * (level - previous[2]) < -1:
        state["pending"] = []
        state.pop("rates", None)
    scores = []
    pending = state.setdefault("pending", [])
    while pending and pending[0][0] + HORIZON <= stamp:
        origin, start, x, prediction, baseline = pending.pop(0)
        fraction = (origin + HORIZON - previous[0]) / elapsed
        actual = previous[2] + fraction * (level - previous[2])
        residual = actual - prediction
        learn(model, x, sign * (actual - start), residual)
        scores.append((actual, residual, actual - baseline, origin))
    if not 0 < watts < 300:
        return None, scores
    rate = watts * 100 * HORIZON / (3600 * capacity)
    fast, slow = state.get("rates", [rate, rate])
    fast = rate + (fast - rate) * 0.5 ** (elapsed / 90)
    slow = rate + (slow - rate) * 0.5 ** (elapsed / 480)
    state["rates"] = [fast, slow]
    x = features(level, fast, slow)
    delta = predict(model, x)
    forecast = min(100, max(0, level + sign * delta))
    baseline = min(100, max(0, level + sign * rate))
    pending.append([stamp, level, x, forecast, baseline])
    return (forecast, baseline, delta), scores


def projection(state, prediction):
    stamp, mode, level = state["last"]
    result = dict(stamp=stamp, mode=mode, minutes=0, forecast=[])
    if not prediction or (mode == 1 and level >= 99):
        return result
    model = state[str(mode)]
    errors = sorted(model["errors"])
    width = [errors[int((len(errors) - 1) * p)] for p in (0.1, 0.9)] if len(errors) >= 30 else [0, 0]
    result["interval"] = len(errors) >= 30
    result["forecast"] = [[stamp, level, level, level]]
    for minute in range(1, 11):
        fraction = minute / 10
        value = min(100, max(0, level + (1 if mode == 1 else -1) * prediction[2] * fraction))
        low, high = [min(100, max(0, value + e * fraction)) for e in width]
        result["forecast"].append([stamp + 60 * minute, value, low, high])
    if mode == 2:
        minutes = 10 * level / prediction[2]
        if 0 < minutes <= 1440:
            result["minutes"] = math.ceil(minutes)
    return result


def bootstrap(device):
    try:
        charge = sorted(device.GetHistory("charge", 7 * DAY, 50000))
        rates = sorted(device.GetHistory("rate", 7 * DAY, 50000))
    except dbus.DBusException:
        return
    times = [row[0] for row in rates]
    for stamp, level, mode in charge:
        i = bisect_right(times, stamp) - 1
        if i < 0 or stamp - times[i] > MAX_GAP or rates[i][2] != mode:
            yield int(stamp), 0, float(level), 0
        else:
            yield int(stamp), int(mode), float(level), float(rates[i][1])


def record(db, state, row, capacity, replay):
    stamp, mode, level, watts = row
    prediction, scores = update(state, *row, capacity)
    db.executemany("UPDATE readings SET actual=?, residual=?, baseline_error=? WHERE stamp=?", scores)
    values = prediction[:2] if prediction else (None, None)
    db.execute("INSERT OR IGNORE INTO readings(stamp,mode,level,watts,capacity,replay,predicted,baseline) "
               "VALUES(?,?,?,?,?,?,?,?)", (*row, capacity, replay, *values))
    return prediction


def timing(db, state):
    db.execute("CREATE TABLE IF NOT EXISTS timing(stamp INTEGER PRIMARY KEY, minutes, baseline, actual)")
    pending = state.setdefault("milestones", [])
    last, previous = state.get("cursor", [0, 0])
    for stamp, mode, level, predicted, watts, capacity in db.execute(
        "SELECT stamp,mode,level,predicted,watts,capacity FROM readings WHERE stamp>? ORDER BY stamp", (last,)
    ):
        if mode != 2 or stamp - last > MAX_GAP or level > previous + 1:
            pending.clear()
        remaining = []
        for origin, target, minutes in pending:
            if level <= target < previous:
                crossing = last + (stamp - last) * (previous - target) / (previous - level)
                actual = (crossing - origin) / 60
                db.execute("UPDATE timing SET actual=? WHERE stamp=?", (actual, origin))
            else:
                remaining.append([origin, target, minutes])
        pending = remaining
        if mode == 2 and level > 10 and predicted is not None and predicted < level:
            minutes = 100 / (level - predicted)
            db.execute("INSERT INTO timing VALUES(?,?,?,NULL)", (stamp, minutes, 6 * capacity / watts))
            pending.append([stamp, level - 10, minutes])
        last, previous = stamp, level
    state.update(cursor=[last, previous], milestones=pending)


def sample(db, device, live, capacity):
    db.execute("CREATE TABLE IF NOT EXISTS readings(stamp INTEGER PRIMARY KEY,mode,level,watts,capacity,"
               "replay,predicted,baseline,actual,residual,baseline_error)")
    db.execute("CREATE INDEX IF NOT EXISTS errors ON readings(mode,replay,stamp) WHERE residual IS NOT NULL")
    db.execute("CREATE TABLE IF NOT EXISTS model(id INTEGER PRIMARY KEY, state)")
    saved = db.execute("SELECT state FROM model WHERE id=1").fetchone()
    state = json.loads(saved[0]) if saved else {}
    if not saved and capacity > 0:
        for row in bootstrap(device):
            if row[0] < live[0]:
                record(db, state, row, capacity, 1)
    prediction = record(db, state, live, capacity, 0)
    timing(db, state)
    db.execute("INSERT OR REPLACE INTO model VALUES(1,?)", (json.dumps(state),))
    db.execute("DELETE FROM readings WHERE stamp < ?", (live[0] - 90 * DAY,))
    db.execute("DELETE FROM timing WHERE stamp < ?", (live[0] - 90 * DAY,))
    result = projection(state, prediction)
    for source, name in enumerate(("live", "replay")):
        count, mae, baseline, last = db.execute(
            "SELECT count(*),avg(abs(residual)),avg(abs(baseline_error)),max(stamp) FROM readings "
            "WHERE mode=? AND replay=? AND residual IS NOT NULL AND stamp>=?",
            (live[1], source, live[0] - 30 * DAY)).fetchone()
        if count:
            error = db.execute("SELECT residual FROM readings WHERE stamp=?", (last,)).fetchone()[0]
            result[name] = dict(count=count, mae=mae, baseline=baseline, error=error)
    if live[1] == 2:
        for replay in (0, 1):
            count, error, baseline = db.execute(
                "SELECT count(*),avg(abs(t.actual-t.minutes)),avg(abs(t.actual-t.baseline)) "
                "FROM timing t JOIN readings r USING(stamp) WHERE t.actual IS NOT NULL "
                "AND r.replay=? AND t.stamp>=?", (replay, live[0] - 30 * DAY)).fetchone()
            if count:
                result["timing"] = dict(count=count, mae=error, baseline=baseline, replay=replay)
                break
    return result


def battery():
    bus = dbus.SystemBus()
    name = "org.freedesktop.UPower"
    manager = dbus.Interface(bus.get_object(name, "/org/freedesktop/UPower"), name)
    for path in manager.EnumerateDevices():
        device = bus.get_object(name, path)
        info = dbus.Interface(device, "org.freedesktop.DBus.Properties").GetAll(name + ".Device")
        if info["Type"] == 2 and info["PowerSupply"] and info["IsPresent"]:
            return dbus.Interface(device, name + ".Device"), info
    return None, None


def collect(directory):
    device, info = battery()
    if not info:
        return {}
    capacity = float(info["EnergyFull"] - info["EnergyEmpty"])
    level = 100 * (info["Energy"] - info["EnergyEmpty"]) / capacity if capacity else 0
    live = (int(time.time()), int(info["State"]), min(100, max(0, level)), float(info["EnergyRate"]))
    identity = "|".join(info[k] for k in ("Vendor", "Model", "Serial", "NativePath"))
    key = hashlib.sha256(identity.encode()).hexdigest()[:16]
    with sqlite3.connect(directory / f"battery-{key}.sqlite3") as db:
        result = sample(db, device, live, capacity)
    try:
        result["history"] = sorted(device.GetHistory("charge", DAY, 5000))
    except dbus.DBusException:
        result["history"] = []
    return result


def main():
    os.umask(0o077)
    directory = Path.home() / ".local/state/quickshell"
    directory.mkdir(parents=True, exist_ok=True)
    payload = json.dumps(collect(directory), allow_nan=False, separators=(",", ":"))
    snapshot = directory / "battery-forecast.json"
    temporary = snapshot.with_suffix(".tmp")
    temporary.write_text(payload)
    temporary.replace(snapshot)


if __name__ == "__main__":
    main()
