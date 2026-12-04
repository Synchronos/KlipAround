"""Regression tests for the planning checkpoint generator."""

import hashlib
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime, timezone
from pathlib import Path

import yaml


SCRIPT = Path(__file__).with_name("generate_checkpoints.py")
FIXTURE = """\
# Plan
## Requirements
- **REQ-001**: Preserve the operator's input | value.
- **REQ-002**: Verify the output.
  Include continuation text.
## Change plan
### Phase 1: Work
**1.1 - Implement**
- [ ] T001 [REQ-001, REQ-002] [Plan:1.1] Implement the behavior.
- [x] T002 [REQ-002] [Plan:1.1] Verify it.
```
### Phase 9: Not a phase
**9.1 - Not an item**
- [ ] T999 [REQ-999] [Plan:9.1] Not a task.
```
## Validation and evidence
Not run.
"""


class CheckpointTests(unittest.TestCase):
    """Exercise snapshot generation, validation, and provenance."""

    def setUp(self):
        """Create an isolated source plan and output location."""
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.source = self.root / "source.md"
        self.output = self.root / "snapshot"
        self.source.write_text(FIXTURE, encoding="utf-8")

    def run_generator(self, *args: str) -> subprocess.CompletedProcess[str]:
        """Run the generator against the test plan with optional arguments."""
        return subprocess.run(
            [sys.executable, str(SCRIPT), str(self.source), str(self.output), *args],
            text=True,
            capture_output=True,
            check=False,
        )

    def test_round_trip_mappings_and_gate_status(self):
        """Generate traceability mappings without claiming a passed gate."""
        result = self.run_generator()
        self.assertEqual(result.returncode, 0, result.stderr)
        source = (self.output / "spec.md").read_text(encoding="utf-8")
        plan = (self.output / "plan.md").read_text(encoding="utf-8")
        spec = yaml.safe_load((self.output / "checkpoints" / "spec-to-plan.yaml").read_text(encoding="utf-8"))
        tasks = yaml.safe_load((self.output / "checkpoints" / "plan-to-tasks.yaml").read_text(encoding="utf-8"))
        self.assertIn("Verify the output. Include continuation text.", source)
        self.assertIn("operator's input \\| value.", plan)
        self.assertEqual(spec["summary"]["total_requirements"], 2)
        self.assertEqual(tasks["summary"]["total_tasks_generated"], 2)
        self.assertEqual(tasks["upstream_trace"][0]["source_requirements"], ["REQ-001", "REQ-002"])
        self.assertFalse(spec["validation"]["passed"])
        self.assertFalse(tasks["validation"]["passed"])
        self.assertFalse((self.output / "constitution.md").exists())

    def test_copies_explicit_constitution_without_ratification(self):
        """Copy an explicitly supplied constitution without modifying it."""
        constitution = self.root / "constitution.md"
        constitution.write_text("Draft, not ratified.", encoding="utf-8")
        result = self.run_generator("--constitution", str(constitution))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.output / "constitution.md").read_text(encoding="utf-8"), "Draft, not ratified.")

    def test_provenance_hashes_exact_source_bytes_and_is_portable(self):
        """Record exact source-byte provenance without exposing private paths."""
        source_bytes = b"\xef\xbb\xbf" + FIXTURE.replace("\n", "\r\n").encode("utf-8")
        self.source.write_bytes(source_bytes)
        result = self.run_generator()
        self.assertEqual(result.returncode, 0, result.stderr)
        expected_hash = hashlib.sha256(source_bytes).hexdigest()
        review = (self.output / "review.md").read_text(encoding="utf-8")
        plan = (self.output / "plan.md").read_text(encoding="utf-8")
        plan_bytes = (self.output / "plan.md").read_bytes()
        self.assertNotIn(b"\r", plan_bytes.replace(b"\r\n", b"\n"))
        self.assertIn(expected_hash, review)
        self.assertIn("Review status: pending", review)
        self.assertIn("[source.md](../source.md)", review)
        self.assertNotIn(str(self.root), review + plan)
        for name in ("spec-to-plan.yaml", "plan-to-tasks.yaml"):
            checkpoint = yaml.safe_load((self.output / "checkpoints" / name).read_text(encoding="utf-8"))
            metadata = checkpoint["metadata"]
            self.assertEqual(metadata["source_plan_sha256"], expected_hash)
            timestamp = datetime.fromisoformat(metadata["generated_utc"].replace("Z", "+00:00"))
            self.assertEqual(timestamp.utcoffset(), timezone.utc.utcoffset(timestamp))
            self.assertIn(metadata["generated_utc"], review)
            self.assertFalse(checkpoint["validation"]["passed"])

    def test_external_source_does_not_expose_absolute_path(self):
        """Identify external source plans by name and hash, not private path."""
        source_dir = self.root / "source-dir"
        source_dir.mkdir()
        self.source = source_dir / "source.md"
        self.source.write_text(FIXTURE, encoding="utf-8")
        other = self.root / "other"
        other.mkdir()
        self.output = other / "snapshot"
        result = self.run_generator()
        self.assertEqual(result.returncode, 0, result.stderr)
        review = (self.output / "review.md").read_text(encoding="utf-8")
        self.assertIn("locate the original by its SHA-256", review)
        self.assertNotIn(str(self.root), review)

    def test_malformed_requirement_fails_instead_of_reporting_coverage(self):
        """Reject malformed requirement entries before creating output."""
        self.source.write_text(FIXTURE.replace("- **REQ-002**:", "- REQ-002:"), encoding="utf-8")
        result = self.run_generator()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Malformed requirement", result.stderr)
        self.assertFalse(self.output.exists())

    def test_unclosed_fence_cannot_hide_work(self):
        """Reject an unclosed code fence that could hide plan entries."""
        document = FIXTURE.split("- [x] T002", 1)[0] + "```\n- [x] T002 [REQ-002] [Plan:1.1] Hidden.\n"
        self.source.write_text(document, encoding="utf-8")
        result = self.run_generator()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Unclosed", result.stderr)
        self.assertFalse(self.output.exists())

    def test_invalid_references_and_duplicate_ids_fail_before_writing(self):
        """Reject invalid references, duplicate IDs, and malformed tasks."""
        cases = [
            (FIXTURE.replace("REQ-001, REQ-002", "REQ-001, REQ-999"), "undefined"),
            (FIXTURE.replace("T002 [REQ-002]", "T001 [REQ-002]"), "Duplicate task"),
            (FIXTURE.replace("[Plan:1.1] Verify it.", "[Plan:1.2] Verify it."), "plan item"),
            (FIXTURE.replace("REQ-001, REQ-002", "REQ-002"), "no active task"),
            (FIXTURE.replace("- [x] T002", "- T002"), "Malformed task"),
            (FIXTURE.replace("- [x] T002", "- [!] T002"), "Malformed task"),
        ]
        for document, message in cases:
            with self.subTest(message=message):
                self.source.write_text(document, encoding="utf-8")
                result = self.run_generator()
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(message, result.stderr)
                self.assertFalse(self.output.exists())

    def test_retired_only_plan_item_is_excluded_from_active_mappings(self):
                """Keep retired plan items in the copy but exclude them from mappings."""
                document = FIXTURE.replace(
                    "- [x] T002 [REQ-002] [Plan:1.1] Verify it.",
                    "\n**1.2 - Retired**\n\n- [ ] T002 [REQ-002] [Plan:1.2] [Withdrawn] Superseded.",
                )
                self.source.write_text(document, encoding="utf-8")
                result = self.run_generator()
                self.assertEqual(result.returncode, 0, result.stderr)
                tasks = yaml.safe_load((self.output / "checkpoints" / "plan-to-tasks.yaml").read_text(encoding="utf-8"))
                self.assertEqual([item["plan_item"] for item in tasks["upstream_trace"]], ["1.1"])
                self.assertIn("1.2 - Retired", (self.output / "plan.md").read_text(encoding="utf-8"))

    def test_withdrawn_entries_preserve_history_but_do_not_count_as_active(self):
        """Preserve withdrawn entries while excluding them from active mappings."""
        document = FIXTURE.replace(
            "- **REQ-002**: Verify the output.\n  Include continuation text.",
            "- **REQ-002**: [Withdrawn] No longer needed.",
        ).replace(
            "T001 [REQ-001, REQ-002]", "T001 [REQ-001]"
        ).replace(
            "[Plan:1.1] Verify it.", "[Plan:1.1] [Withdrawn] Superseded."
        )
        self.source.write_text(document, encoding="utf-8")
        result = self.run_generator()
        self.assertEqual(result.returncode, 0, result.stderr)
        spec = yaml.safe_load((self.output / "checkpoints" / "spec-to-plan.yaml").read_text(encoding="utf-8"))
        tasks = yaml.safe_load((self.output / "checkpoints" / "plan-to-tasks.yaml").read_text(encoding="utf-8"))
        self.assertEqual([item["req_id"] for item in spec["requirements"]], ["REQ-001"])
        self.assertEqual(tasks["summary"]["total_tasks_generated"], 1)
        self.assertIn("REQ-002", (self.output / "plan.md").read_text(encoding="utf-8"))
        self.assertIn("withdrawn", result.stderr.lower())

    def test_active_task_cannot_reference_withdrawn_requirement(self):
        """Reject active tasks that reference withdrawn requirements."""
        self.source.write_text(FIXTURE.replace("Verify the output.", "[Withdrawn] No longer needed."), encoding="utf-8")
        result = self.run_generator()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("withdrawn requirement", result.stderr)
        self.assertFalse(self.output.exists())

    def test_withdrawal_requires_reason(self):
        """Reject withdrawals that do not provide a reason."""
        self.source.write_text(FIXTURE.replace("Verify the output.\n  Include continuation text.", "[Withdrawn]"), encoding="utf-8")
        result = self.run_generator()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("reason", result.stderr)
        self.assertFalse(self.output.exists())

    def test_refuses_to_overwrite_an_existing_directory(self):
        """Preserve existing output rather than overwriting a snapshot."""
        self.output.mkdir()
        sentinel = self.output / "plan.md"
        sentinel.write_text("keep", encoding="utf-8")
        result = self.run_generator()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(sentinel.read_text(encoding="utf-8"), "keep")


if __name__ == "__main__":
    unittest.main()
