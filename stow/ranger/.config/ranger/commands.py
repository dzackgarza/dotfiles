from datetime import datetime
from pathlib import Path

from ranger.api.commands import Command


class newcmd(Command):
    def execute(self):
        timestamp = datetime.now().strftime("%Y-%m-%d-%H-%M-%S")
        with Path(f"{timestamp}.md").open("a") as note:
            note.write(f"# {timestamp}")
