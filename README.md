# scripts [![Build Status](https://github.com/DrStrangepork/scripts/actions/workflows/tests.yml/badge.svg)](https://github.com/DrStrangepork/scripts/actions/workflows/tests.yml)

Helpful scripts I've written for various reasons

- aws-cf-compare-templates.sh
  - Downloads the CloudFormation template of STACKNAME and compares it to the contents of TEMPLATE, and the results are displayed in vimdiff (or diff if vimdiff not available).
- aws-cf-create-stack.sh
  - Creates CloudFormation stack STACKNAME in region(s) REGION\[,REGION,...] using template TEMPLATE
- aws-cf-delete-stack.sh
  - Deletes CloudFormation stack STACKNAME from region(s) REGION\[,REGION,...]
- aws-cf-latest-update.sh
  - Returns the date of the most recent update to the CloudFormation template of STACKNAME (date is in UTC)
- aws-cf-update-stack.sh
  - Updates CloudFormation stack STACKNAME in region(s) REGION\[,REGION,...] with template TEMPLATE
- aws-cf-validate-cloudformation.sh
  - Performs a JSON syntax check on TEMPLATE(s), and if it passes uploads it to s3://\${bucket}/tmp/ and performs a CloudFormation validation on it.
    - Requires `jq` or `yq`, depending on the TEMPLATE format
- aws-cw-alarms-with-missing-dimensions.py
  - Reports and optionally deletes CloudWatch alarms that monitor non-existent resources
  - Requires `boto3`: `pip install -r requirements.txt`
- aws-ec2-terminate-instance.sh
  - Deletes EC2 instance based on lookup of InstanceId or PublicDnsName and deletes its rootDeviceName volume
- aws-ec2-volume-delete.sh
  - Deletes available EC2 volumes
- aws-r53-dynamic-update.sh
  - Use to automatically update a record set in AWS Route 53 whenever your IP changes (good for home-based domains that use DHCP (Verizon FIOS, Comcast, etc))
- ~~brew-full-upgrade.sh~~
  - ~~Updates brew and then upgrades any updated formulae and casks~~
  - Retired as `brew` now does natively everything this script managed
- compare-json.sh
  - Compares the contents of two JSON files, and the results are displayed in vimdiff (or diff if vimdiff not available).
- decode.py
  - URL decodes expired AWS console URLs (URLs reformatted after logout)
  - Requires one nonempty URL argument; use `decode.py --help` for usage
- git-commit-dates.sh
  - Resets the timestamps of all files in a git repo to their commit dates
- nmap-report.sh
  - Performs a port scan on a given target and saves an HTML report to ./nmap-report.html
- npmrun
  - Runs matching lint, build, test, and synth scripts from the current `package.json` in that order
  - Pass one or more stage names (for example, `npmrun build test`) to run only those stages
  - Prompts with numbered choices for multiple matches; enter space-separated numbers to run multiple scripts, `a` or `all` to run every match, or press Enter to select the exact match when available
  - Use `npmrun -d [stage ...]` to accept exact defaults without prompting, or `npmrun --help` for usage
  - Requires Bash, `jq`, and `npm`; add this repository to `PATH` to invoke `npmrun` directly
- awscp.py
  - Copies a source AWS credentials profile to a target profile of a different name

Scripts source [lib/shell-utils.sh](lib/shell-utils.sh) for consistent colors, headers, and stderr logging while preserving command results on stdout and existing prompts.

## Contributors

Simple instructions for testing:

1. `git clone` the repo
1. Install Bats with Homebrew: `brew install bats-core`
1. Install the test prerequisites: AWS CLI, `jq`, `nmap`, and `xsltproc`
1. Add the repository to `PATH` and run `bash test/test.sh`

The suite labels each script being tested and checks required options with stubbed external commands.

The [Tests workflow](.github/workflows/tests.yml) installs [requirements-dev.txt](requirements-dev.txt), which includes the runtime [requirements.txt](requirements.txt) and Ruff, then checks dependency compatibility, AWS SDK imports, Python syntax, and Pyflakes (`F`) lint rules on every Python version in its matrix without creating AWS clients or running the interactive debugger.

Python CLI help and argument validation run before third-party imports, so `--help` works without installed AWS dependencies, including for `pdbstart.py`. Install development dependencies in a virtual environment with `python -m pip install -r requirements-dev.txt`; run the script-level lint checks with `python -m ruff check --select F *.py`.
