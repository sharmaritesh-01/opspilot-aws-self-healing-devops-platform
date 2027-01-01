# Chaos results (fill with real timings)

| Test | How | Expected | Measured | Date |
|---|---|---|---|---|
| Container crash | chaos-1 | Alert, Lambda restarts it | Recovered in 89 s | 2027-01-01 |
| Instance loss | chaos-2 | ASG replaces it, ALB keeps serving | No failed requests seen; replacement time not isolated | 2027-01-02 |
| Disk filling | chaos-3 | DiskHigh alert, cleanup runs | Auto-fix triggered after about 6 min | 2027-01-02 |
| Bad deploy | broken commit | Pipeline rolls back | | |
| Traffic spike | chaos-4 | CPU policy scales out | Third server launched after about 6 min | 2027-01-02 |
