import json
import sys

from battery import battery


if __name__ == "__main__":
    device, info = battery()
    rows = device.GetHistory("charge", int(sys.argv[1]), 5000) if info else []
    print(json.dumps(sorted(rows)))
