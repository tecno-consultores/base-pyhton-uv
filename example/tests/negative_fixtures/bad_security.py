"""Deliberately insecure fixture for Bandit negative verification (must fail)."""

import subprocess


def run_unsafe(expr: str) -> object:
    subprocess.run("ls -la", shell=True, check=False)
    return eval(expr)
