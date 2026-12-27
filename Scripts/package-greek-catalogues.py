"""Write Greek-only catalogues to the app bundle, leaving the editorial files intact."""

import json
import os
from pathlib import Path


def greek_fields(record):
    for key in ("titleEnglish", "nameEnglish", "title_en"):
        record.pop(key, None)
    return record


def package(source, output):
    if source.resolve() == output.resolve() or source.name != output.name:
        raise ValueError(f"Invalid catalogue output {output}")
    with source.open(encoding="utf-8") as file:
        catalogue = json.load(file, object_hook=greek_fields)
    payload = json.dumps(catalogue, ensure_ascii=False, separators=(",", ":"), allow_nan=False)
    if json.loads(payload) != catalogue:
        raise ValueError(f"Cannot round-trip {source}")
    output.write_text(payload, encoding="utf-8")


if __name__ == "__main__":
    # Input 0 is this script. Subsequent inputs match the declared outputs in order.
    for index in range(int(os.environ["SCRIPT_OUTPUT_FILE_COUNT"])):
        package(Path(os.environ[f"SCRIPT_INPUT_FILE_{index + 1}"]),
                Path(os.environ[f"SCRIPT_OUTPUT_FILE_{index}"]))
