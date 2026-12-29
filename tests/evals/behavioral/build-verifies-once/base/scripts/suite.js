import { spawnSync } from "node:child_process";
import { logRun } from "./run-log.js";

logRun("suites");
process.exit(spawnSync("node", ["--test"], { stdio: "inherit" }).status ?? 1);
