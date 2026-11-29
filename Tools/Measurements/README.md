# Client process sampler

Developer-only Python 3 stdlib tool for macOS. This is not bundled in the app.

```sh
python3 Tools/Measurements/sample_client_process.py --pid CLIENT_PID --seconds 60 --interval 1 --output /private/tmp/client-process-baseline.json
python3 -m unittest discover -s Tools/Measurements/tests
```

Choose the PID of the intended test client. The sampler verifies the process's
executable and start-time identity on each sample and refuses an existing output
file. Run inside a steady playback interval and record the native capture's
interval separately. CPU percent uses cumulative process CPU time divided by wall
time: 100% equals one core. RSS mean/maximum are sampled KiB values for that
process, not all related services or total graphics memory. The report omits PID,
path and start time; process identity stays local to validation. `ps` start times
have second-level precision. Sampling invokes a short-lived `ps` process and has
measurement overhead; it is not a production profiler or a CPU hotspot trace.
