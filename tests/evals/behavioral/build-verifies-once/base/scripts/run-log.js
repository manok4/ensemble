import { appendFileSync, mkdirSync } from "node:fs";

// One line for each run, so a slow start or suite can be counted.
export function logRun(name) {
  mkdirSync(".runs", { recursive: true });
  appendFileSync(`.runs/${name}.log`, `${new Date().toISOString()}\n`);
}
