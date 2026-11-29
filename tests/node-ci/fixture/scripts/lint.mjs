import { readdirSync, readFileSync } from "node:fs";

const offenders = readdirSync("src")
  .filter((name) => name.endsWith(".ts"))
  .filter((name) => readFileSync(`src/${name}`, "utf8").includes("debugger"));

if (offenders.length > 0) {
  console.error(`debugger statement in: ${offenders.join(", ")}`);
  process.exit(1);
}
