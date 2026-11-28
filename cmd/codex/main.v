module main

import os
import v.vmod

const usage = 'codex.v - partial V port of Codex

Usage: codex.v [--help | --version]

Options:
  -h, --help       Show this help and the current port status.
  -V, --version    Show the V port version from v.mod.

Building this entry point checks the translated modules together.
The interactive Codex runtime has not been translated yet.'

fn main() {
	args := os.args[1..]
	message, status := cli_response(&args)
	if status == 0 {
		println(message)
	} else {
		eprintln(message)
		exit(status)
	}
}

// Keep the partial port's command boundary explicit until the real CLI is translated.
// Borrow arguments so callers can inspect or reuse them after dispatch.
fn cli_response(args &[]string) (string, int) {
	if args.len == 1 {
		match (*args)[0] {
			'-h', '--help' {
				return usage, 0
			}
			'-V', '--version' {
				manifest := vmod.decode(@VMOD_FILE) or {
					return 'codex.v: unable to read the embedded port version: ${err}', 1
				}
				return 'codex.v ${manifest.version} (V port)', 0
			}
			else {}
		}
	}
	return 'codex.v: the interactive Codex runtime has not been translated yet.\nUse --help to see the available options.', 1
}
