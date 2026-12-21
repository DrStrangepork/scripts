# Decision: Move npmrun to scripts

## Context
`npmrun` began as an alias that ran fixed script names for lint, build, test, and synth. It was changed to a function that finds matching scripts in the current package manifest. Moving it from the personal dotfiles repository makes the command available as a standalone executable while retaining its existing name.

## Decision
Keep the executable at the repository root, which the personal Bash and zsh configurations already add to `PATH`. Use Bash and the existing `jq` dependency to inspect the current directory's package manifest.

Run the lint, build, test, and synth stages in order by default. Accept stage names as positional arguments to run only those stages, still in that order. Match script names that contain the stage name without regard to case. A single match runs automatically. For multiple matches, offer numbered choices, allow space-separated choices to run more than one script, offer `a` or `all` to run every match, and use the exact match as the Enter default. With `-d`, use exact defaults without prompting and report and skip ambiguous stages without an exact match without treating the skip as a failure.

Continue after missing or failed scripts and return failure; stop when the manifest cannot be read or is invalid, or a prompted selection is invalid or unavailable.

## Outcomes
On 2026-12-17, Bash and zsh tests with stubbed npm commands verified numbered selections, exact defaults, invalid selections, and `-d` against the requested SAFECO manifest; real scripts were not executed. The [Bats tests](../../test/test-npmrun.bats) verify the standalone command with a stubbed npm command.

## Related
- [npmrun](../../npmrun)
- [Scripts README](../../README.md)
