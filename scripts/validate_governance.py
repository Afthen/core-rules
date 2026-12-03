#!/usr/bin/env python3
"""Dependency-free structural regression checks for core-rules governance."""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    file = ROOT / path
    assert file.is_file(), f"Required file is missing: {path}"
    return file.read_text(encoding="utf-8")


def require(condition: bool, message: str) -> None:
    if not condition:
        raise AssertionError(message)


def main() -> int:
    core = read("CORE_RULES.md")
    readme = read("README.md")
    agents = read("templates/AGENTS.md")
    dashboard = read("templates/DASHBOARD_README.md")
    master = read("templates/MASTER_PLAN_ISSUE.md")
    dash_workflow = read("templates/update-dashboard.yml")
    bootstrap = read(".github/workflows/bootstrap-repo.yml")
    sync = read(".github/workflows/sync-rules.yml")
    runner = read(".github/workflows/runner-smoke-test.yml")
    validation = read(".github/workflows/governance-validation.yml")
    repos = read("repos.txt")
    require("Concrete external project owner/name identifiers belong only in `repos.txt`" in readme,
            "README must document the external identifier boundary.")

    # Concrete external project identifiers belong only in the operational registry.
    registered_targets = []
    for raw in repos.splitlines():
        line = raw.split("#", 1)[0].strip()
        if line:
            registered_targets.append(line.split()[0])
    for path in ROOT.rglob("*"):
        if not path.is_file() or path.relative_to(ROOT).as_posix() == "repos.txt":
            continue
        if ".git" in path.parts:
            continue
        try:
            content = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue
        for target in registered_targets:
            require(target not in content,
                    f"External target {target} is hard-coded outside repos.txt: {path.relative_to(ROOT)}")

    for invariant in range(1, 9):
        require(f"I-{invariant:02d}" in core, f"Missing foundational invariant I-{invariant:02d}")

    for phrase in (
        "Two-tier Issue separation",
        "body-only, zero comments",
        "Never post comments on a Master Plan issue",
        "Re-fetch the latest Master Plan issue body immediately before editing",
        "edit the latest canonical agent-authored comment in place",
        "Preserve these in the issue's decision/failure ledger",
    ):
        require(phrase.lower() in core.lower(), f"Core issue protocol missing: {phrase}")

    require("[MASTER PLAN]" in agents and "body-only, zero comments" in agents,
            "AGENTS template must define the body-only Master Plan authority.")
    require("Never comment on a `[MASTER PLAN]` issue" in agents,
            "AGENTS template must prohibit Master Plan comments.")
    require("canonical agent-authored comment in place" in agents,
            "AGENTS template must define in-place correspondence updates.")

    require("<!-- MASTER PLAN INVARIANT:" in master,
            "Master Plan template must carry its body-only warning.")
    require("Do NOT post comments on this issue" in master,
            "Master Plan template must explicitly prohibit comments.")
    require("canonical status comment" not in master.lower(),
            "Master Plan template must not invite status comments.")

    require("See [GitHub Issues]" in dashboard and "Live Mission Dashboard" in dashboard,
            "Dashboard template must be a static signpost.")
    require("Current State" not in dashboard and "Active Plan Tree" not in dashboard,
            "Static signpost must not duplicate live issue state.")

    for token in ("issues:", "pull_request:", "workflow_dispatch:", "agent-ops", "gh issue list", "gh pr list"):
        require(token in dash_workflow, f"Dashboard workflow template missing {token}.")
    require("Never" not in dash_workflow or "DO NOT EDIT MANUALLY" in dash_workflow,
            "Dashboard output must be clearly marked as generated.")

    require("install_ops_workflow" in bootstrap,
            "Bootstrap must define installation of the dashboard workflow.")
    require("templates/update-dashboard.yml" in bootstrap,
            "Bootstrap must copy the dashboard workflow template.")
    require("CREATE_OPS" in bootstrap and "agent-ops" in bootstrap,
            "Bootstrap must gate dashboard branch creation on create_agent_ops.")

    entries = []
    for raw in repos.splitlines():
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        parts = line.split()
        require(len(parts) in (1, 2), f"Invalid repos.txt entry: {line}")
        require(re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", parts[0]) is not None,
                f"Invalid owner/repo entry: {parts[0]}")
        require(len(parts) == 1 or parts[1] == "auto-merge",
                f"Invalid sync mode: {line}")
        entries.append(parts[0])
    require(bool(entries), "repos.txt must register at least one project repository.")
    require(not any("your-username" in item.lower() for item in entries),
            "repos.txt must not contain template placeholder owners.")

    require("CORE_RULES.md" in sync and "repos.txt" in sync,
            "Rules sync must react to both rule changes and repository registry changes.")
    require("paths:" in sync and "repos.txt" in sync,
            "Repository registry edits must trigger synchronization.")
    require("self-hosted" in runner and "Windows" in runner and "X64" in runner,
            "Runner smoke test must target the registered Windows x64 runner.")
    require("workflow_dispatch:" in runner and "pull_request:" in runner and "push:" in runner,
            "Runner smoke test must retain automatic and manual triggers.")
    require("python" not in runner.lower(),
            "Runner readiness must not depend on user-profile Python.")

    require("scripts/validate_governance.py" in validation,
            "Governance validation workflow must execute this regression suite.")
    require("pull_request:" in validation and "push:" in validation,
            "Governance validation must run automatically on PRs and pushes.")

    print(f"Governance validation passed: {len(entries)} registered repositories; I-01..I-08; issue protocol; templates; workflow wiring.")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except AssertionError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
