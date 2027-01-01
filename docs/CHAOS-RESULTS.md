# Chaos results (fill with real timings)

| Test | How | Expected | Measured | Date |
|---|---|---|---|---|
| Container crash | chaos-1 | Alert, Lambda restarts it | Recovered in 89 s | 2027-01-01 |
| Instance loss | chaos-2 | ASG replaces it, ALB keeps serving | | |
| Disk filling | chaos-3 | DiskHigh alert, cleanup runs | | |
| Bad deploy | broken commit | Pipeline rolls back | | |
| Traffic spike | chaos-4 | CPU policy scales out | | |
