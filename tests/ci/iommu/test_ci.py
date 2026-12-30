"""Failure handling/identity tests; never claim these validate RTL."""
import contextlib
import hashlib
import io
import os
from pathlib import Path
import subprocess
import sys
import tarfile
import tempfile
import time
import unittest
from unittest import mock
import urllib.error

from assets import check_asset_access, extract, get_asset, verify
from build import resolve_dependency, runtime_env, verify_bundle
from ci import all_cases, check_runtime_output, collect, report, select_cases
from common import run_logged, sha256, simulator_environment, write_json
from linux_case import check_boot_uart, check_uart, normalize_console


class HarnessTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.work = Path(self.temporary.name)
        self.addCleanup(self.temporary.cleanup)
        self.pipeline = {"run_id": "current", "source": {"commit": "test"},
                         "dependencies": {}, "selected": ["picker-runtime"], "cases": all_cases()}

    def valid_result(self):
        output = self.work / "results/picker-runtime"
        output.mkdir(parents=True)
        log = output / "driver.log"
        log.write_text("IOMMU_CI_PASS:picker-runtime:nonce\n")
        result = {"id": "picker-runtime", "run_id": "current", "source": self.pipeline["source"],
                  "nonce": "nonce", "status": "PASS", "duration": 1,
                  "evidence": {"driver.log": sha256(log)}}
        write_json(output / "result.json", result)
        return output, result

    def dependency_repository(self):
        remote = self.work / "qemu-remote"
        subprocess.run(["git", "init", "-q", str(remote)], check=True)
        return remote

    def commit_dependency(self, remote):
        subprocess.run(["git", "-C", str(remote), "-c", "user.name=CI Test",
                        "-c", "user.email=ci@example.invalid", "-c", "commit.gpgsign=false",
                        "commit", "-q", "--allow-empty", "-m", "advance devel"], check=True)
        commit = subprocess.check_output(["git", "-C", str(remote), "rev-parse", "HEAD"], text=True).strip()
        subprocess.run(["git", "-C", str(remote), "update-ref", "refs/heads/devel", commit], check=True)
        return commit

    def test_dependency_resolves_latest_remote_branch(self):
        remote = self.dependency_repository()
        spec = {"url": str(remote), "ref": "refs/heads/devel"}
        first = self.commit_dependency(remote)
        previous = resolve_dependency(spec, self.work / "first.log")
        self.assertEqual(previous["commit"], first)
        latest = self.commit_dependency(remote)
        self.assertNotEqual(first, latest)
        self.assertEqual(resolve_dependency(spec, self.work / "latest.log")["commit"], latest)
        self.assertEqual(previous["commit"], first)

    def test_dependency_missing_branch_blocks_selection(self):
        remote = self.dependency_repository()
        self.commit_dependency(remote)
        with self.assertRaises(RuntimeError):
            resolve_dependency({"url": str(remote), "ref": "refs/heads/missing"}, self.work / "missing.log")

    def test_dependency_failure_preserves_git_diagnostic(self):
        log = self.work / "unreachable.log"
        with self.assertRaises(RuntimeError):
            resolve_dependency({"url": str(self.work / "absent.git"), "ref": "refs/heads/devel"}, log)
        self.assertIn("fatal:", log.read_text())
        self.assertTrue(log.with_suffix(".log.command.json").is_file())

    def test_documentation_selection(self):
        self.assertEqual(select_cases(all_cases(), ["README.md", "docs/usage.md"]), [])

    def test_unknown_and_missing_diff_run_everything(self):
        for paths in (None, [], ["new-device.sv"], ["README.md", "iommu_wrap.sv"],
                      ["tests/ci/iommu/README.md"], ["LICENSE.sv"]):
            self.assertEqual(select_cases(all_cases(), paths), all_cases())

    def test_force_overrides_documentation(self):
        self.assertEqual(select_cases(all_cases(), ["README.md"], True), all_cases())

    def test_selected_missing_result_fails(self):
        self.assertFalse(report(self.work, self.pipeline))
        self.assertEqual(collect(self.work, self.pipeline)[0]["status"], "FAIL")

    def test_nonselected_is_not_pass(self):
        self.assertTrue(all(r["status"] == "NOT_SELECTED" for r in collect(
            self.work, {**self.pipeline, "selected": []})))

    def test_current_result_passes(self):
        self.valid_result()
        self.assertTrue(report(self.work, self.pipeline))

    def test_stale_run_fails(self):
        output, result = self.valid_result()
        write_json(output / "result.json", {**result, "run_id": "old"})
        self.assertFalse(report(self.work, self.pipeline))

    def test_changed_source_fails(self):
        output, result = self.valid_result()
        write_json(output / "result.json", {**result, "source": {"commit": "old"}})
        self.assertFalse(report(self.work, self.pipeline))

    def test_changed_log_fails(self):
        output, _ = self.valid_result()
        (output / "driver.log").write_text("truncated\n")
        self.assertFalse(report(self.work, self.pipeline))

    def test_echo_cannot_be_pass_marker(self):
        output, result = self.valid_result()
        log = output / "driver.log"
        log.write_text("echo IOMMU_CI_PASS:picker-runtime:nonce\n")
        result["evidence"]["driver.log"] = sha256(log)
        write_json(output / "result.json", result)
        self.assertFalse(report(self.work, self.pipeline))

    def test_stage_error_blocks_passing_results(self):
        self.valid_result()
        write_json(self.work / "stage-errors/build.json", {"error": "missing library"})
        self.assertFalse(report(self.work, self.pipeline))

    def test_bundle_identity_and_hash(self):
        bundle = self.work / "bundle"
        bundle.mkdir()
        (bundle / "library").write_bytes(b"good")
        write_json(bundle / "build.json", {"run_id": "current", "source": self.pipeline["source"],
                                           "dependencies": {}, "files": {"library": sha256(bundle / "library")}})
        self.assertEqual(verify_bundle(self.work, self.pipeline), bundle)
        (bundle / "library").write_bytes(b"changed")
        with self.assertRaises(ValueError):
            verify_bundle(self.work, self.pipeline)

    def runtime_bundle(self, simulator="verilator"):
        bundle = self.work / "relocated-bundle"
        libs = bundle / "iommu"
        libs.mkdir(parents=True)
        (libs / ".simulator").write_text(simulator + "\n")
        write_json(bundle / "build.json", {"simulator": simulator})
        return bundle

    def test_verilator_runtime_without_simulator_or_license_installation(self):
        bundle = self.runtime_bundle()
        # Runtime jobs only need the compiled bundle. A stale runner VCS_ENV
        # must never be sourced, and inherited preload/bypass must not leak in.
        inherited = {"PATH": "/missing", "VCS_ENV": "/missing/vcs-env",
                     "LD_PRELOAD": "/old/libDPIiommu_wrap.so",
                     "IO_SYSTEM_IOMMU_RTL_HW_BYPASS": "1",
                     "IO_SYSTEM_IOMMU_TRACE": "1", "IO_SYSTEM_IOMMU_TRACE_TXN_ID": "7",
                     "IO_SYSTEM_IOMMU_RTL_WAVEFORM": "/old/wave.fst"}
        with mock.patch.dict(os.environ, inherited, clear=True), mock.patch(
                "subprocess.run", side_effect=AssertionError("runtime invoked a tool")):
            env = runtime_env(bundle)
        self.assertEqual(env["IO_SYSTEM_IOMMU_RTL_API_SO"], str(bundle / "iommu/libiommu_api.so"))
        self.assertEqual(env["LD_PRELOAD"].split(":"), [
            str(bundle / "iommu/libUTiommu_wrap.so"), str(bundle / "iommu/libxspcomm.so")])
        self.assertEqual(env["IO_SYSTEM_IOMMU_RTL_NO_WAVE"], "1")
        for name in ("IO_SYSTEM_IOMMU_RTL_HW_BYPASS", "IO_SYSTEM_IOMMU_TRACE",
                     "IO_SYSTEM_IOMMU_TRACE_TXN_ID", "IO_SYSTEM_IOMMU_RTL_WAVEFORM"):
            self.assertNotIn(name, env)

    def test_runtime_rejects_vcs_bundle(self):
        with self.assertRaisesRegex(ValueError, "not a Verilator build"):
            runtime_env(self.runtime_bundle("vcs"))

    def test_runtime_rejects_conflicting_backend_marker(self):
        bundle = self.runtime_bundle()
        (bundle / "iommu/.simulator").write_text("vcs\n")
        with self.assertRaisesRegex(ValueError, "not a Verilator build"):
            runtime_env(bundle)

    def test_bad_asset_hash_rejected(self):
        asset = self.work / "asset"
        asset.write_bytes(b"test")
        with self.assertRaises(ValueError):
            verify(asset, {"size": 4, "sha256": "0" * 64})

    def test_verible_directory_is_added_to_simulator_path(self):
        verible_dir = self.work / "verible/bin"
        environment = {
            "PATH": "/usr/bin",
            "IOMMU_CI_VERIBLE_DIR": str(verible_dir),
        }
        with mock.patch.dict(os.environ, environment, clear=True):
            resolved = simulator_environment()
        self.assertEqual(resolved["PATH"].split(os.pathsep),
                         [str(verible_dir), "/usr/bin"])

    def test_jf_asset_download_uses_single_bearer_token(self):
        payload = b"test"
        spec = {"path": "asset.bin", "size": len(payload),
                "sha256": hashlib.sha256(payload).hexdigest(), "jf_path": "repo/asset.bin"}
        seen_auth = []

        class Response(io.BytesIO):
            def __enter__(self):
                return self

            def __exit__(self, *_args):
                self.close()

        class Opener:
            def open(self, request, timeout):
                self.assert_timeout = timeout
                token = request.get_header("X-jfrog-art-api")
                authorization = request.get_header("Authorization")
                seen_auth.append((token, authorization))
                return Response(payload)

        environment = {
            "IOMMU_CI_JF_BASE_URL": "https://jfrog.example.invalid/artifactory",
            "IOMMU_CI_JF_TOKEN": "primary",
            "IOMMU_CI_JF_TOKEN_2": "must-not-be-used",
        }
        with mock.patch.dict(os.environ, environment, clear=False), \
                mock.patch("assets.urllib.request.build_opener", return_value=Opener()):
            asset = get_asset(self.work, "fallback-test", spec)

        self.assertEqual(seen_auth, [(None, "Bearer primary")])
        self.assertEqual(asset.read_bytes(), payload)

    def test_jf_access_probe_reports_forbidden(self):
        spec = {"jf_path": "repo/asset.bin"}

        class Opener:
            def open(self, request, timeout):
                raise urllib.error.HTTPError(request.full_url, 403, "Forbidden", None, None)

        environment = {
            "IOMMU_CI_JF_BASE_URL": "https://jfrog.example.invalid/artifactory",
            "IOMMU_CI_JF_TOKEN": "invalid",
        }
        with mock.patch.dict(os.environ, environment, clear=False), \
                mock.patch("assets.urllib.request.build_opener", return_value=Opener()):
            with self.assertRaisesRegex(RuntimeError, "HTTP 403"):
                check_asset_access(spec)

    def test_archive_traversal_rejected(self):
        archive = self.work / "bad.tar"
        with tarfile.open(archive, "w") as stream:
            entry = tarfile.TarInfo("../escape")
            entry.size = 3
            stream.addfile(entry, io.BytesIO(b"bad"))
        with self.assertRaises(tarfile.FilterError):
            extract(archive, self.work / "output")

    def test_archive_modes_survive_relocation(self):
        archive = self.work / "good.tar"
        with tarfile.open(archive, "w") as stream:
            entry = tarfile.TarInfo("binary")
            entry.size, entry.mode = 4, 0o755
            stream.addfile(entry, io.BytesIO(b"test"))
        extract(archive, self.work / "new-checkout")
        self.assertEqual((self.work / "new-checkout/binary").stat().st_mode & 0o777, 0o755)

    def test_runtime_nonzero_is_failure(self):
        with self.assertRaises(RuntimeError):
            run_logged(["python3", "-c", "raise SystemExit(7)"], self.work / "failed.log")

    def test_live_console_line_endings_preserve_raw_log(self):
        text = "OpenSBI\r\r\nLinux version\r\r\n[root@guest /]# "
        console = io.StringIO()
        log = self.work / "console.log"
        with contextlib.redirect_stdout(console):
            run_logged([sys.executable, "-c", f"print({text!r}, end='', flush=True)"], log)
        self.assertIn("OpenSBI\nLinux version\n[root@guest /]# ", console.getvalue())
        self.assertNotIn("\r", console.getvalue())
        self.assertEqual(log.read_bytes(), text.encode())

    def test_timeout_kills_own_process_group(self):
        script = ("import subprocess,time,pathlib; "
                  "p=subprocess.Popen(['sleep','30']); "
                  "pathlib.Path('child.pid').write_text(str(p.pid)); time.sleep(30)")
        with self.assertRaises(TimeoutError):
            run_logged(["python3", "-c", script], self.work / "timeout.log", cwd=self.work, timeout=0.3)
        pid = int((self.work / "child.pid").read_text())
        status = Path(f"/proc/{pid}/stat")
        deadline = time.monotonic() + 1
        while True:
            try:
                if status.read_text().split()[2] == "Z":
                    break
            except (FileNotFoundError, ProcessLookupError):
                # /proc may report ENOENT or ESRCH when the killed child is
                # reaped between opening and reading its status file.
                break
            if time.monotonic() >= deadline:
                self.fail("timed-out grandchild remains alive")
            time.sleep(0.01)

    def test_license_and_dma_fatals(self):
        for signature in ("Failed to obtain license", "Queue #0 error", "dma api failed",
                          "Kernel panic", "Buffer I/O error", "rcu: INFO: rcu_sched self-detected stall on CPU",
                          "virtio_blk_req_process: unhandled hdr.type=123"):
            with self.assertRaises(ValueError):
                check_uart(signature)

    def test_console_cr_and_ansi_normalization(self):
        self.assertEqual(normalize_console("\x1b[?2004l\r\r\nSHELL_RESULT:42\r\r\n"), "\nSHELL_RESULT:42\n")

    def test_reserved_pulse_diagnostic_is_narrow(self):
        known = "APB write PSLVERR: addr=0x000002b4 data=0x00000000\r\r\n"
        self.assertEqual(len(check_boot_uart(known * 2)), 2)
        for text in (known * 3, known.replace("00000000", "00000001"),
                     known.replace("000002b4", "000002b0")):
            with self.assertRaises(ValueError):
                check_boot_uart(text)
        with self.assertRaises(ValueError):
            check_uart(known)

    def test_linux_driver_uart_diagnostics(self):
        known = "APB write PSLVERR: addr=0x000002b4 data=0x00000000\r\r\n"
        marker = "IOMMU_CI_PASS:qemu-linux-nvme-ext4:nonce\n"
        self.assertEqual(check_runtime_output("qemu-linux-nvme-ext4", known * 2 + marker),
                         [known.strip()] * 2)
        for text in (known * 3, known.replace("00000000", "00000001"),
                     known + "Kernel panic", known + "slv-read timeout"):
            with self.assertRaises(ValueError):
                check_runtime_output("qemu-linux-nvme-ext4", text + marker)

    def test_fifo_errors_override_pass_marker(self):
        for error in ("Overflow", "Underflow"):
            log = (f"TOP.fifo: at time 0 ERROR: FIFO is {error}.\n"
                   "IOMMU_CI_PASS:rtl-dma-fault:nonce\n")
            with self.subTest(error=error), self.assertRaisesRegex(ValueError, "FIFO"):
                check_runtime_output("rtl-dma-fault", log)

    def test_readonly_apb_rejection_requires_assertion(self):
        rejection = "APB write PSLVERR: addr=0x00000000 data=0xffffffff\n"
        assertion = "EXPECTED_APB_REJECT addr=0x00000000 data=0xffffffff\n"
        self.assertEqual(check_runtime_output("rtl-apb", rejection + assertion), [rejection.strip()])
        for text in (rejection, assertion, rejection * 2 + assertion, rejection + assertion * 2):
            with self.assertRaises(ValueError):
                check_runtime_output("rtl-apb", text)

    def test_expected_apb_rejection_does_not_hide_other_errors(self):
        expected = ("APB write PSLVERR: addr=0x00000000 data=0xffffffff\n"
                    "EXPECTED_APB_REJECT addr=0x00000000 data=0xffffffff\n")
        for extra in ("APB write PSLVERR: addr=0x00000308 data=0x12345678\n",
                      "APB write timeout", "Fault cause=15", "Failed to obtain license"):
            with self.assertRaises(ValueError):
                check_runtime_output("rtl-apb", expected + extra)
        with self.assertRaises(ValueError):
            check_runtime_output("picker-runtime", expected)


if __name__ == "__main__":
    unittest.main()
