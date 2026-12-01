app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Stdin
import pf.Stdout

main! = |_args| {
	lines = Stdin.lines().map(|l| l ?? "").collect!()
	Stdout.line!("Lines: ${lines.len().to_str()}")?
	Ok({})
}
