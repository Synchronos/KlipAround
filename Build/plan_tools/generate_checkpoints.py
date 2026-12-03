"""Generate review snapshots from the KlipAround Markdown plan format."""

import argparse
import re
import sys
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path

try:
    import yaml
    from markdown_it import MarkdownIt
except ImportError as exc:
    raise SystemExit(
        "Install planning dependencies with: python -m pip install -r "
        "Build/plan_tools/requirements.txt"
    ) from exc


REQUIREMENT = re.compile(r"^\*\*(REQ-\d{3,})\*\*:\s*(\S[\s\S]*)$")
TASK = re.compile(
    r"^\[([ xX])\] (T\d{3,}) \[(REQ-\d{3,}(?:, REQ-\d{3,})*)\] "
    r"\[Plan:(\d+\.\d+)\] (\S[\s\S]*)$"
)
PHASE = re.compile(r"^Phase (\d+):\s*(\S.*)$")
ITEM = re.compile(r"^\*\*(\d+)\.(\d+)\s+(.+?)\*\*")
WITHDRAWN = re.compile(r"^\[Withdrawn\](?:\s+(.*))?$", re.IGNORECASE | re.DOTALL)


@dataclass
class Requirement:
    id: str
    description: str
    withdrawn: bool


@dataclass
class Task:
    id: str
    item: str
    requirements: list[str]
    description: str
    completed: bool
    withdrawn: bool


@dataclass
class Item:
    id: str
    phase: str
    description: str


def description_and_withdrawal(text: str, label: str) -> tuple[str, bool]:
    description = " ".join(line.strip() for line in text.splitlines()).strip()
    match = WITHDRAWN.match(description)
    if match and not (match.group(1) or "").strip():
        raise ValueError(f"{label} is withdrawn without a reason.")
    return description, bool(match)


def parse_plan(text: str) -> tuple[dict[str, Requirement], dict[str, str], dict[str, Item], dict[str, Task]]:
    tokens = MarkdownIt().parse(text)
    lines = text.splitlines()
    for token in tokens:
        if token.type == "fence" and token.map:
            closing = re.fullmatch(r"\s*(?:>\s*)*([`~]+)\s*", lines[token.map[1] - 1])
            if (token.map[1] - token.map[0] < 2 or not closing
                    or closing.group(1)[0] != token.markup[0] or len(closing.group(1)) < len(token.markup)):
                raise ValueError(f"Unclosed code fence at line {token.map[0] + 1}.")
    requirements: dict[str, Requirement] = {}
    phases: dict[str, str] = {}
    items: dict[str, Item] = {}
    tasks: dict[str, Task] = {}
    seen_sections: set[str] = set()
    section = ""
    phase = None
    item_id = None
    index = 0

    while index < len(tokens):
        token = tokens[index]
        if token.type == "heading_open":
            title = tokens[index + 1].content.strip()
            if token.tag == "h2":
                section = title
                if title in {"Requirements", "Change plan"}:
                    if title in seen_sections:
                        raise ValueError(f"Duplicate {title} section.")
                    seen_sections.add(title)
                if title == "Requirement Mapping":
                    raise ValueError("Source plan already contains a Requirement Mapping section.")
                phase = item_id = None
            elif token.tag == "h3" and section == "Change plan":
                match = PHASE.match(title)
                phase = item_id = None
                if match:
                    phase = match.group(1)
                    if phase in phases:
                        raise ValueError(f"Duplicate phase {phase}.")
                    phases[phase] = match.group(2)
                elif title.startswith("Phase"):
                    raise ValueError(f"Malformed phase heading: {title}")
            index += 3
            continue

        if token.type == "paragraph_open" and token.level == 0:
            content = tokens[index + 1].content
            if section == "Change plan":
                match = ITEM.match(content)
                if match:
                    item_id = f"{match.group(1)}.{match.group(2)}"
                    if phase != match.group(1):
                        raise ValueError(f"Plan item {item_id} is outside its matching phase.")
                    if item_id in items:
                        raise ValueError(f"Duplicate plan item {item_id}.")
                    items[item_id] = Item(item_id, phase, match.group(3))
                elif re.match(r"^\*\*\d+\.", content):
                    raise ValueError(f"Malformed plan item: {content}")
            elif section == "Requirements" and re.search(r"\bREQ-\d+", content):
                raise ValueError("Malformed requirement: requirements must be list items.")

        if token.type == "list_item_open" and token.level == 1:
            end = index + 1
            depth = 1
            while end < len(tokens) and depth:
                if tokens[end].type == "list_item_open":
                    depth += 1
                elif tokens[end].type == "list_item_close":
                    depth -= 1
                end += 1
            entry = tokens[index:end]
            paragraphs = [part.content for part in entry if part.type == "inline"]
            content = paragraphs[0] if paragraphs else ""
            line = (token.map or [0])[0] + 1
            if section == "Requirements":
                match = REQUIREMENT.fullmatch(content)
                if not match or len(paragraphs) != 1:
                    raise ValueError(f"Malformed requirement at line {line}.")
                req_id = match.group(1)
                if req_id in requirements:
                    raise ValueError(f"Duplicate requirement {req_id}.")
                description, withdrawn = description_and_withdrawal(match.group(2), req_id)
                requirements[req_id] = Requirement(req_id, description, withdrawn)
            elif section == "Change plan":
                match = TASK.fullmatch(content)
                if match:
                    if len(paragraphs) != 1:
                        raise ValueError(f"Task at line {line} has unsupported nested content.")
                    task_id, refs, task_item = match.group(2), match.group(3).split(", "), match.group(4)
                    if task_id in tasks:
                        raise ValueError(f"Duplicate task {task_id}.")
                    if item_id is None or task_item != item_id:
                        raise ValueError(f"Task {task_id} must reference its preceding plan item.")
                    if len(refs) != len(set(refs)):
                        raise ValueError(f"Task {task_id} repeats a requirement reference.")
                    description, withdrawn = description_and_withdrawal(match.group(5), task_id)
                    tasks[task_id] = Task(task_id, item_id, refs, description, match.group(1).lower() == "x", withdrawn)
                elif re.match(r"^\[[ xX]\]|^(?:\[[^\]]*\]\s*)?T\d+", content):
                    raise ValueError(f"Malformed task at line {line}.")
            index = end
            continue
        index += 1

    if seen_sections != {"Requirements", "Change plan"} or not requirements or not items or not tasks:
        raise ValueError("Plan must contain Requirements, Change plan, numbered items, and tasks.")
    for task in tasks.values():
        for ref in task.requirements:
            if ref not in requirements:
                raise ValueError(f"Task {task.id} references undefined requirement {ref}.")
            if not task.withdrawn and requirements[ref].withdrawn:
                raise ValueError(f"Active task {task.id} references withdrawn requirement {ref}.")
    active_tasks = [task for task in tasks.values() if not task.withdrawn]
    active_requirements = [req for req in requirements.values() if not req.withdrawn]
    if not active_requirements or not active_tasks:
        raise ValueError("At least one active requirement and task are required.")
    for req in active_requirements:
        if not any(req.id in task.requirements for task in active_tasks):
            raise ValueError(f"Requirement {req.id} has no active task.")
    for item in items.values():
        if not any(task.item == item.id for task in tasks.values()):
            raise ValueError(f"Plan item {item.id} has no task.")
    return requirements, phases, items, tasks


def create_snapshot(plan_path: Path, output: Path, constitution: Path | None) -> None:
    plan_path = plan_path.resolve(strict=True)
    text = plan_path.read_text(encoding="utf-8-sig")
    constitution_text = constitution.read_bytes() if constitution else None
    requirements, phases, items, tasks = parse_plan(text)
    active_requirements = [req for req in requirements.values() if not req.withdrawn]
    active_tasks = [task for task in tasks.values() if not task.withdrawn]
    active_items = [item for item in items.values() if any(task.item == item.id for task in active_tasks)]
    withdrawn = any(req.withdrawn for req in requirements.values()) or any(task.withdrawn for task in tasks.values())

    table = [
        "## Requirement Mapping",
        "",
        "Generated from task references. Task IDs describe planned work, not implementation evidence.",
        "",
        "| REQ ID | Description | Plan Items | Implementation Evidence |",
        "| --- | --- | --- | --- |",
    ]
    spec_lines = [
        "# Derived requirements snapshot", "",
        "Extracted from the source plan for review; this is not a complete feature specification.",
        "", "## Requirements", "",
    ]
    requirement_mappings = []
    for req in active_requirements:
        related = [task for task in active_tasks if req.id in task.requirements]
        related_item_ids = list(dict.fromkeys(task.item for task in related))
        phase_ids = list(dict.fromkeys(items[item].phase for item in related_item_ids))
        description = req.description.replace("|", r"\|")
        table.append(f"| {req.id} | {description} | {', '.join(related_item_ids)} | "
                     f"{', '.join(task.id for task in related)} (planned) |")
        spec_lines.append(f"- **{req.id}**: {req.description}")
        requirement_mappings.append({
            "req_id": req.id,
            "req_description": req.description,
            "plan_mapping": {
                "phase": ", ".join(f"Phase-{phase_id}" for phase_id in phase_ids),
                "phase_name": ", ".join(phases[phase_id] for phase_id in phase_ids),
                "items": [{"item_id": item_id, "description": items[item_id].description}
                          for item_id in related_item_ids],
            },
            "notes": "Generated from task references; semantic review is required.",
        })

    generated = datetime.now(timezone.utc).date().isoformat()
    spec_checkpoint = {
        "metadata": {"generated": generated, "source_spec": "spec.md", "target_plan": "plan.md"},
        "summary": {"total_requirements": len(active_requirements), "covered_requirements": len(active_requirements),
                    "missing_requirements": 0, "coverage_percentage": 100.0},
        "requirements": requirement_mappings, "missing_requirements": [], "orphan_plan_items": [],
        "validation": {"passed": False, "errors": ["Quality gate has not been run."],
                       "warnings": ["ID coverage does not establish semantic coverage or implementation evidence."]},
    }
    phase_entries = []
    upstream = []
    for phase_id, phase_name in phases.items():
        phase_items = [item for item in active_items if item.phase == phase_id]
        if not phase_items:
            continue
        entries = []
        for item in phase_items:
            related = [task for task in active_tasks if task.item == item.id]
            refs = list(dict.fromkeys(ref for task in related for ref in task.requirements))
            entries.append({
                "item_id": item.id, "description": item.description,
                "tasks": [{"task_id": task.id, "description": task.description} for task in related],
                "notes": "",
            })
            upstream.append({"plan_item": item.id, "source_requirements": refs, "tasks": [task.id for task in related]})
        phase_entries.append({"phase_id": f"Phase-{phase_id}", "phase_name": phase_name, "items": entries})
    task_checkpoint = {
        "metadata": {"generated": generated, "source_plan": "plan.md", "target_tasks": "plan.md"},
        "summary": {"total_plan_items": len(active_items), "covered_plan_items": len(active_items),
                    "missing_plan_items": 0, "coverage_percentage": 100.0,
                    "total_tasks_generated": len(active_tasks), "orphan_tasks": 0},
        "phases": phase_entries, "missing_plan_items": [], "orphan_tasks": [], "upstream_trace": upstream,
        "validation": {"passed": False, "errors": ["Quality gate has not been run."],
                       "warnings": ["Task references do not establish implementation or test success."]},
    }
    if withdrawn:
        warning = "Withdrawn entries are excluded from mappings but remain in the copied plan; review external-gate compatibility."
        spec_checkpoint["validation"]["warnings"].append(warning)
        task_checkpoint["validation"]["warnings"].append(warning)
        print(f"Warning: {warning}", file=sys.stderr)

    notice = (f"> Generated snapshot of {plan_path}; relative links refer to the source plan's location. "
              "Not a quality-gate verdict.\n\n")
    output.mkdir()
    checkpoints = output / "checkpoints"
    checkpoints.mkdir()
    (output / "plan.md").write_text(notice + text.rstrip() + "\n\n" + "\n".join(table) + "\n", encoding="utf-8")
    (output / "spec.md").write_text("\n".join(spec_lines) + "\n", encoding="utf-8")
    for name, data in (("spec-to-plan.yaml", spec_checkpoint), ("plan-to-tasks.yaml", task_checkpoint)):
        (checkpoints / name).write_text(yaml.safe_dump(data, sort_keys=False, allow_unicode=True), encoding="utf-8")
    if constitution_text is not None:
        (output / "constitution.md").write_bytes(constitution_text)
    else:
        print("Warning: No constitution supplied; a full external quality gate may require one.", file=sys.stderr)
    print(f"Traceability snapshot: {output}")
    print("Warning: No quality gate was run; review mappings and input authority.", file=sys.stderr)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("plan", type=Path, help="authoritative Markdown plan")
    parser.add_argument("output", type=Path, help="new output directory (must not exist)")
    parser.add_argument("--constitution", type=Path, help="existing constitution to copy unchanged")
    args = parser.parse_args()
    try:
        create_snapshot(args.plan, args.output, args.constitution)
    except (OSError, UnicodeError, ValueError, yaml.YAMLError) as exc:
        parser.exit(2, f"error: {exc}\n")


if __name__ == "__main__":
    main()
