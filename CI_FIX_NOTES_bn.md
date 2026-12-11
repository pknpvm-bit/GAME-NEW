# GitHub Actions self-test timeout fix (1.5.1)

- The previous workflow killed the self-test after exactly 300 seconds (`timeout 300`), which produces exit code 124.
- The self-test allowance is now 900 seconds, with a 20-minute GitHub Actions step limit and a 30-second graceful shutdown window.
- The workflow writes the process exit code, test result, matching errors, and the last 100 log lines into the GitHub Actions step summary.
- The full `logs/selftest.log` is uploaded as the `selftest-debug-log` artifact even when the test fails, so the exact failing test group can be identified.
- A non-zero self-test exit or missing `SELFTEST PASSED` marker still fails the build. This change does not hide failed tests.

Note: The workflow could not be executed in this editing environment because the Godot 4.3 executable and Android SDK are not installed here. Push this project to GitHub and inspect the next Actions run; if the self-test still fails, download `selftest-debug-log` to identify the precise script/test failure.
