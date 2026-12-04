#!/usr/bin/env python3
"""Grow the clinical extract for load testing.

Two choices shape the output. The dimension tables are copied once: the brief
puts the client at forty-odd thousand patients and a few hundred providers, so
growth belongs in visits per patient rather than in the patient panel, and more
visits per patient is what stresses distinct-patient counts and readmission
joins. Every grown copy reuses the source rows with a fixed id offset, so each
defect in the sample (orphaned encounter references, duplicate billing rows,
negative charges, department_id empty before the system upgrade) reappears
unchanged at scale.

The output is deterministic by construction: there is no random number
generator and so no seed. Copy k of every source row gets the same values with
its ids shifted by k times the offset, so the same factor always produces
byte-identical CSVs.

Writes <out>/data/*.csv with the source headers and column order.
"""

from __future__ import annotations

import argparse
import csv
import pathlib
import shutil
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE_DIR = ROOT / "M04_Resources" / "data"

ID_OFFSETS = {
    "encounters": 20_000_000,
    "diagnoses": 50_000_000,
    "procedures": 50_000_000,
    "billing": 30_000_000,
}
# Children must move their encounter_id by the parent's offset, not their own,
# or every copy after the first points at an encounter that does not exist and
# the scaled extract gains orphans the source never had.
ENCOUNTER_OFFSET = ID_OFFSETS["encounters"]
DIMENSIONS = ("specialties", "departments", "providers", "patients")


def count_data_rows(path: pathlib.Path) -> int:
    with path.open(encoding="utf-8") as fh:
        return sum(1 for _ in fh) - 1


def shift_row(
    row: list[str], own_shift: int, encounter_shift: int, encounter_index: int | None
) -> list[str]:
    shifted = list(row)
    if shifted[0]:
        shifted[0] = str(int(shifted[0]) + own_shift)
    # Index 0 means the row is an encounter: its own id was shifted above.
    if encounter_index is not None and encounter_index != 0 and shifted[encounter_index]:
        shifted[encounter_index] = str(int(shifted[encounter_index]) + encounter_shift)
    return shifted


def grow(source: pathlib.Path, destination: pathlib.Path, factor: int, id_offset: int) -> int:
    rows = 0
    for copy_index in range(factor):
        shift = copy_index * id_offset
        with source.open(newline="", encoding="utf-8") as reader_fh, destination.open(
            "w" if copy_index == 0 else "a", newline="", encoding="utf-8"
        ) as writer_fh:
            reader = csv.reader(reader_fh)
            header = next(reader)
            encounter_index = header.index("encounter_id") if "encounter_id" in header else None
            writer = csv.writer(writer_fh, lineterminator="\n")
            if copy_index == 0:
                writer.writerow(header)
            encounter_shift = copy_index * ENCOUNTER_OFFSET
            for row in reader:
                writer.writerow(shift_row(row, shift, encounter_shift, encounter_index))
                rows += 1
    return rows


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--factor", type=int, required=True, help="copies of each encounter and its children")
    parser.add_argument("--out", type=pathlib.Path, required=True, help="output directory, e.g. scaled/factor_4")
    args = parser.parse_args()

    if args.factor < 1:
        parser.error("--factor must be at least 1")

    data_out = args.out / "data"
    data_out.mkdir(parents=True, exist_ok=True)

    written = {}
    for table in DIMENSIONS:
        shutil.copyfile(SOURCE_DIR / f"{table}.csv", data_out / f"{table}.csv")
        written[table] = count_data_rows(data_out / f"{table}.csv")

    for table, offset in ID_OFFSETS.items():
        written[table] = grow(SOURCE_DIR / f"{table}.csv", data_out / f"{table}.csv", args.factor, offset)

    print(f"factor {args.factor} -> {args.out}")
    for table in DIMENSIONS + tuple(ID_OFFSETS):
        print(f"  {table:12s} {written[table]:>9,d} rows")
    return 0


if __name__ == "__main__":
    sys.exit(main())
