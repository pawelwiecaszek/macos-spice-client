import importlib.util
from pathlib import Path
import sys
import unittest
from unittest.mock import patch


MODULE_PATH = Path(__file__).resolve().parents[1] / "sample_client_process.py"
SPEC = importlib.util.spec_from_file_location("sample_client_process", MODULE_PATH)
sampler = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = sampler
SPEC.loader.exec_module(sampler)


class ProcessSamplerTests(unittest.TestCase):
    def sample(self, cpu=1.0, rss=100, pid=42, birth="Sat Nov 21 16:00:00 2026", executable=None):
        return sampler.Sample(pid, birth, executable or "/private/tmp/test" + sampler.CLIENT_SUFFIX, cpu, rss)

    def run_capture(self, samples, seconds=2, interval=1):
        ticks = [0.0]

        def sleep(duration):
            self.assertGreater(duration, 0)
            self.assertLessEqual(duration, 10)
            ticks[0] += duration

        iterator = iter(samples)
        return sampler.collect(42, seconds, interval, reader=lambda _: next(iterator),
                               clock=lambda: ticks[0], sleeper=sleep)

    def test_cpu_time_formats(self):
        for source, expected in [("0:00.00", 0), ("12:34.56", 754.56),
                                 ("123:00", 7380), ("1:02:03.50", 3723.5),
                                 ("2-03:04:05.25", 183845.25)]:
            with self.subTest(source=source):
                self.assertAlmostEqual(sampler.parse_cpu_time(source), expected)

    def test_invalid_cpu_time_rejected(self):
        for source in ["", "nan", "inf", "-1:00", "1:60", "1:60:00", "1-25:00:00",
                       "1-01:02", "1:2:3:4", "9" * 100 + ":00", "01:00junk", "0:00.00\n"]:
            with self.subTest(source=source):
                with self.assertRaises(sampler.SamplingError):
                    sampler.parse_cpu_time(source)

    def test_mac_ps_row_parsing_and_executable_check(self):
        row = "  42 Sat Nov 21 16:00:00 2026 1:02.50 2048 /private/tmp/test" + sampler.CLIENT_SUFFIX
        sample = sampler.parse_sample(row)
        self.assertEqual(sample.pid, 42)
        self.assertEqual(sample.cpu_seconds, 62.5)
        self.assertEqual(sample.rss_kib, 2048)
        for output in ["", row + "\n" + row, row.replace(" 2048 ", " -1 "),
                       row.replace("MacOS Spice Client", "Other App"), row.replace("Nov", "BAD")]:
            with self.subTest(output=output):
                with self.assertRaises(sampler.SamplingError):
                    sampler.parse_sample(output)

    def test_aggregate_uses_cpu_delta_and_sampled_rss(self):
        report = self.run_capture([self.sample(10, 100), self.sample(11, 300), self.sample(13, 200)])
        self.assertEqual(report["cpuSeconds"], 3)
        self.assertEqual(report["elapsedSeconds"], 2)
        self.assertEqual(report["cpuPercentOneCore"], 150)
        self.assertEqual(report["rssMeanKiB"], 200)
        self.assertEqual(report["rssSampledMaxKiB"], 300)
        self.assertEqual(report["sampleCount"], 3)
        for private in ["42", "test", "MacOS Spice Client", "Nov"]:
            self.assertNotIn(private, str(report))

    def test_identity_change_and_cpu_reset_fail_closed(self):
        replacements = [self.sample(pid=43), self.sample(birth="Sat Nov 21 16:00:01 2026"),
                        self.sample(executable="/other" + sampler.CLIENT_SUFFIX), self.sample(cpu=0)]
        for replacement in replacements:
            with self.subTest(replacement=replacement):
                with self.assertRaises(sampler.SamplingError):
                    self.run_capture([self.sample(), replacement])

    def test_exit_fails_without_partial_report(self):
        calls = [0]

        def reader(_):
            calls[0] += 1
            if calls[0] == 1:
                return self.sample()
            raise sampler.SamplingError("Target process is unavailable.")

        with self.assertRaises(sampler.SamplingError):
            sampler.collect(42, 1, 1, reader=reader, clock=lambda: 0, sleeper=lambda _: None)

    def test_bounds_and_nonadvancing_clock(self):
        for pid, seconds, interval in [(0, 1, 1), (42, 301, 1), (42, 0, 1), (42, float("nan"), 1),
                                       (42, 1, .1), (42, 1, 11), (42, 1, float("inf"))]:
            with self.subTest(values=(pid, seconds, interval)):
                with self.assertRaises(sampler.SamplingError):
                    sampler.collect(pid, seconds, interval)
        with self.assertRaises(sampler.SamplingError):
            sampler.collect(42, 1, 1, reader=lambda _: self.sample(), clock=lambda: 0, sleeper=lambda _: None)

    def test_query_is_bounded_and_never_uses_shell(self):
        row = "42 Sat Nov 21 16:00:00 2026 0:01.00 100 /private/tmp/test" + sampler.CLIENT_SUFFIX
        with patch.object(sampler.subprocess, "run") as run:
            run.return_value.returncode = 0
            run.return_value.stdout = row
            self.assertEqual(sampler.read_sample(42).rss_kib, 100)
            args, options = run.call_args
            self.assertEqual(args[0][:4], ["/bin/ps", "-ww", "-p", "42"])
            self.assertEqual(options["timeout"], 5)
            self.assertEqual(options["env"]["LC_ALL"], "C")
            self.assertNotIn("shell", options)
        with patch.object(sampler.subprocess, "run", side_effect=OSError("sensitive path")):
            with self.assertRaisesRegex(sampler.SamplingError, "^Unable to query target process.$"):
                sampler.read_sample(42)


if __name__ == "__main__":
    unittest.main()
