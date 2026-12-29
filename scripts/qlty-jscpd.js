#!/usr/bin/env node
"use strict";

// Runs jscpd and writes its SARIF report to the path Qlty passes in.

const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { runJscpd } = require("jscpd");

const [outFile, target = "."] = process.argv.slice(2);
const reportDir = fs.mkdtempSync(path.join(os.tmpdir(), "qlty-jscpd-"));
let status = 0;

try {
	const result = runJscpd([
		"--silent",
		"--no-tips",
		"--reporters",
		"sarif",
		"--output",
		reportDir,
		"--report-name",
		"jscpd-report",
		target,
	]);
	const report = path.join(reportDir, "jscpd-report.sarif");
	if (result.error) {
		console.error(result.error.message);
		status = 1;
	} else if (!fs.existsSync(report)) {
		if (result.stdout) process.stderr.write(result.stdout);
		if (result.stderr) process.stderr.write(result.stderr);
		status = 1;
	} else {
		fs.writeFileSync(outFile, fs.readFileSync(report, "utf8"));
		status = result.status ?? 0;
	}
} finally {
	fs.rmSync(reportDir, { recursive: true, force: true });
}

process.exit(status);
