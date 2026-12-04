#!/usr/bin/env python3
"""Time the report queries at one scale and record the numbers.

Method matches the brief: one cold run and the median of several warm runs per
query. Cold here means the first execution after restarting the database
instance, so PostgreSQL starts with empty shared buffers; the host file cache is
not flushed, which is recorded as a limitation rather than approximated. Warm
runs are consecutive executions in one session, so connection setup is not part
of the number.

Writes results/measurements/<label>.csv and refreshes environment.txt.
"""

from __future__ import annotations

import argparse
import csv
import pathlib
import re
import statistics
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
# psql appends "(00:01.234)" once a timing passes a second, so the line is
# not anchored at the end.
TIME_RE = re.compile(r"^Time: ([\d.]+) ms", re.MULTILINE)


def read_env() -> dict[str, str]:
    env = {}
    for line in (ROOT / ".env").read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        env[key.strip()] = value.strip()
    return env


def docker(*args: str, stdin: str | None = None) -> subprocess.CompletedProcess:
    return subprocess.run(
        ["docker", "compose", "exec", "-T", "db", *args],
        cwd=ROOT,
        input=stdin,
        capture_output=True,
        text=True,
    )


def psql(env: dict[str, str], database: str, script: str) -> subprocess.CompletedProcess:
    result = docker(
        "psql",
        "-U", env["POSTGRES_USER"],
        "-d", database,
        "-v", "ON_ERROR_STOP=1",
        "-f", "-",
        stdin=script,
    )
    if result.returncode != 0:
        raise SystemExit(f"psql failed on {database}:\n{result.stderr}")
    return result


def timings(output: str) -> list[float]:
    return [float(value) for value in TIME_RE.findall(output)]


def restart_database(env: dict[str, str]) -> None:
    subprocess.run(["docker", "compose", "restart", "db"], cwd=ROOT, check=True, capture_output=True)
    deadline = time.time() + 120
    while time.time() < deadline:
        probe = docker("pg_isready", "-U", env["POSTGRES_USER"], "-d", env["POSTGRES_DB"])
        if probe.returncode == 0:
            return
        time.sleep(1)
    raise SystemExit("database did not become ready after restart")


def write_environment(env: dict[str, str], database: str, destination: pathlib.Path) -> None:
    settings = psql(
        env,
        database,
        "SHOW server_version;\nSHOW shared_buffers;\nSHOW work_mem;\n"
        "SHOW effective_cache_size;\nSHOW max_parallel_workers_per_gather;\n"
        "SHOW random_page_cost;\n",
    ).stdout
    docker_info = subprocess.run(
        ["docker", "info", "--format", "cpus={{.NCPU}} memory={{.MemTotal}}"],
        capture_output=True,
        text=True,
    ).stdout.strip()
    python_version = sys.version.split()[0]
    destination.write_text(
        "server: the one PostgreSQL container in docker-compose.yml. The sample,\n"
        "4x and 12x databases all run in it and the settings below are\n"
        "instance-wide, so they apply to every timing in results/measurements/.\n"
        f"last written by a run against: {database}\n"
        f"python: {python_version}\n"
        f"{docker_info}\n\n{settings}",
        encoding="utf-8",
        newline="\n",
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--label", required=True, help="scale label, e.g. factor_4")
    parser.add_argument("--database", required=True)
    parser.add_argument("--sql-dir", default="sql/10_baseline")
    parser.add_argument("--runs", type=int, default=5, help="warm runs per query")
    parser.add_argument("--skip-cold", action="store_true")
    args = parser.parse_args()

    env = read_env()
    queries = sorted((ROOT / args.sql_dir).glob("*.sql"))
    if not queries:
        raise SystemExit(f"no queries in {args.sql_dir}")

    out_dir = ROOT / "results" / "measurements"
    out_dir.mkdir(parents=True, exist_ok=True)
    write_environment(env, args.database, out_dir / "environment.txt")

    rows = []
    for query in queries:
        sql = query.read_text(encoding="utf-8")

        cold_ms = None
        if not args.skip_cold:
            print(f"{query.stem}: restarting for the cold run", flush=True)
            restart_database(env)
            cold = timings(psql(env, args.database, "\\timing on\n\\o /dev/null\n" + sql).stdout)
            if not cold:
                raise SystemExit(f"no timing captured for cold run of {query.stem}")
            cold_ms = cold[-1]

        warm_script = "\\timing on\n\\o /dev/null\n" + "\n".join([sql] * args.runs)
        warm = timings(psql(env, args.database, warm_script).stdout)
        if len(warm) != args.runs:
            raise SystemExit(f"expected {args.runs} warm timings for {query.stem}, got {len(warm)}")

        rows.append(
            {
                "query": query.stem,
                "cold_ms": "" if cold_ms is None else f"{cold_ms:.1f}",
                "median_warm_ms": f"{statistics.median(warm):.1f}",
                "min_warm_ms": f"{min(warm):.1f}",
                "max_warm_ms": f"{max(warm):.1f}",
                "warm_runs": args.runs,
            }
        )
        print(f"{query.stem}: cold={rows[-1]['cold_ms']} ms median_warm={rows[-1]['median_warm_ms']} ms", flush=True)

    destination = out_dir / f"{args.label}.csv"
    with destination.open("w", newline="", encoding="utf-8") as fh:
        writer = csv.DictWriter(fh, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)

    print(f"wrote {destination.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
